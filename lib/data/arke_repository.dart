// lib/data/arke_repository.dart
//
// Pure data-access layer, ported from web's useArkE.ts. No Flutter/Riverpod
// dependency here on purpose — same reasoning as mood_repository.dart.
//
// One Hive box, one entry per memory, keyed by memory.id, value =
// jsonEncode(Memory.toJson()) (which uses local file paths — see
// models/memory.dart and models/reply.dart headers). A separate pair of
// private methods (_memoryToArchiveJson / _memoryFromArchiveJson) handles
// translating to/from the web-compatible base64-embedded wire format only
// at export/import time — see ARCHITECTURE.md's "Photos: local files, not
// base64" section for the full reasoning.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:hive/hive.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../models/link_preview.dart';
import '../models/location.dart';
import '../models/memory.dart';
import '../models/mood.dart';
import '../models/reply.dart';
import 'media_store.dart';

const String kMemoriesBoxName = 'memories';
const String kArchiveVersion = '2.0.0';
const _uuid = Uuid();

class ArkERepository {
  final Box<String> _box;
  final MediaStore _media;

  ArkERepository(this._box, this._media);

  static Future<ArkERepository> open(MediaStore media) async {
    final box = await Hive.openBox<String>(kMemoriesBoxName);
    return ArkERepository(box, media);
  }

  // ── Load ─────────────────────────────────────────────────────────────

  /// Newest first, same as the display order the web app gets "for free"
  /// from always prepending new memories to the front of its array — Hive
  /// iteration order isn't guaranteed to stay chronological across edits,
  /// so this sorts explicitly by dateAdded instead of relying on it.
  List<Memory> loadAll() {
    final memories = _box.values.map((raw) => Memory.fromJson(jsonDecode(raw) as Map<String, dynamic>)).toList();
    memories.sort((a, b) => b.dateAdded.compareTo(a.dateAdded));
    return memories;
  }

  /// Single-record read, for callers (like MemoriesNotifier's reply-level
  /// methods) that only need to refresh one memory and shouldn't pay for
  /// reading + sorting the whole box to do it.
  Memory? getById(String id) {
    final raw = _box.get(id);
    if (raw == null) return null;
    return Memory.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> _put(Memory m) async {
    await _box.put(m.id, jsonEncode(m.toJson()));
  }

  // ── Tombstones (deleted memories and replies, synced across devices) ──

  Future<File> _tombstoneFile() async {
    final docs = await getApplicationDocumentsDirectory();
    return File(p.join(docs.path, 'arke_tombstones.json'));
  }

  Future<Map<String, dynamic>> readTombstones() async {
    try {
      final f = await _tombstoneFile();
      if (await f.exists()) {
        final d = jsonDecode(await f.readAsString());
        if (d is Map) {
          return {
            'memories': (d['memories'] as List?) ?? <dynamic>[],
            'replies': (d['replies'] as List?) ?? <dynamic>[],
          };
        }
      }
    } catch (_) {}
    return {'memories': <dynamic>[], 'replies': <dynamic>[]};
  }

  static Map<String, dynamic> mergeTombstones(Map<String, dynamic> a, Map<String, dynamic> b) {
    int ts(Object? v) => DateTime.tryParse('${v ?? ''}')?.millisecondsSinceEpoch ?? 0;
    final mem = <String, Map<String, dynamic>>{};
    for (final src in [a, b]) {
      for (final t in (src['memories'] as List?) ?? const []) {
        if (t is! Map) continue;
        final id = '${t['id'] ?? ''}';
        final at = '${t['deletedAt'] ?? ''}';
        if (id.isEmpty || at.isEmpty) continue;
        final cur = mem[id];
        if (cur == null || ts(at) > ts(cur['deletedAt'])) mem[id] = {'id': id, 'deletedAt': at};
      }
    }
    final rep = <String, Map<String, dynamic>>{};
    for (final src in [a, b]) {
      for (final t in (src['replies'] as List?) ?? const []) {
        if (t is! Map) continue;
        final mid = '${t['memoryId'] ?? ''}';
        final rid = '${t['replyId'] ?? ''}';
        final at = '${t['deletedAt'] ?? ''}';
        if (mid.isEmpty || rid.isEmpty || at.isEmpty) continue;
        final key = '$mid\u0001$rid';
        final cur = rep[key];
        if (cur == null || ts(at) > ts(cur['deletedAt'])) {
          rep[key] = {'memoryId': mid, 'replyId': rid, 'deletedAt': at};
        }
      }
    }
    return {'memories': mem.values.toList(), 'replies': rep.values.toList()};
  }

  Future<void> _recordMemoryTombstone(String id) async {
    final cur = await readTombstones();
    final next = mergeTombstones(cur, {
      'memories': [
        {'id': id, 'deletedAt': DateTime.now().toUtc().toIso8601String()}
      ],
      'replies': <dynamic>[],
    });
    await (await _tombstoneFile()).writeAsString(jsonEncode(next));
  }

  Future<void> _recordReplyTombstones(String memoryId, Iterable<String> replyIds) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final cur = await readTombstones();
    final next = mergeTombstones(cur, {
      'memories': <dynamic>[],
      'replies': replyIds
          .map((rid) => {'memoryId': memoryId, 'replyId': rid, 'deletedAt': now})
          .toList(),
    });
    await (await _tombstoneFile()).writeAsString(jsonEncode(next));
  }

  Future<void> clearTombstones() async {
    try {
      final f = await _tombstoneFile();
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  /// Latest change time plus counts; used by Hot Sync to skip unchanged devices.
  String archiveStamp() {
    var latest = 0;
    var replies = 0;
    for (final m in loadAll()) {
      final a = m.dateAdded.millisecondsSinceEpoch;
      if (a > latest) latest = a;
      final lv = m.lastViewed?.millisecondsSinceEpoch ?? 0;
      if (lv > latest) latest = lv;
      for (final r in m.replies) {
        replies++;
        final v = r.timestamp.millisecondsSinceEpoch;
        if (v > latest) latest = v;
      }
    }
    return '${_box.length}:$replies:$latest';
  }

  // ── Memories ─────────────────────────────────────────────────────────

  Future<Memory> addMemory({
    required String photoPath,
    required String thumbnailPath,
    required String story,
    required String mood,
    MemoryLocation? location,
  }) async {
    final memory = Memory(
      id: _uuid.v4(),
      photoPath: photoPath,
      thumbnailPath: thumbnailPath,
      story: story,
      mood: mood,
      location: location,
      replies: const [],
      dateAdded: DateTime.now(),
      timesViewed: 0,
    );
    await _put(memory);
    return memory;
  }

  /// Partial update, same fields web's updateMemory accepts
  /// (story/mood/location/photoPath/thumbnailPath). If photoPath or
  /// thumbnailPath change, the old file is deleted — web doesn't need this
  /// (replacing a base64 string just lets the old one get garbage
  /// collected), but a real file left behind here would leak forever.
  Future<Memory?> updateMemory(
    String id, {
    String? story,
    String? mood,
    MemoryLocation? location,
    bool clearLocation = false,
    String? photoPath,
    String? thumbnailPath,
  }) async {
    final raw = _box.get(id);
    if (raw == null) return null;
    final existing = Memory.fromJson(jsonDecode(raw) as Map<String, dynamic>);

    final newPhotoPath = photoPath ?? existing.photoPath;
    final newThumbnailPath = thumbnailPath ?? existing.thumbnailPath;

    // Delete old files that are being replaced, but only if the updated
    // memory won't still reference them under the other field — guards the
    // case where photo and thumbnail happen to share a single file.
    if (existing.photoPath != newPhotoPath && existing.photoPath != newThumbnailPath) {
      await _media.deleteFile(existing.photoPath);
    }
    if (existing.thumbnailPath != existing.photoPath &&
        existing.thumbnailPath != newPhotoPath &&
        existing.thumbnailPath != newThumbnailPath) {
      await _media.deleteFile(existing.thumbnailPath);
    }

    final updated = existing.copyWith(
      story: story,
      mood: mood,
      location: location,
      clearLocation: clearLocation,
      photoPath: photoPath,
      thumbnailPath: thumbnailPath,
    );
    await _put(updated);
    return updated;
  }

  Future<void> deleteMemory(String id) async {
    final raw = _box.get(id);
    if (raw == null) return;
    final memory = Memory.fromJson(jsonDecode(raw) as Map<String, dynamic>);

    await _media.deleteFile(memory.photoPath);
    if (memory.thumbnailPath != memory.photoPath) {
      await _media.deleteFile(memory.thumbnailPath);
    }
    for (final reply in memory.replies) {
      for (final path in reply.imagePaths) {
        await _media.deleteFile(path);
      }
    }

    await _recordMemoryTombstone(id);
    await _box.delete(id);
  }

  // ── Replies ──────────────────────────────────────────────────────────

  Future<void> addReply(
    String memoryId, {
    required String content,
    List<String> imagePaths = const [],
    List<LinkPreview> links = const [],
    String? parentReplyId,
  }) async {
    final raw = _box.get(memoryId);
    if (raw == null) return;
    final memory = Memory.fromJson(jsonDecode(raw) as Map<String, dynamic>);

    Reply? parent;
    if (parentReplyId != null) {
      for (final r in memory.replies) {
        if (r.id == parentReplyId) {
          parent = r;
          break;
        }
      }
    }

    final reply = Reply(
      id: _uuid.v4(),
      content: content,
      timestamp: DateTime.now(),
      layer: parent != null ? parent.layer + 1 : 0,
      parentReplyId: parentReplyId,
      imagePaths: imagePaths,
      links: links,
    );

    await _put(memory.copyWith(replies: [reply, ...memory.replies]));
  }

  Future<void> editReply(
    String memoryId,
    String replyId, {
    String? content,
    List<String>? imagePaths,
    List<LinkPreview>? links,
  }) async {
    final raw = _box.get(memoryId);
    if (raw == null) return;
    final memory = Memory.fromJson(jsonDecode(raw) as Map<String, dynamic>);

    final updatedReplies = <Reply>[];
    for (final r in memory.replies) {
      if (r.id != replyId) {
        updatedReplies.add(r);
        continue;
      }
      // Clean up any images that were removed from this reply so they
      // don't linger as orphaned files.
      if (imagePaths != null) {
        for (final oldPath in r.imagePaths) {
          if (!imagePaths.contains(oldPath)) {
            await _media.deleteFile(oldPath);
          }
        }
      }
      updatedReplies.add(r.copyWith(content: content, imagePaths: imagePaths, links: links));
    }

    await _put(memory.copyWith(replies: updatedReplies));
  }

  /// Cascading delete — removing a reply also removes every reply that
  /// (transitively) replies to it, same as web's deleteReply.
  Future<void> deleteReply(String memoryId, String replyId) async {
    final raw = _box.get(memoryId);
    if (raw == null) return;
    final memory = Memory.fromJson(jsonDecode(raw) as Map<String, dynamic>);

    final idsToRemove = <String>{replyId};
    var changed = true;
    while (changed) {
      changed = false;
      for (final r in memory.replies) {
        if (r.parentReplyId != null && idsToRemove.contains(r.parentReplyId) && !idsToRemove.contains(r.id)) {
          idsToRemove.add(r.id);
          changed = true;
        }
      }
    }

    for (final r in memory.replies) {
      if (idsToRemove.contains(r.id)) {
        for (final path in r.imagePaths) {
          await _media.deleteFile(path);
        }
      }
    }

    final remaining = memory.replies.where((r) => !idsToRemove.contains(r.id)).toList();
    await _put(memory.copyWith(replies: remaining));
    await _recordReplyTombstones(memoryId, idsToRemove);
  }

  Future<void> incrementViews(String id) async {
    final raw = _box.get(id);
    if (raw == null) return;
    final memory = Memory.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    await _put(memory.copyWith(timesViewed: memory.timesViewed + 1, lastViewed: DateTime.now()));
  }

  Future<void> resetArchive() async {
    for (final id in _box.keys.toList()) {
      await deleteMemory(id as String);
    }
    await clearTombstones();
  }

  // ── Archive export/import (shared v2 format with web and desktop) ────
  // memories.json: { version, memories: [...], createdAt, updatedAt }
  // images/: every photo, thumbnail and reply image
  // moods.json, themes.json, settings.json
  // Import also accepts the older format (bare array, data-URL photos,
  // media/ entries, images/ entries) so old backups keep working.

  static const String _fallbackPngBase64 =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

  String _extForPath(String path) {
    final ext = p.extension(path).replaceFirst('.', '').toLowerCase();
    if (ext.isEmpty) return 'png';
    return ext == 'jpg' ? 'jpeg' : ext;
  }

  String _extFromDataUrl(String dataUrl) {
    final match = RegExp(r'data:image/(\w+)').firstMatch(dataUrl);
    final ext = match?.group(1)?.toLowerCase() ?? 'png';
    return ext == 'jpg' ? 'jpeg' : ext;
  }

  static int _stampOf(DateTime? value) => value?.millisecondsSinceEpoch ?? 0;

  static String _stableJson(Map<String, dynamic> a, Map<String, dynamic> b) {
    final ja = const JsonEncoder().convert(a);
    final jb = const JsonEncoder().convert(b);
    return jb.compareTo(ja) > 0 ? jb : ja;
  }

  /// Builds the full archive as ZIP bytes. Used by file export and Hot Sync.
  Future<Uint8List> buildArchiveBytes({
    List<MoodDefinition> customMoods = const [],
    Map<String, dynamic>? themes,
    Map<String, dynamic>? settings,
    bool useThumbnails = false,
  }) async {
    final memories = loadAll();
    final archive = Archive();
    final added = <String>{};

    Future<void> addFile(String name, List<int> bytes) async {
      if (!added.add(name)) return;
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    }

    final outMemories = <Map<String, dynamic>>[];
    for (final m in memories) {
      final mem = <String, dynamic>{
        'id': m.id,
        'story': m.story,
        'mood': m.mood,
        'dateAdded': m.dateAdded.toIso8601String(),
        'timesViewed': m.timesViewed,
      };
      if (m.lastViewed != null) mem['lastViewed'] = m.lastViewed!.toIso8601String();
      if (m.location != null) mem['location'] = m.location!.toJson();

      final photoSource = useThumbnails && m.thumbnailPath.isNotEmpty ? m.thumbnailPath : m.photoPath;
      if (photoSource.isNotEmpty) {
        final file = await _media.fileFor(photoSource);
        if (await file.exists()) {
          final ext = _media.mimeSubtypeFor(photoSource);
          final name = 'images/${m.id}_photo.$ext';
          await addFile(name, await file.readAsBytes());
          mem['photo'] = name;
          mem['thumbnail'] = name;
        }
      }
      if (!useThumbnails && m.thumbnailPath.isNotEmpty && m.thumbnailPath != m.photoPath) {
        final file = await _media.fileFor(m.thumbnailPath);
        if (await file.exists()) {
          final ext = _media.mimeSubtypeFor(m.thumbnailPath);
          final name = 'images/${m.id}_thumb.$ext';
          await addFile(name, await file.readAsBytes());
          mem['thumbnail'] = name;
        }
      }
      if (mem['thumbnail'] == null && mem['photo'] != null) mem['thumbnail'] = mem['photo'];

      final replies = <Map<String, dynamic>>[];
      for (final r in m.replies) {
        final rep = <String, dynamic>{
          'id': r.id,
          'content': r.content,
          'timestamp': r.timestamp.toIso8601String(),
          'layer': r.layer,
        };
        if (r.parentReplyId != null) rep['parentReplyId'] = r.parentReplyId;
        if (r.links.isNotEmpty) rep['links'] = r.links.map((l) => l.toJson()).toList();
        final images = <String>[];
        for (var idx = 0; idx < r.imagePaths.length; idx++) {
          final file = await _media.fileFor(r.imagePaths[idx]);
          if (!await file.exists()) continue;
          final ext = _media.mimeSubtypeFor(r.imagePaths[idx]);
          final name = 'images/${m.id}_reply_${r.id}_$idx.$ext';
          await addFile(name, await file.readAsBytes());
          images.add(name);
        }
        if (images.isNotEmpty) rep['images'] = images;
        replies.add(rep);
      }
      mem['replies'] = replies;
      outMemories.add(mem);
    }

    final now = DateTime.now().toIso8601String();
    final jsonBytes = utf8.encode(const JsonEncoder.withIndent('  ').convert({
      'version': kArchiveVersion,
      'memories': outMemories,
      'createdAt': now,
      'updatedAt': now,
    }));
    archive.addFile(ArchiveFile('memories.json', jsonBytes.length, jsonBytes));

    final moodBytes = utf8.encode(const JsonEncoder.withIndent('  ')
        .convert(customMoods.map((m) => m.toJson()).toList()));
    archive.addFile(ArchiveFile('moods.json', moodBytes.length, moodBytes));

    final themeBytes = utf8.encode(const JsonEncoder.withIndent('  ').convert(
        themes ?? <String, dynamic>{'activeThemeId': '', 'overrides': {}, 'customThemes': []}));
    archive.addFile(ArchiveFile('themes.json', themeBytes.length, themeBytes));

    final settingsBytes =
        utf8.encode(const JsonEncoder.withIndent('  ').convert(settings ?? <String, dynamic>{'language': 'en'}));
    archive.addFile(ArchiveFile('settings.json', settingsBytes.length, settingsBytes));

    final tombBytes = utf8.encode(const JsonEncoder.withIndent('  ').convert(await readTombstones()));
    archive.addFile(ArchiveFile('deleted.json', tombBytes.length, tombBytes));

    final zipBytes = ZipEncoder().encode(archive);
    return Uint8List.fromList(zipBytes!);
  }

  Future<File> exportArchiveAsZip({
    List<MoodDefinition> customMoods = const [],
    Map<String, dynamic>? themes,
    Map<String, dynamic>? settings,
  }) async {
    final zipBytes = await buildArchiveBytes(customMoods: customMoods, themes: themes, settings: settings);
    final cacheDir = await getTemporaryDirectory();
    final dateStamp = DateTime.now().toIso8601String().split('T').first;
    final outFile = File(p.join(cacheDir.path, 'arke-archive-$dateStamp.zip'));
    await outFile.writeAsBytes(zipBytes);
    return outFile;
  }

  Future<ArchiveImportResult> importArchiveFromZip(File zipFile) async {
    final bytes = await zipFile.readAsBytes();
    return importArchiveBytes(bytes);
  }

  /// Parses an archive and merges it into the local store. Never deletes
  /// local data: memories, replies, moods and themes are unioned.
  Future<ArchiveImportResult> importArchiveBytes(List<int> bytes) async {
    final archive = ZipDecoder().decodeBytes(bytes);
    final files = <String, List<int>>{};
    for (final f in archive.files) {
      if (!f.isFile) continue;
      files[f.name] = f.content as List<int>;
    }

    List<int>? findBytes(String? path, String fallbackBase) {
      final names = <String>[];
      if (path != null && path.isNotEmpty) {
        names.add(path);
        final base = path.split('/').last;
        names.add('images/$base');
        names.add('media/$base');
      }
      for (final ext in const ['png', 'jpeg', 'jpg', 'webp', 'gif']) {
        names.add('images/$fallbackBase.$ext');
        names.add('media/$fallbackBase.$ext');
      }
      for (final n in names) {
        final data = files[n];
        if (data != null) return data;
      }
      return null;
    }

    Future<String> writeImage({
      required String idPrefix,
      required String? dataUrl,
      required String? zipPath,
      String? fallbackBase,
    }) async {
      final isDataUrl = dataUrl != null && dataUrl.startsWith('data:');
      final isRemote = dataUrl != null && (dataUrl.startsWith('http://') || dataUrl.startsWith('https://'));
      if (isRemote) return '';
      List<int>? data;
      String ext;
      if (!isDataUrl) {
        data = findBytes(zipPath ?? dataUrl, fallbackBase ?? idPrefix);
        if (data == null) return '';
        ext = _extForPath((zipPath ?? dataUrl) ?? '');
        if (zipPath == null && dataUrl == null) ext = 'png';
      } else {
        final comma = dataUrl.indexOf(',');
        if (comma < 0) return '';
        data = base64Decode(dataUrl.substring(comma + 1));
        ext = _extFromDataUrl(dataUrl);
      }
      final relative = '$idPrefix.$ext';
      await _media.importFileFromBytes(data, relative);
      return relative;
    }

    List<int>? jsonBytes = files['memories.json'] ?? files['archive.json'] ?? files['arke-archive.json'];
    if (jsonBytes == null) {
      throw const FormatException('No archive file found in ZIP');
    }
    final decoded = jsonDecode(utf8.decode(jsonBytes));
    final List<dynamic> rawMemories;
    if (decoded is List) {
      rawMemories = decoded;
    } else if (decoded is Map<String, dynamic> && decoded['memories'] is List) {
      rawMemories = decoded['memories'] as List<dynamic>;
    } else {
      throw const FormatException('Invalid archive JSON');
    }

    final existingAll = loadAll();
    final existingById = {for (final m in existingAll) m.id: m};
    final resultMemories = <Memory>[];
    var addedCount = 0;
    var updatedCount = 0;

    // Tombstones from the archive and from this device: removed items stay removed.
    var tombs = await readTombstones();
    final deletedBytes = files['deleted.json'];
    if (deletedBytes != null) {
      try {
        final d = jsonDecode(utf8.decode(deletedBytes));
        if (d is Map) {
          tombs = mergeTombstones(tombs, {
            'memories': (d['memories'] as List?) ?? const [],
            'replies': (d['replies'] as List?) ?? const [],
          });
        }
      } catch (_) {}
    }
    int tStamp(Object? v) => DateTime.tryParse('${v ?? ''}')?.millisecondsSinceEpoch ?? 0;
    final memDel = <String, int>{};
    for (final t in (tombs['memories'] as List? ?? const [])) {
      if (t is Map && '${t['id'] ?? ''}'.isNotEmpty) {
        final id = '${t['id']}';
        final ms = tStamp(t['deletedAt']);
        if (ms > (memDel[id] ?? -1)) memDel[id] = ms;
      }
    }
    final repDel = <String, int>{};
    for (final t in (tombs['replies'] as List? ?? const [])) {
      if (t is Map && '${t['memoryId'] ?? ''}'.isNotEmpty && '${t['replyId'] ?? ''}'.isNotEmpty) {
        final key = '${t['memoryId']}\u0001${t['replyId']}';
        final ms = tStamp(t['deletedAt']);
        if (ms > (repDel[key] ?? -1)) repDel[key] = ms;
      }
    }
    String repKey(String mid, String rid) => '$mid\u0001$rid';
    for (final m in existingAll) {
      final md = memDel[m.id];
      if (md != null && md >= (m.lastViewed ?? m.dateAdded).millisecondsSinceEpoch) {
        await _box.delete(m.id);
        existingById.remove(m.id);
        continue;
      }
      final kept = m.replies
          .where((r) => (repDel[repKey(m.id, r.id)] ?? md ?? -1) < r.timestamp.millisecondsSinceEpoch)
          .toList();
      if (kept.length != m.replies.length) {
        final updated = m.copyWith(replies: kept);
        await _put(updated);
        existingById[m.id] = updated;
      }
    }

    for (final raw in rawMemories) {
      if (raw is! Map) continue;
      final m = Map<String, dynamic>.from(raw);
      final memoryId = (m['id'] as String?)?.trim() ?? '';
      if (memoryId.isEmpty) continue;
      final existing = existingById[memoryId];

      final photoUrl = m['photoUrl'] as String?;
      final photoKey = m['photo'] as String?;
      var photoPath = await writeImage(
        idPrefix: '${memoryId}_photo',
        dataUrl: photoUrl,
        zipPath: photoKey,
        fallbackBase: '${memoryId}_photo',
      );
      if (photoPath.isEmpty) {
        photoPath = existing?.photoPath ?? '';
      }
      if (photoPath.isEmpty) {
        photoPath = '${memoryId}_photo.png';
        await _media.importFileFromBytes(base64Decode(_fallbackPngBase64), photoPath);
      }

      final thumbUrl = m['thumbnailUrl'] as String?;
      final thumbKey = m['thumbnail'] as String?;
      String thumbPath;
      if ((thumbKey != null && thumbKey == photoKey) || (thumbUrl != null && thumbUrl == photoUrl)) {
        thumbPath = photoPath;
      } else {
        thumbPath = await writeImage(
          idPrefix: '${memoryId}_thumb',
          dataUrl: thumbUrl,
          zipPath: thumbKey,
          fallbackBase: '${memoryId}_thumb',
        );
        if (thumbPath.isEmpty) thumbPath = existing?.thumbnailPath ?? photoPath;
      }

      final replies = <Reply>[];
      final rawReplies = (m['replies'] as List<dynamic>?) ?? const [];
      for (final rawReply in rawReplies) {
        if (rawReply is! Map) continue;
        final rr = Map<String, dynamic>.from(rawReply);
        final replyId = (rr['id'] as String?)?.trim() ?? '';
        if (replyId.isEmpty) continue;
        final imagePaths = <String>[];
        final rawImages = (rr['images'] as List<dynamic>?) ?? const [];
        for (var idx = 0; idx < rawImages.length; idx++) {
          final img = rawImages[idx];
          if (img is! String) continue;
          final isData = img.startsWith('data:');
          final path = await writeImage(
            idPrefix: '${memoryId}_reply_${replyId}_$idx',
            dataUrl: isData ? img : null,
            zipPath: isData ? null : img,
            fallbackBase: '${memoryId}_reply_${replyId}_$idx',
          );
          if (path.isNotEmpty) imagePaths.add(path);
        }
        replies.add(Reply(
          id: replyId,
          content: (rr['content'] as String?) ?? '',
          timestamp: DateTime.tryParse((rr['timestamp'] as String?) ?? '') ?? DateTime.now(),
          layer: (rr['layer'] as int?) ?? 0,
          parentReplyId: rr['parentReplyId'] as String?,
          imagePaths: imagePaths,
          links: ((rr['links'] as List<dynamic>?) ?? const [])
              .map((l) => LinkPreview.fromJson(Map<String, dynamic>.from(l as Map)))
              .toList(),
        ));
      }

      var incoming = Memory(
        id: memoryId,
        photoPath: photoPath,
        thumbnailPath: thumbPath,
        story: (m['story'] as String?) ?? '',
        mood: (m['mood'] as String?) ?? 'quiet-joy',
        location: m['location'] is Map
            ? MemoryLocation.fromJson(Map<String, dynamic>.from(m['location'] as Map))
            : null,
        replies: replies,
        dateAdded: DateTime.tryParse((m['dateAdded'] as String?) ?? '') ?? DateTime.now(),
        timesViewed: (m['timesViewed'] as int?) ?? 0,
        lastViewed: m['lastViewed'] != null ? DateTime.tryParse(m['lastViewed'] as String) : null,
      );

      final delM = memDel[memoryId];
      if (delM != null && delM >= (incoming.lastViewed ?? incoming.dateAdded).millisecondsSinceEpoch) {
        continue;
      }
      final keptIncoming = incoming.replies
          .where((r) => (repDel[repKey(memoryId, r.id)] ?? delM ?? -1) < r.timestamp.millisecondsSinceEpoch)
          .toList();
      if (keptIncoming.length != incoming.replies.length) {
        incoming = incoming.copyWith(replies: keptIncoming);
      }

      if (existing == null) {
        await _put(incoming);
        resultMemories.add(incoming);
        addedCount++;
        continue;
      }

      final incStamp = _stampOf(incoming.lastViewed) != 0
          ? _stampOf(incoming.lastViewed)
          : _stampOf(incoming.dateAdded);
      final curStamp = _stampOf(existing.lastViewed) != 0
          ? _stampOf(existing.lastViewed)
          : _stampOf(existing.dateAdded);
      bool incomingWins;
      if (incStamp != curStamp) {
        incomingWins = incStamp > curStamp;
      } else {
        final incCore = incoming.toJson()..remove('photoPath')..remove('thumbnailPath');
        final curCore = existing.toJson()..remove('photoPath')..remove('thumbnailPath');
        final pick = _stableJson(curCore, incCore);
        incomingWins = pick == const JsonEncoder().convert(incCore);
      }
      final base = incomingWins ? incoming : existing;

      final mergedReplies = <Reply>[];
      final seen = <String>{};
      for (final r in existing.replies) {
        Reply chosen = r;
        for (final inc in incoming.replies) {
          if (inc.id != r.id) continue;
          final takeInc = incomingWins
              ? true
              : inc.timestamp.isAfter(r.timestamp) ||
                  (inc.timestamp.isAtSameMomentAs(r.timestamp) &&
                      _stableJson(r.toJson(), inc.toJson()) == const JsonEncoder().convert(inc.toJson()));
          if (takeInc) chosen = inc;
          break;
        }
        mergedReplies.add(chosen);
        seen.add(r.id);
      }
      for (final inc in incoming.replies) {
        if (seen.add(inc.id)) mergedReplies.add(inc);
      }

      final latestViewed = _stampOf(incoming.lastViewed) > _stampOf(existing.lastViewed)
          ? incoming.lastViewed
          : (existing.lastViewed ?? incoming.lastViewed);
      final merged = base.copyWith(
        timesViewed: incoming.timesViewed > existing.timesViewed ? incoming.timesViewed : existing.timesViewed,
        lastViewed: latestViewed,
        replies: mergedReplies,
      );
      await _put(merged);
      resultMemories.add(merged);
      updatedCount++;
    }

    await (await _tombstoneFile()).writeAsString(jsonEncode(tombs));

    var customMoods = <MoodDefinition>[];
    final moodBytes = files['moods.json'];
    if (moodBytes != null) {
      try {
        final arr = jsonDecode(utf8.decode(moodBytes));
        if (arr is List) {
          customMoods = arr
              .whereType<Map>()
              .map((e) => MoodDefinition.fromJson(Map<String, dynamic>.from(e)))
              .where((m) => m.value.isNotEmpty)
              .toList();
        }
      } catch (_) {
        customMoods = [];
      }
    }

    Map<String, dynamic>? themes;
    final themeBytes = files['themes.json'];
    if (themeBytes != null) {
      try {
        final t = jsonDecode(utf8.decode(themeBytes));
        if (t is Map) themes = Map<String, dynamic>.from(t);
      } catch (_) {
        themes = null;
      }
    }

    String? language;
    final settingsBytes = files['settings.json'];
    if (settingsBytes != null) {
      try {
        final st = jsonDecode(utf8.decode(settingsBytes));
        if (st is Map && st['language'] is String) language = st['language'] as String;
      } catch (_) {
        language = null;
      }
    }

    return ArchiveImportResult(
      total: loadAll().length,
      added: addedCount,
      updated: updatedCount,
      customMoods: customMoods,
      themes: themes,
      language: language,
    );
  }
}

class ArchiveImportResult {
  final int total;
  final int added;
  final int updated;
  final List<MoodDefinition> customMoods;
  final Map<String, dynamic>? themes;
  final String? language;

  const ArchiveImportResult({
    required this.total,
    required this.added,
    required this.updated,
    this.customMoods = const [],
    this.themes,
    this.language,
  });
}

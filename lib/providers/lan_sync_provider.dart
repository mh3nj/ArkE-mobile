// lib/providers/lan_sync_provider.dart
// Owns the Hot Sync host and client for the whole app session, so the host
// keeps running if the sync sheet is closed and every import refreshes all
// data providers (memories, moods, themes). Also keeps per-device sync
// history, finds hosts with UDP broadcast, skips unchanged devices, and
// supports smaller (thumbnail) photo transfer.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/arke_repository.dart';
import '../data/lan_sync.dart';
import 'memories_provider.dart';
import 'mood_provider.dart';
import 'repository_providers.dart';
import 'theme_provider.dart';

class LanSyncState {
  final bool hosting;
  final bool busy;
  final String code;
  final int port;
  final List<String> addresses;
  final String? status;
  final bool statusIsError;
  final String? pendingLanguage;
  final bool smallPhotos;
  final bool discovering;
  final List<String> discovered;
  final List<Map<String, dynamic>> history;

  const LanSyncState({
    this.hosting = false,
    this.busy = false,
    this.code = '',
    this.port = kDefaultSyncPort,
    this.addresses = const [],
    this.status,
    this.statusIsError = false,
    this.pendingLanguage,
    this.smallPhotos = false,
    this.discovering = false,
    this.discovered = const [],
    this.history = const [],
  });

  LanSyncState copyWith({
    bool? hosting,
    bool? busy,
    String? code,
    int? port,
    List<String>? addresses,
    String? status,
    bool clearStatus = false,
    bool? statusIsError,
    String? pendingLanguage,
    bool clearLanguage = false,
    bool? smallPhotos,
    bool? discovering,
    List<String>? discovered,
    List<Map<String, dynamic>>? history,
  }) {
    return LanSyncState(
      hosting: hosting ?? this.hosting,
      busy: busy ?? this.busy,
      code: code ?? this.code,
      port: port ?? this.port,
      addresses: addresses ?? this.addresses,
      status: clearStatus ? null : (status ?? this.status),
      statusIsError: statusIsError ?? this.statusIsError,
      pendingLanguage: clearLanguage ? null : (pendingLanguage ?? this.pendingLanguage),
      smallPhotos: smallPhotos ?? this.smallPhotos,
      discovering: discovering ?? this.discovering,
      discovered: discovered ?? this.discovered,
      history: history ?? this.history,
    );
  }
}

class LanSyncNotifier extends StateNotifier<LanSyncState> {
  final Ref _ref;
  final LanSyncHost _host = LanSyncHost();
  List<Map<String, dynamic>> _history = [];
  bool _historyLoaded = false;

  LanSyncNotifier(this._ref) : super(const LanSyncState());

  Future<File> _historyFile() async {
    final docs = await getApplicationDocumentsDirectory();
    return File(p.join(docs.path, 'arke_sync_history.json'));
  }

  Future<void> loadHistory() async {
    if (_historyLoaded) return;
    _historyLoaded = true;
    try {
      final f = await _historyFile();
      if (await f.exists()) {
        final d = jsonDecode(await f.readAsString());
        if (d is List) {
          _history = d.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
      }
    } catch (_) {}
    state = state.copyWith(history: List<Map<String, dynamic>>.from(_history));
  }

  Future<void> _saveHistory() async {
    try {
      final f = await _historyFile();
      await f.writeAsString(jsonEncode(_history.take(8).toList()));
    } catch (_) {}
    state = state.copyWith(history: List<Map<String, dynamic>>.from(_history));
  }

  void setSmallPhotos(bool value) {
    state = state.copyWith(smallPhotos: value);
  }

  Future<List<int>> buildArchiveBytes({String language = 'en'}) async {
    return _ref.read(arkERepositoryProvider).buildArchiveBytes(
          customMoods: _ref.read(moodRepositoryProvider).customMoods,
          themes: _ref.read(themeRepositoryProvider).exportThemesJson(),
          settings: {'language': language},
          useThumbnails: state.smallPhotos,
        );
  }

  Future<ArchiveImportResult> importArchiveBytes(List<int> bytes) async {
    final result = await _ref.read(arkERepositoryProvider).importArchiveBytes(bytes);
    if (result.customMoods.isNotEmpty) {
      await _ref.read(moodRepositoryProvider).mergeCustomMoods(result.customMoods);
    }
    if (result.themes != null) {
      await _ref.read(themeRepositoryProvider).mergeFromArchive(result.themes!);
    }
    _ref.read(memoriesProvider.notifier).reload();
    _ref.read(moodsProvider.notifier).reload();
    _ref.read(themeProvider.notifier).reload();
    final lang = result.language;
    if (lang != null && lang.isNotEmpty) {
      state = state.copyWith(pendingLanguage: lang);
    }
    return result;
  }

  void clearPendingLanguage() {
    state = state.copyWith(clearLanguage: true);
  }

  Future<void> startHosting({String language = 'en'}) async {
    if (_host.running) return;
    try {
      await _host.start(
        buildArchive: () => buildArchiveBytes(language: language),
        importArchive: importArchiveBytes,
        stamp: () => _ref.read(arkERepositoryProvider).archiveStamp(),
      );
      final addrs = await _host.addresses();
      state = state.copyWith(
        hosting: true,
        code: _host.code,
        port: _host.port,
        addresses: addrs,
        clearStatus: true,
      );
    } catch (e) {
      state = state.copyWith(hosting: false, status: '$e', statusIsError: true);
    }
  }

  Future<void> stopHosting() async {
    await _host.stop();
    state = state.copyWith(hosting: false, clearStatus: true);
  }

  /// Finds Hot Sync hosts on this network. If a found host is a known device
  /// with a saved pairing code, syncs with it automatically.
  Future<void> discoverAndMaybeSync({String language = 'en'}) async {
    if (state.discovering) return;
    await loadHistory();
    state = state.copyWith(discovering: true);
    try {
      final found = await discoverSyncHosts();
      final addrs = found.map((f) => '${f.address}:${f.port}').toList();
      state = state.copyWith(discovering: false, discovered: addrs);
      if (found.isEmpty) return;
      for (final host in found) {
        for (final h in _history) {
          final code = '${h['code'] ?? ''}';
          final name = '${h['name'] ?? ''}';
          if (code.isEmpty || name.isEmpty) continue;
          if (name == host.name) {
            await syncWith(address: '${host.address}:${host.port}', code: code, language: language);
            return;
          }
        }
      }
    } catch (_) {
      state = state.copyWith(discovering: false);
    }
  }

  Future<void> syncWith({
    required String address,
    required String code,
    String language = 'en',
  }) async {
    if (state.busy) return;
    await loadHistory();
    final pairCode = code.trim();
    late String base;
    try {
      base = normalizeSyncAddress(address);
    } catch (e) {
      state = state.copyWith(status: '$e', statusIsError: true);
      return;
    }
    state = state.copyWith(busy: true, clearStatus: true);
    try {
      final info = await LanSyncClient.info(address);
      final stamp = (info['stamp'] as String?) ?? '';
      final name = (info['name'] as String?) ?? '';
      Map<String, dynamic>? known;
      for (final h in _history) {
        if (h['address'] == base) {
          known = h;
          break;
        }
      }
      if (stamp.isNotEmpty && known != null && known['stamp'] == stamp && known['code'] == pairCode) {
        known['lastSyncAt'] = DateTime.now().toUtc().toIso8601String();
        _history = [known, ..._history.where((h) => h['address'] != base)];
        await _saveHistory();
        state = state.copyWith(busy: false, status: 'uptodate', statusIsError: false);
        return;
      }
      await LanSyncClient.sync(
        address: address,
        code: pairCode,
        buildArchive: () => buildArchiveBytes(language: language),
        importArchive: importArchiveBytes,
      );
      final after = await LanSyncClient.info(address);
      final afterStamp = (after['stamp'] as String?) ?? '';
      final afterName = (after['name'] as String?) ?? name;
      final count = _ref.read(arkERepositoryProvider).loadAll().length;
      final record = <String, dynamic>{
        'address': base,
        'code': pairCode,
        'name': afterName.isNotEmpty ? afterName : (known?['name'] ?? ''),
        'stamp': afterStamp,
        'count': count,
        'lastSyncAt': DateTime.now().toUtc().toIso8601String(),
      };
      _history = [record, ..._history.where((h) => h['address'] != base)];
      await _saveHistory();
      state = state.copyWith(busy: false, status: 'done:$count', statusIsError: false);
    } catch (e) {
      state = state.copyWith(busy: false, status: '$e', statusIsError: true);
    }
  }
}

final lanSyncProvider = StateNotifierProvider<LanSyncNotifier, LanSyncState>((ref) {
  return LanSyncNotifier(ref);
});

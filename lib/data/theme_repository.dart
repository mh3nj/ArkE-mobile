// lib/data/theme_repository.dart
import 'dart:convert';

import 'package:hive/hive.dart';

import '../models/arke_theme.dart';
import '../theme/mh3nj_presets.dart';

const String kThemeStudioBoxName = 'theme_studio';
const String _kActiveThemeIdKey = 'active_theme_id';
const String _kActiveSnapshotKey = 'active_theme_snapshot';
const String _kCustomThemesKey = 'custom_themes';
const String _kOverridesKey = 'overridden_presets';

class ThemeRepository {
  final Box<String> _box;

  ThemeRepository(this._box);

  static Future<ThemeRepository> open() async {
    final box = await Hive.openBox<String>(kThemeStudioBoxName);
    return ThemeRepository(box);
  }

  Map<String, ArkETheme> loadOverrides() {
    final raw = _box.get(_kOverridesKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (k, v) => MapEntry(k, ArkETheme.fromJson(v as Map<String, dynamic>).copyWith(id: k, isCustom: false, isEdited: true)),
      );
    } catch (_) {
      return {};
    }
  }

  List<ArkETheme> loadCustomThemes() {
    final raw = _box.get(_kCustomThemesKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.map((e) => ArkETheme.fromJson(e as Map<String, dynamic>).copyWith(isCustom: true)).toList();
    } catch (_) {
      return [];
    }
  }

  List<ArkETheme> loadAllThemes() {
    final overrides = loadOverrides();
    final custom = loadCustomThemes();
    return mergeThemes(overrides, custom);
  }

  static List<ArkETheme> mergeThemes(Map<String, ArkETheme> overrides, List<ArkETheme> custom) {
    final presets = kMh3njPresets.map((p) {
      final ov = overrides[p.id];
      return ov != null ? ov.copyWith(id: p.id, family: p.family, isCustom: false, isEdited: true) : p;
    });
    return [...presets, ...custom.map((c) => c.copyWith(isCustom: true))];
  }

  String loadActiveThemeId() => _box.get(_kActiveThemeIdKey) ?? kDefaultThemeId;

  ArkETheme loadSavedActiveTheme() {
    final all = loadAllThemes();
    final id = loadActiveThemeId();
    for (final t in all) {
      if (t.id == id) return t;
    }
    final snapRaw = _box.get(_kActiveSnapshotKey);
    if (snapRaw != null) {
      try {
        return ArkETheme.fromJson(jsonDecode(snapRaw) as Map<String, dynamic>);
      } catch (_) {}
    }
    return kMh3njPresets.firstWhere((t) => t.id == kDefaultThemeId, orElse: () => kMh3njPresets.first);
  }

  Future<void> saveActiveTheme(ArkETheme theme) async {
    await _box.put(_kActiveThemeIdKey, theme.id);
    await _box.put(_kActiveSnapshotKey, jsonEncode(theme.toJson()));
  }

  Future<void> saveCollections(Map<String, ArkETheme> overrides, List<ArkETheme> customThemes) async {
    final ovMap = overrides.map((k, v) => MapEntry(k, v.toJson()));
    await _box.put(_kOverridesKey, jsonEncode(ovMap));
    await _box.put(_kCustomThemesKey, jsonEncode(customThemes.map((e) => e.toJson()).toList()));
  }

  /// themes.json shape shared with web and desktop.
  Map<String, dynamic> exportThemesJson() {
    final overrides = loadOverrides().map((k, v) => MapEntry(k, v.toJson()));
    final custom = loadCustomThemes().map((e) => e.toJson()).toList();
    return {
      'activeThemeId': loadActiveThemeId(),
      'overrides': overrides,
      'customThemes': custom,
    };
  }

  /// Union-merges themes coming from an archive or a synced device.
  Future<void> mergeFromArchive(Map<String, dynamic> incoming) async {
    final overridesJson = <String, dynamic>{};
    for (final e in loadOverrides().entries) {
      overridesJson[e.key] = e.value.toJson();
    }
    final incOverrides = (incoming['overrides'] as Map<String, dynamic>?) ?? const {};
    for (final e in incOverrides.entries) {
      if (e.value is! Map) continue;
      final t = ArkETheme.fromJson(Map<String, dynamic>.from(e.value as Map))
          .copyWith(id: e.key, isCustom: false, isEdited: true);
      final cur = overridesJson[e.key];
      if (cur == null || jsonEncode(t.toJson()).compareTo(jsonEncode(cur)) > 0) {
        overridesJson[e.key] = t.toJson();
      }
    }

    final customMap = <String, dynamic>{};
    for (final c in loadCustomThemes()) {
      customMap[c.id] = c.toJson();
    }
    final incCustom = (incoming['customThemes'] as List<dynamic>?) ?? const [];
    for (final raw in incCustom) {
      if (raw is! Map) continue;
      final t = ArkETheme.fromJson(Map<String, dynamic>.from(raw)).copyWith(isCustom: true);
      if (t.id.isEmpty) continue;
      final cur = customMap[t.id];
      if (cur == null || jsonEncode(t.toJson()).compareTo(jsonEncode(cur)) > 0) {
        customMap[t.id] = t.toJson();
      }
    }

    await _box.put(_kOverridesKey, jsonEncode(overridesJson));
    await _box.put(_kCustomThemesKey, jsonEncode(customMap.values.toList()));

    final incActive = incoming['activeThemeId'] as String?;
    if (incActive != null && incActive.isNotEmpty && incActive != kDefaultThemeId) {
      final curActive = loadActiveThemeId();
      if (curActive == kDefaultThemeId) {
        await _box.put(_kActiveThemeIdKey, incActive);
        for (final t in loadAllThemes()) {
          if (t.id == incActive) {
            await _box.put(_kActiveSnapshotKey, jsonEncode(t.toJson()));
            break;
          }
        }
      }
    }
  }
}

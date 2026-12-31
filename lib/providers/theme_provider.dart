// lib/providers/theme_provider.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/theme_repository.dart';
import '../models/arke_theme.dart';
import '../theme/mh3nj_presets.dart';
import 'repository_providers.dart';

class ThemeStudioState {
  final List<ArkETheme> allThemes;
  final Map<String, ArkETheme> overrides;
  final List<ArkETheme> customThemes;
  final ArkETheme activeTheme;

  const ThemeStudioState({
    required this.allThemes,
    required this.overrides,
    required this.customThemes,
    required this.activeTheme,
  });

  ThemeStudioState copyWith({
    List<ArkETheme>? allThemes,
    Map<String, ArkETheme>? overrides,
    List<ArkETheme>? customThemes,
    ArkETheme? activeTheme,
  }) {
    return ThemeStudioState(
      allThemes: allThemes ?? this.allThemes,
      overrides: overrides ?? this.overrides,
      customThemes: customThemes ?? this.customThemes,
      activeTheme: activeTheme ?? this.activeTheme,
    );
  }
}

class ThemeNotifier extends StateNotifier<ThemeStudioState> {
  final ThemeRepository _repo;

  ThemeNotifier(this._repo) : super(_initialState(_repo));

  static ThemeStudioState _initialState(ThemeRepository repo) {
    final overrides = repo.loadOverrides();
    final custom = repo.loadCustomThemes();
    final all = ThemeRepository.mergeThemes(overrides, custom);
    final active = repo.loadSavedActiveTheme();
    return ThemeStudioState(
      allThemes: all,
      overrides: overrides,
      customThemes: custom,
      activeTheme: active,
    );
  }

  void reload() {
    state = _initialState(_repo);
  }

  /// Apply temporarily in-memory (live preview without overwriting saved choice)
  void applyPreview(ArkETheme theme) {
    state = state.copyWith(activeTheme: theme);
  }

  /// Apply AND persist forever as active selection
  Future<void> applyAndSave(ArkETheme theme) async {
    state = state.copyWith(activeTheme: theme);
    await _repo.saveActiveTheme(theme);
  }

  /// Create or update a theme in storage (without forcing active unless already active)
  Future<ArkETheme> saveTheme(ArkETheme theme, {bool isNew = false}) async {
    final cleanName = theme.name.trim().isEmpty ? 'Untitled Theme' : theme.name.trim();
    final normalized = theme.copyWith(
      name: cleanName,
      bgHex: ArkETheme.normalizeHex(theme.bgHex, '#43262b'),
      bg2Hex: ArkETheme.normalizeHex(theme.bg2Hex, '#3d2227'),
      fgHex: ArkETheme.normalizeHex(theme.fgHex, '#f2e8e9'),
      fgMutedHex: ArkETheme.normalizeHex(theme.fgMutedHex, '#b19196'),
      accentHex: ArkETheme.normalizeHex(theme.accentHex, '#ef8093'),
      lineHex: ArkETheme.normalizeHex(theme.lineHex, '#1d1113'),
    );

    final nextOverrides = Map<String, ArkETheme>.from(state.overrides);
    var nextCustom = List<ArkETheme>.from(state.customThemes);
    late ArkETheme saved;

    final isPreset = !isNew && kMh3njPresets.any((p) => p.id == normalized.id);
    if (isPreset) {
      saved = normalized.copyWith(isCustom: false, isEdited: true);
      nextOverrides[saved.id] = saved;
    } else if (!isNew && nextCustom.any((c) => c.id == normalized.id)) {
      saved = normalized.copyWith(isCustom: true, isEdited: false);
      nextCustom = [for (final c in nextCustom) if (c.id == saved.id) saved else c];
    } else {
      final newId = 'custom-${DateTime.now().millisecondsSinceEpoch}';
      saved = normalized.copyWith(
        id: newId,
        family: normalized.family.isEmpty ? 'Custom' : normalized.family,
        isCustom: true,
        isEdited: false,
      );
      nextCustom.add(saved);
    }

    final merged = ThemeRepository.mergeThemes(nextOverrides, nextCustom);
    final updatedActive = state.activeTheme.id == saved.id ? saved : state.activeTheme;
    state = state.copyWith(
      allThemes: merged,
      overrides: nextOverrides,
      customThemes: nextCustom,
      activeTheme: updatedActive,
    );
    await _repo.saveCollections(nextOverrides, nextCustom);
    if (updatedActive.id == saved.id) {
      await _repo.saveActiveTheme(saved);
    }
    return saved;
  }

  Future<ArkETheme> duplicateTheme(ArkETheme source) async {
    return saveTheme(
      source.copyWith(
        id: 'draft',
        name: '${source.name} Copy',
        family: 'Custom',
        isCustom: true,
        isEdited: false,
      ),
      isNew: true,
    );
  }

  Future<void> deleteOrReset(String themeId) async {
    final nextOverrides = Map<String, ArkETheme>.from(state.overrides);
    var nextCustom = List<ArkETheme>.from(state.customThemes);

    final isPreset = kMh3njPresets.any((p) => p.id == themeId);
    if (isPreset) {
      nextOverrides.remove(themeId);
    } else {
      nextCustom = nextCustom.where((c) => c.id != themeId).toList();
    }

    final merged = ThemeRepository.mergeThemes(nextOverrides, nextCustom);
    var nextActive = state.activeTheme;
    if (isPreset && state.activeTheme.id == themeId) {
      nextActive = merged.firstWhere((t) => t.id == themeId, orElse: () => kMh3njPresets.first);
    } else if (!isPreset && state.activeTheme.id == themeId) {
      nextActive = merged.firstWhere((t) => t.id == kDefaultThemeId, orElse: () => kMh3njPresets.first);
    }

    state = state.copyWith(
      allThemes: merged,
      overrides: nextOverrides,
      customThemes: nextCustom,
      activeTheme: nextActive,
    );
    await _repo.saveCollections(nextOverrides, nextCustom);
    await _repo.saveActiveTheme(nextActive);
  }
}

final themeProvider = StateNotifierProvider<ThemeNotifier, ThemeStudioState>((ref) {
  return ThemeNotifier(ref.read(themeRepositoryProvider));
});

final activeThemeProvider = Provider<ArkETheme>((ref) {
  return ref.watch(themeProvider.select((s) => s.activeTheme));
});

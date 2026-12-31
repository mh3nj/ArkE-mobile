// test/theme_repository_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:ark_e/models/arke_theme.dart';
import 'package:ark_e/theme/mh3nj_presets.dart';
import 'package:ark_e/data/theme_repository.dart';

void main() {
  test('kMh3njPresets includes all 34 light and dark mh3nj themes', () {
    expect(kMh3njPresets.length, 34);
    final families = kMh3njPresets.map((t) => t.family).toSet();
    expect(families.length, 17);
  });

  test('ArkETheme JSON round-trip and hex normalization', () {
    final original = kMh3njPresets.first;
    final roundTrip = ArkETheme.fromJson(original.toJson());
    expect(roundTrip.id, original.id);
    expect(roundTrip.bgHex, original.bgHex);
    expect(roundTrip.accentHex, original.accentHex);
    expect(ArkETheme.normalizeHex('ef8093', '#000000'), '#ef8093');
    expect(ArkETheme.normalizeHex('bad-hex', '#43262b'), '#43262b');
  });

  test('mergeThemes applies preset overrides and appends custom themes', () {
    final override = kMh3njPresets.first.copyWith(accentHex: '#ff3366', isEdited: true);
    const custom = ArkETheme(
      id: 'custom-1',
      name: 'My Rose',
      family: 'Custom',
      isDark: true,
      bgHex: '#181014',
      bg2Hex: '#22161c',
      fgHex: '#f6edf2',
      fgMutedHex: '#9e8592',
      accentHex: '#f06292',
      lineHex: '#33202a',
      isCustom: true,
    );

    final merged = ThemeRepository.mergeThemes({override.id: override}, [custom]);
    expect(merged.length, 35);
    expect(merged.first.accentHex, '#ff3366');
    expect(merged.first.isEdited, true);
    expect(merged.last.id, 'custom-1');
    expect(merged.last.isCustom, true);
  });
}

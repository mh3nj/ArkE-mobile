// lib/models/arke_theme.dart
import 'package:flutter/material.dart';

class ArkETheme {
  final String id;
  final String name;
  final String family;
  final bool isDark;
  final String bgHex;
  final String bg2Hex;
  final String fgHex;
  final String fgMutedHex;
  final String accentHex;
  final String lineHex;
  final bool isCustom;
  final bool isEdited;

  const ArkETheme({
    required this.id,
    required this.name,
    required this.family,
    required this.isDark,
    required this.bgHex,
    required this.bg2Hex,
    required this.fgHex,
    required this.fgMutedHex,
    required this.accentHex,
    required this.lineHex,
    this.isCustom = false,
    this.isEdited = false,
  });

  Color get bg => parseHexColor(bgHex, const Color(0xFF43262B));
  Color get bg2 => parseHexColor(bg2Hex, const Color(0xFF3D2227));
  Color get fg => parseHexColor(fgHex, const Color(0xFFF2E8E9));
  Color get fgMuted => parseHexColor(fgMutedHex, const Color(0xFFB19196));
  Color get accent => parseHexColor(accentHex, const Color(0xFFEF8093));
  Color get line => parseHexColor(lineHex, const Color(0xFF1D1113));

  Color get onAccent {
    final c = accent;
    final lum = (0.299 * c.red + 0.587 * c.green + 0.114 * c.blue) / 255.0;
    return lum > 0.58 ? const Color(0xFF111111) : Colors.white;
  }

  Color get scrim => (isDark ? Colors.black : bg).withOpacity(0.84);
  Color get scrimStrong => (isDark ? Colors.black : bg).withOpacity(0.92);
  Color get surfaceCard => bg2.withOpacity(isDark ? 0.88 : 0.92);
  Color get danger => isDark ? const Color(0xFFF87171) : const Color(0xFFC0203B);
  Color get ok => const Color(0xFF6BC577);

  Color get bgColor => bg;
  Color get surfaceColor => bg2;
  Color get surfaceElevated => Color.lerp(bg2, fg, isDark ? 0.05 : 0.03) ?? bg2;
  Color get fgColor => fg;
  Color get fgSecondary => fg.withOpacity(0.84);
  Color get fgMutedColor => fgMuted;
  Color get fgSubtle => fgMuted.withOpacity(0.72);
  Color get accentColor => accent;
  Color get accentSoft => accent.withOpacity(0.18);
  Color get borderSubtle => line.withOpacity(0.7);
  Color get borderMedium => line;
  Color get dangerColor => danger;

  ArkETheme copyWith({
    String? id,
    String? name,
    String? family,
    bool? isDark,
    String? bgHex,
    String? bg2Hex,
    String? fgHex,
    String? fgMutedHex,
    String? accentHex,
    String? lineHex,
    bool? isCustom,
    bool? isEdited,
  }) {
    return ArkETheme(
      id: id ?? this.id,
      name: name ?? this.name,
      family: family ?? this.family,
      isDark: isDark ?? this.isDark,
      bgHex: bgHex ?? this.bgHex,
      bg2Hex: bg2Hex ?? this.bg2Hex,
      fgHex: fgHex ?? this.fgHex,
      fgMutedHex: fgMutedHex ?? this.fgMutedHex,
      accentHex: accentHex ?? this.accentHex,
      lineHex: lineHex ?? this.lineHex,
      isCustom: isCustom ?? this.isCustom,
      isEdited: isEdited ?? this.isEdited,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'family': family,
        'variant': isDark ? 'dark' : 'light',
        'bg': bgHex,
        'bg2': bg2Hex,
        'fg': fgHex,
        'fgMuted': fgMutedHex,
        'accent': accentHex,
        'line': lineHex,
        'isCustom': isCustom,
        'isEdited': isEdited,
      };

  factory ArkETheme.fromJson(Map<String, dynamic> json) => ArkETheme(
        id: json['id'] as String,
        name: json['name'] as String,
        family: (json['family'] as String?) ?? 'Custom',
        isDark: (json['variant'] as String?) != 'light',
        bgHex: normalizeHex((json['bg'] as String?) ?? '#43262b', '#43262b'),
        bg2Hex: normalizeHex((json['bg2'] as String?) ?? '#3d2227', '#3d2227'),
        fgHex: normalizeHex((json['fg'] as String?) ?? '#f2e8e9', '#f2e8e9'),
        fgMutedHex: normalizeHex((json['fgMuted'] as String?) ?? '#b19196', '#b19196'),
        accentHex: normalizeHex((json['accent'] as String?) ?? '#ef8093', '#ef8093'),
        lineHex: normalizeHex((json['line'] as String?) ?? '#1d1113', '#1d1113'),
        isCustom: (json['isCustom'] as bool?) ?? false,
        isEdited: (json['isEdited'] as bool?) ?? false,
      );

  static String normalizeHex(String raw, String fallback) {
    final cleaned = raw.trim().replaceFirst('#', '');
    if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(cleaned)) {
      return '#${cleaned.toLowerCase()}';
    }
    return fallback;
  }

  static Color parseHexColor(String hex, Color fallback) {
    final cleaned = hex.trim().replaceFirst('#', '');
    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(cleaned)) return fallback;
    return Color(0xFF000000 | int.parse(cleaned, radix: 16));
  }

  static String toHex(Color color) {
    final argb = color.value.toRadixString(16).padLeft(8, '0');
    return '#${argb.substring(2).toLowerCase()}';
  }
}

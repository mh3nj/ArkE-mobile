// lib/theme/mh3nj_presets.dart
import '../models/arke_theme.dart';

const String kDefaultThemeId = 'anar-dark';

// Exact palettes extracted from /themes/mh3nj-themes/*.json (17 families x Light & Dark = 34 presets)
const List<ArkETheme> kMh3njPresets = [
  ArkETheme(id: 'anar-dark', family: 'Anar', name: 'Anar Dark', isDark: true, bgHex: '#43262b', bg2Hex: '#3d2227', fgHex: '#f2e8e9', fgMutedHex: '#b19196', accentHex: '#ef8093', lineHex: '#1d1113'),
  ArkETheme(id: 'anar-light', family: 'Anar', name: 'Anar Light', isDark: false, bgHex: '#eed9dd', bg2Hex: '#eaced3', fgHex: '#17080a', fgMutedHex: '#885d64', accentHex: '#c0203b', lineHex: '#d0939d'),
  ArkETheme(id: 'baran-dark', family: 'Baran', name: 'Baran Dark', isDark: true, bgHex: '#2e343b', bg2Hex: '#292f36', fgHex: '#eaedef', fgMutedHex: '#9aa0a8', accentHex: '#8bbde4', lineHex: '#14171a'),
  ArkETheme(id: 'baran-light', family: 'Baran', name: 'Baran Light', isDark: false, bgHex: '#dfe3e9', bg2Hex: '#d6dbe2', fgHex: '#0c0f13', fgMutedHex: '#68717d', accentHex: '#2f79b1', lineHex: '#a3b0c0'),
  ArkETheme(id: 'ember-dark', family: 'Ember', name: 'Ember Dark', isDark: true, bgHex: '#372c27', bg2Hex: '#332924', fgHex: '#f2ebe8', fgMutedHex: '#b09b92', accentHex: '#d38a73', lineHex: '#1d1714'),
  ArkETheme(id: 'ember-light', family: 'Ember', name: 'Ember Light', isDark: false, bgHex: '#ede8e5', bg2Hex: '#e9e2df', fgHex: '#170c08', fgMutedHex: '#876a5e', accentHex: '#994329', lineHex: '#cfc0ba'),
  ArkETheme(id: 'firouzeh-dark', family: 'Firouzeh', name: 'Firouzeh Dark', isDark: true, bgHex: '#284141', bg2Hex: '#243b3b', fgHex: '#e8f2f2', fgMutedHex: '#93afaf', accentHex: '#ef9180', lineHex: '#111d1d'),
  ArkETheme(id: 'firouzeh-light', family: 'Firouzeh', name: 'Firouzeh Light', isDark: false, bgHex: '#daeeed', bg2Hex: '#d0e8e8', fgHex: '#081716', fgMutedHex: '#5f8685', accentHex: '#c03820', lineHex: '#95cecd'),
  ArkETheme(id: 'harbor-dark', family: 'Harbor', name: 'Harbor Dark', isDark: true, bgHex: '#28323a', bg2Hex: '#252f36', fgHex: '#e8eef2', fgMutedHex: '#92a3b0', accentHex: '#7fb9d2', lineHex: '#14191d'),
  ArkETheme(id: 'harbor-light', family: 'Harbor', name: 'Harbor Light', isDark: false, bgHex: '#e5e9ec', bg2Hex: '#dfe3e7', fgHex: '#081017', fgMutedHex: '#5e7687', accentHex: '#2c6f8c', lineHex: '#bac3cb'),
  ArkETheme(id: 'heather-dark', family: 'Heather', name: 'Heather Dark', isDark: true, bgHex: '#352836', bg2Hex: '#312531', fgHex: '#f1e8f2', fgMutedHex: '#ae92b0', accentHex: '#c28bd0', lineHex: '#19131a'),
  ArkETheme(id: 'heather-light', family: 'Heather', name: 'Heather Light', isDark: false, bgHex: '#ebe6eb', bg2Hex: '#e6dfe6', fgHex: '#160817', fgMutedHex: '#855e87', accentHex: '#813993', lineHex: '#c9bbc9'),
  ArkETheme(id: 'kahroba-dark', family: 'Kahroba', name: 'Kahroba Dark', isDark: true, bgHex: '#423627', bg2Hex: '#3c3123', fgHex: '#f2eee8', fgMutedHex: '#b0a392', accentHex: '#ecbe83', lineHex: '#1d1811'),
  ArkETheme(id: 'kahroba-light', family: 'Kahroba', name: 'Kahroba Light', isDark: false, bgHex: '#eee5da', bg2Hex: '#e9decf', fgHex: '#171008', fgMutedHex: '#87755e', accentHex: '#bc7a24', lineHex: '#cfb594'),
  ArkETheme(id: 'linen-dark', family: 'Linen', name: 'Linen Dark', isDark: true, bgHex: '#383227', bg2Hex: '#342e24', fgHex: '#f2eee8', fgMutedHex: '#b0a592', accentHex: '#d8a579', lineHex: '#1d1a14'),
  ArkETheme(id: 'linen-light', family: 'Linen', name: 'Linen Light', isDark: false, bgHex: '#efece7', bg2Hex: '#ebe7e0', fgHex: '#171108', fgMutedHex: '#87785e', accentHex: '#995d29', lineHex: '#d4ccbf'),
  ArkETheme(id: 'moss-dark', family: 'Moss', name: 'Moss Dark', isDark: true, bgHex: '#2a3627', bg2Hex: '#273224', fgHex: '#eaf2e8', fgMutedHex: '#98b092', accentHex: '#7dca8c', lineHex: '#141a13'),
  ArkETheme(id: 'moss-light', family: 'Moss', name: 'Moss Light', isDark: false, bgHex: '#e3e9e2', bg2Hex: '#dde3db', fgHex: '#0b1708', fgMutedHex: '#66875e', accentHex: '#2c773b', lineHex: '#b8c6b5'),
  ArkETheme(id: 'nilofar-dark', family: 'Nilofar', name: 'Nilofar Dark', isDark: true, bgHex: '#293d40', bg2Hex: '#25373a', fgHex: '#e9f0f1', fgMutedHex: '#94aaae', accentHex: '#86d4e9', lineHex: '#121b1c'),
  ArkETheme(id: 'nilofar-light', family: 'Nilofar', name: 'Nilofar Light', isDark: false, bgHex: '#dceaec', bg2Hex: '#d1e4e7', fgHex: '#091416', fgMutedHex: '#617f84', accentHex: '#2899b8', lineHex: '#98c3cb'),
  ArkETheme(id: 'quartz-dark', family: 'Quartz', name: 'Quartz Dark', isDark: true, bgHex: '#2d2f34', bg2Hex: '#292b30', fgHex: '#e8ebf2', fgMutedHex: '#929cb0', accentHex: '#91a3d4', lineHex: '#151618'),
  ArkETheme(id: 'quartz-light', family: 'Quartz', name: 'Quartz Light', isDark: false, bgHex: '#e7e8e9', bg2Hex: '#e0e1e3', fgHex: '#080d17', fgMutedHex: '#5e6c87', accentHex: '#375095', lineHex: '#bdbfc3'),
  ArkETheme(id: 'sepehr-dark', family: 'Sepehr', name: 'Sepehr Dark', isDark: true, bgHex: '#272c42', bg2Hex: '#23283c', fgHex: '#e8eaf2', fgMutedHex: '#9298b0', accentHex: '#8398ec', lineHex: '#11131d'),
  ArkETheme(id: 'sepehr-light', family: 'Sepehr', name: 'Sepehr Light', isDark: false, bgHex: '#dadeee', bg2Hex: '#cfd4e9', fgHex: '#080b17', fgMutedHex: '#5e6687', accentHex: '#2442bc', lineHex: '#94a0cf'),
  ArkETheme(id: 'setareh-dark', family: 'Setareh', name: 'Setareh Dark', isDark: true, bgHex: '#2c2a35', bg2Hex: '#27262f', fgHex: '#e6e5eb', fgMutedHex: '#9795a3', accentHex: '#a69dd2', lineHex: '#111014'),
  ArkETheme(id: 'setareh-light', family: 'Setareh', name: 'Setareh Light', isDark: false, bgHex: '#e1e0e8', bg2Hex: '#d8d7e1', fgHex: '#0d0c13', fgMutedHex: '#6d6a7b', accentHex: '#574a96', lineHex: '#a9a5be'),
  ArkETheme(id: 'simorgh-dark', family: 'Simorgh', name: 'Simorgh Dark', isDark: true, bgHex: '#32233c', bg2Hex: '#2d1f36', fgHex: '#e9e1ee', fgMutedHex: '#9f8cac', accentHex: '#efbf80', lineHex: '#130d17'),
  ArkETheme(id: 'simorgh-light', family: 'Simorgh', name: 'Simorgh Light', isDark: false, bgHex: '#e6daee', bg2Hex: '#dfcfe9', fgHex: '#110817', fgMutedHex: '#775e87', accentHex: '#c07b20', lineHex: '#b794cf'),
  ArkETheme(id: 'yasi-dark', family: 'Yasi', name: 'Yasi Dark', isDark: true, bgHex: '#2a2742', bg2Hex: '#26233c', fgHex: '#e9e8f2', fgMutedHex: '#9592b0', accentHex: '#9383ec', lineHex: '#12111d'),
  ArkETheme(id: 'yasi-light', family: 'Yasi', name: 'Yasi Light', isDark: false, bgHex: '#dcdaee', bg2Hex: '#d2cfe9', fgHex: '#0a0817', fgMutedHex: '#635e87', accentHex: '#3b24bc', lineHex: '#9b94cf'),
  ArkETheme(id: 'zafaran-dark', family: 'Zafaran', name: 'Zafaran Dark', isDark: true, bgHex: '#423a27', bg2Hex: '#3c3523', fgHex: '#f2efe8', fgMutedHex: '#b0a892', accentHex: '#efc880', lineHex: '#1d1a11'),
  ArkETheme(id: 'zafaran-light', family: 'Zafaran', name: 'Zafaran Light', isDark: false, bgHex: '#f1ede1', bg2Hex: '#ece6d6', fgHex: '#1f190b', fgMutedHex: '#8d8162', accentHex: '#c08820', lineHex: '#d2c39b'),
  ArkETheme(id: 'zeytoon-dark', family: 'Zeytoon', name: 'Zeytoon Dark', isDark: true, bgHex: '#323f2a', bg2Hex: '#2e3a26', fgHex: '#ecf1e9', fgMutedHex: '#9fad95', accentHex: '#a8e788', lineHex: '#161c12'),
  ArkETheme(id: 'zeytoon-light', family: 'Zeytoon', name: 'Zeytoon Light', isDark: false, bgHex: '#e2ecdc', bg2Hex: '#dae6d2', fgHex: '#0e1609', fgMutedHex: '#6f8362', accentHex: '#59b42c', lineHex: '#adc99a'),
];

// lib/widgets/menu_drawer.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../models/arke_theme.dart';
import '../providers/theme_provider.dart';
import '../theme/app_text_styles.dart';

class _Lang {
  final String code;
  final String label;
  final bool rtl;
  const _Lang(this.code, this.label, {this.rtl = false});
}

const _kLangs = [
  _Lang('en', 'EN'),
  _Lang('fa', 'FA', rtl: true),
  _Lang('de', 'DE'),
  _Lang('ar', 'AR', rtl: true),
  _Lang('tr', 'TR'),
  _Lang('ja', 'JA'),
  _Lang('ko', 'KO'),
  _Lang('zh', 'ZH'),
  _Lang('hi', 'HI'),
];

class MenuDrawer extends ConsumerStatefulWidget {
  final VoidCallback onClose;
  final VoidCallback onAddMemory;
  final VoidCallback onExport;
  final void Function(File) onImport;
  final VoidCallback onSync;
  final VoidCallback onReset;
  final VoidCallback onBackToLanding;
  final VoidCallback onOpenThemeStudio;
  final VoidCallback onAbout;
  final bool hasMemories;

  const MenuDrawer({
    super.key,
    required this.onClose,
    required this.onAddMemory,
    required this.onExport,
    required this.onImport,
    required this.onSync,
    required this.onReset,
    required this.onBackToLanding,
    required this.onOpenThemeStudio,
    required this.onAbout,
    required this.hasMemories,
  });

  @override
  ConsumerState<MenuDrawer> createState() => _MenuDrawerState();
}

class _MenuDrawerState extends ConsumerState<MenuDrawer> {
  bool _showLang = false;

  Future<void> _pickImportFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );
    if (files.isEmpty) return;
    final picked = files.single;
    // Copy the picked file into the app cache so imports work with both
    // local file paths and Android content URIs.
    final bytes = await picked.readAsBytes();
    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}${Platform.pathSeparator}${picked.name}');
    await tempFile.writeAsBytes(bytes, flush: true);
    widget.onImport(tempFile);
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(activeThemeProvider);

    return Stack(
      children: [
        GestureDetector(
          onTap: widget.onClose,
          child: Container(color: theme.scrim),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Container(
            width: 296,
            height: double.infinity,
            decoration: BoxDecoration(
              color: theme.bg,
              border: BorderDirectional(start: BorderSide(color: theme.line)),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  Container(
                    color: theme.bg2,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Image.asset('assets/images/logo_mark.png', width: 18, height: 18),
                            const SizedBox(width: 8),
                            Text('app.menu'.tr(), style: AppTextStyles.mono(fontSize: 12, color: theme.fgMuted, letterSpacing: 2)),
                          ],
                        ),
                        Material(
                          color: theme.bg,
                          shape: const CircleBorder(),
                          child: InkWell(
                            onTap: widget.onClose,
                            customBorder: const CircleBorder(),
                            child: SizedBox(
                              width: 28,
                              height: 28,
                              child: Center(child: Text('✕', style: AppTextStyles.mono(fontSize: 13, color: theme.fgMuted))),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(height: 1, color: theme.line),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _MenuBtn(
                            icon: '+',
                            label: 'app.addMemory'.tr(),
                            theme: theme,
                            onTap: () {
                              widget.onAddMemory();
                              widget.onClose();
                            },
                          ),
                          _MenuBtn(
                            icon: '◐',
                            label: 'app.themeStudio.menuLabel'.tr(),
                            theme: theme,
                            onTap: () {
                              widget.onOpenThemeStudio();
                              widget.onClose();
                            },
                          ),
                          if (widget.hasMemories)
                            _MenuBtn(
                              icon: '↓',
                              label: 'app.exportArchive'.tr(),
                              theme: theme,
                              onTap: () {
                                widget.onExport();
                                widget.onClose();
                              },
                            ),
                          _MenuBtn(icon: '↑', label: 'app.importArchive'.tr(), theme: theme, onTap: _pickImportFile),
                          _MenuBtn(
                            icon: '⇄',
                            label: 'app.sync.menuLabel'.tr(),
                            theme: theme,
                            onTap: () {
                              widget.onSync();
                              widget.onClose();
                            },
                          ),
                          _MenuBtn(
                            icon: '◎',
                            label: 'app.backToLanding'.tr(),
                            theme: theme,
                            onTap: () {
                              widget.onBackToLanding();
                              widget.onClose();
                            },
                          ),
                          const SizedBox(height: 8),
                          _MenuBtn(
                            icon: '🌐',
                            label: '${'app.language'.tr()} · ${_currentLangLabel(context)}',
                            theme: theme,
                            onTap: () => setState(() => _showLang = !_showLang),
                          ),
                          if (_showLang) _LangPicker(theme: theme, onPicked: () => setState(() => _showLang = false)),
                          const SizedBox(height: 24),
                          Container(height: 1, color: theme.line),
                          const SizedBox(height: 8),
                          if (widget.hasMemories)
                            _MenuBtn(
                              icon: '⚠',
                              label: 'app.resetArchive'.tr(),
                              theme: theme,
                              danger: true,
                              onTap: () => _confirmReset(context, theme),
                            ),
                          _MenuBtn(
                            icon: 'ℹ',
                            label: 'app.about.menuLabel'.tr(),
                            theme: theme,
                            onTap: () {
                              widget.onAbout();
                              widget.onClose();
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(height: 1, color: theme.line),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text('app.tagline'.tr(), style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _currentLangLabel(BuildContext context) {
    final code = context.locale.languageCode;
    for (final l in _kLangs) {
      if (l.code == code) return l.label;
    }
    return 'EN';
  }

  Future<void> _confirmReset(BuildContext context, ArkETheme theme) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: theme.bg2,
        content: Text('app.confirmResetArchive'.tr(), style: AppTextStyles.mono(fontSize: 13, color: theme.fg)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text('common.cancel'.tr(), style: AppTextStyles.mono(fontSize: 12, color: theme.fgMuted))),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text('common.delete'.tr(), style: AppTextStyles.mono(fontSize: 12, color: theme.danger))),
        ],
      ),
    );
    if (confirmed == true) {
      widget.onReset();
      widget.onClose();
    }
  }
}

class _MenuBtn extends StatelessWidget {
  final String icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  final ArkETheme theme;

  const _MenuBtn({required this.icon, required this.label, required this.onTap, required this.theme, this.danger = false});

  @override
  Widget build(BuildContext context) {
    final color = danger ? theme.danger : theme.fg;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              SizedBox(
                width: 18,
                child: Text(icon, textAlign: TextAlign.center, style: TextStyle(color: danger ? theme.danger : theme.accent)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label, style: AppTextStyles.mono(fontSize: 12, color: color)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LangPicker extends StatelessWidget {
  final ArkETheme theme;
  final VoidCallback onPicked;
  const _LangPicker({required this.theme, required this.onPicked});

  @override
  Widget build(BuildContext context) {
    final current = context.locale.languageCode;
    return Container(
      margin: const EdgeInsetsDirectional.only(start: 8, top: 4),
      decoration: BoxDecoration(
        color: theme.bg2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final l in _kLangs)
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  context.setLocale(Locale(l.code));
                  onPicked();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Directionality(
                    textDirection: l.rtl ? ui.TextDirection.rtl : ui.TextDirection.ltr,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'app.languages.${l.code}'.tr(),
                          style: AppTextStyles.mono(
                            fontSize: 12,
                            color: current == l.code ? theme.accent : theme.fgMuted,
                            weight: current == l.code ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        Text(l.label, style: AppTextStyles.mono(fontSize: 11, color: theme.fgMuted)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

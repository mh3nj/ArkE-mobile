// lib/screens/app_shell.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../models/arke_theme.dart';
import '../models/memory.dart';
import '../providers/lan_sync_provider.dart';
import '../providers/memories_provider.dart';
import '../providers/repository_providers.dart';
import '../providers/theme_provider.dart';
import '../widgets/menu_drawer.dart';
import '../widgets/toast.dart';
import 'about_modal.dart';
import 'add_memory_modal.dart';
import 'constellation_screen.dart';
import 'gift_screen.dart';
import 'landing_screen.dart';
import 'memory_view_screen.dart';
import 'sync_modal.dart';
import 'theme_studio_modal.dart';

enum _Stage { landing, constellation, memory }

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  _Stage _stage = _Stage.landing;
  String? _currentMemoryId;
  bool _showAddModal = false;
  bool _showMenu = false;
  bool _showThemeStudio = false;
  bool _showAbout = false;
  bool _showSync = false;
  Memory? _giftMemory;

  void _selectMemory(Memory memory) {
    setState(() {
      _currentMemoryId = memory.id;
      _stage = _Stage.memory;
    });
    ref.read(memoriesProvider.notifier).incrementViews(memory.id);
  }

  void _backToConstellation() {
    setState(() {
      _stage = _Stage.constellation;
      _currentMemoryId = null;
    });
  }

  Future<void> _handleExport() async {
    try {
      final file = await ref.read(memoriesProvider.notifier).exportArchiveWithData(
            customMoods: ref.read(moodRepositoryProvider).customMoods,
            themes: ref.read(themeRepositoryProvider).exportThemesJson(),
            settings: {'language': context.locale.languageCode},
          );
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
      ref.read(toastProvider.notifier).show('app.toasts.archiveExported'.tr());
    } catch (e) {
      ref.read(toastProvider.notifier).show(
            'app.toasts.exportFailed'.tr(namedArgs: {'error': '$e'}),
            ToastType.err,
          );
    }
  }

  Future<void> _handleImport(File zipFile) async {
    try {
      final bytes = await zipFile.readAsBytes();
      await ref.read(lanSyncProvider.notifier).importArchiveBytes(bytes);
      ref.read(toastProvider.notifier).show('app.toasts.archiveImported'.tr());
    } catch (e) {
      ref.read(toastProvider.notifier).show(
            'app.toasts.importFailed'.tr(namedArgs: {'error': '$e'}),
            ToastType.err,
          );
    }
  }

  Future<void> _handleReset() async {
    await ref.read(memoriesProvider.notifier).resetArchive();
    ref.read(toastProvider.notifier).show('app.toasts.memoryForgotten'.tr());
  }

  @override
  Widget build(BuildContext context) {
    final memoriesState = ref.watch(memoriesProvider);
    final theme = ref.watch(activeThemeProvider);

    ref.listen<LanSyncState>(lanSyncProvider, (prev, next) {
      final lang = next.pendingLanguage;
      if (lang == null || lang.isEmpty) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (lang != context.locale.languageCode) context.setLocale(Locale(lang));
        ref.read(lanSyncProvider.notifier).clearPendingLanguage();
      });
    });

    if (memoriesState.isLoading) {
      return ColoredBox(
        color: theme.bg,
        child: Center(child: CircularProgressIndicator(color: theme.accent)),
      );
    }

    return Scaffold(
      backgroundColor: theme.bg,
      body: Stack(
        children: [
          IndexedStack(
            index: _stage.index,
            children: [
              LandingScreen(
                hasMemories: memoriesState.hasMemories,
                active: _stage == _Stage.landing,
                onEnter: () => setState(() => _stage = _Stage.constellation),
              ),
              ConstellationScreen(
                onMemorySelect: _selectMemory,
                onAddMemory: () => setState(() => _showAddModal = true),
              ),
              _currentMemoryId == null
                  ? const SizedBox.shrink()
                  : MemoryViewScreen(
                      memoryId: _currentMemoryId!,
                      onOpenGift: (memory) => setState(() => _giftMemory = memory),
                      onDeleted: _backToConstellation,
                    ),
            ],
          ),

          if (_stage != _Stage.landing)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (_stage == _Stage.memory)
                      _HeaderIconButton(icon: Icons.arrow_back, theme: theme, matchTextDirection: true, onTap: _backToConstellation)
                    else
                      const SizedBox(width: 40),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _HeaderIconButton(
                          icon: Icons.palette_outlined,
                          theme: theme,
                          onTap: () => setState(() => _showThemeStudio = true),
                        ),
                        const SizedBox(width: 8),
                        _HeaderIconButton(icon: Icons.menu, theme: theme, onTap: () => setState(() => _showMenu = true)),
                      ],
                    ),
                  ],
                ),
              ),
            )
          else
            SafeArea(
              child: Align(
                alignment: AlignmentDirectional.topEnd,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _HeaderIconButton(
                        icon: Icons.palette_outlined,
                        theme: theme,
                        onTap: () => setState(() => _showThemeStudio = true),
                      ),
                      const SizedBox(width: 8),
                      _HeaderIconButton(icon: Icons.menu, theme: theme, onTap: () => setState(() => _showMenu = true)),
                    ],
                  ),
                ),
              ),
            ),

          if (_showAddModal) AddMemoryModal(onClose: () => setState(() => _showAddModal = false)),

          if (_showMenu)
            MenuDrawer(
              onClose: () => setState(() => _showMenu = false),
              onAddMemory: () => setState(() => _showAddModal = true),
              onExport: _handleExport,
              onImport: _handleImport,
              onSync: () => setState(() => _showSync = true),
              onReset: _handleReset,
              onBackToLanding: () => setState(() {
                _stage = _Stage.landing;
                _currentMemoryId = null;
              }),
              onOpenThemeStudio: () => setState(() => _showThemeStudio = true),
              onAbout: () => setState(() => _showAbout = true),
              hasMemories: memoriesState.hasMemories,
            ),

          if (_showThemeStudio) ThemeStudioModal(onClose: () => setState(() => _showThemeStudio = false)),

          if (_showAbout) AboutModal(onClose: () => setState(() => _showAbout = false)),

          if (_showSync) SyncModal(onClose: () => setState(() => _showSync = false)),

          if (_giftMemory != null)
            GiftScreen(memory: _giftMemory!, onClose: () => setState(() => _giftMemory = null)),

          const ToastOverlay(),
        ],
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  final IconData icon;
  final ArkETheme theme;
  final VoidCallback onTap;
  final bool matchTextDirection;
  const _HeaderIconButton({required this.icon, required this.theme, required this.onTap, this.matchTextDirection = false});

  @override
  Widget build(BuildContext context) {
    final isRtl = Directionality.of(context) == ui.TextDirection.rtl;
    return Material(
      color: theme.bg2.withOpacity(0.85),
      shape: CircleBorder(side: BorderSide(color: theme.line)),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(
            icon,
            size: 18,
            color: theme.fg.withOpacity(0.85),
            textDirection: matchTextDirection ? (isRtl ? ui.TextDirection.rtl : ui.TextDirection.ltr) : null,
          ),
        ),
      ),
    );
  }
}

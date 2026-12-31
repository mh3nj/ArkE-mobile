// lib/screens/sync_modal.dart
// Hot Sync sheet: start sharing this device (address + 6-digit code), or
// enter another device's address and code to run a two-way sync.

import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/arke_theme.dart';
import '../providers/lan_sync_provider.dart';
import '../providers/theme_provider.dart';
import '../theme/app_text_styles.dart';

class SyncModal extends ConsumerStatefulWidget {
  final VoidCallback onClose;
  const SyncModal({super.key, required this.onClose});

  @override
  ConsumerState<SyncModal> createState() => _SyncModalState();
}

class _SyncModalState extends ConsumerState<SyncModal> {
  final TextEditingController _addressCtrl = TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final notifier = ref.read(lanSyncProvider.notifier);
      await notifier.loadHistory();
      if (!mounted) return;
      final hist = ref.read(lanSyncProvider).history;
      if (hist.isNotEmpty) {
        if (_addressCtrl.text.isEmpty) _addressCtrl.text = '${hist.first['address'] ?? ''}';
        if (_codeCtrl.text.isEmpty) _codeCtrl.text = '${hist.first['code'] ?? ''}';
      }
      if (_addressCtrl.text.isEmpty) {
        await notifier.discoverAndMaybeSync(language: context.locale.languageCode);
        if (!mounted) return;
        final found = ref.read(lanSyncProvider).discovered;
        if (_addressCtrl.text.isEmpty && found.isNotEmpty) {
          _addressCtrl.text = found.first;
        }
        setState(() {});
      } else {
        // Known device saved: look for it and auto-sync if it is on this network.
        unawaited(notifier.discoverAndMaybeSync(language: context.locale.languageCode));
      }
      if (!mounted) return;
      notifier.startHosting(language: context.locale.languageCode);
    });
  }

  String _fmtTime(String iso) {
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return iso;
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(activeThemeProvider);
    final st = ref.watch(lanSyncProvider);
    final status = st.status;

    return Stack(
      children: [
        GestureDetector(
          onTap: widget.onClose,
          child: Container(color: theme.scrim),
        ),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                decoration: BoxDecoration(
                  color: theme.bg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: theme.line),
                ),
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'app.sync.title'.tr(),
                            style: AppTextStyles.mono(fontSize: 14, color: theme.fg, weight: FontWeight.bold),
                          ),
                        ),
                        _RoundBtn(theme: theme, onTap: widget.onClose),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'app.sync.subtitle'.tr(),
                      style: AppTextStyles.mono(fontSize: 11, color: theme.fgMuted),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'app.sync.thisDevice'.tr(),
                      style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted, letterSpacing: 1.5),
                    ),
                    const SizedBox(height: 8),
                    if (st.hosting) ...[
                      for (final addr in st.addresses)
                        SelectableText(
                          'http://$addr:${st.port}',
                          style: AppTextStyles.mono(fontSize: 12, color: theme.fg),
                        ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            'app.sync.codeLabel'.tr(),
                            style: AppTextStyles.mono(fontSize: 11, color: theme.fgMuted),
                          ),
                          const SizedBox(width: 10),
                          SelectableText(
                            st.code,
                            style: AppTextStyles.mono(fontSize: 20, color: theme.accent, weight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'app.sync.hostHint'.tr(),
                        style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted),
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: _FlatBtn(
                          theme: theme,
                          label: 'app.sync.stopSharing'.tr(),
                          onTap: () => ref.read(lanSyncProvider.notifier).stopHosting(),
                        ),
                      ),
                    ] else ...[
                      Text(
                        'app.sync.notSharing'.tr(),
                        style: AppTextStyles.mono(fontSize: 11, color: theme.fgMuted),
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: _FlatBtn(
                          theme: theme,
                          label: 'app.sync.startSharing'.tr(),
                          onTap: () => ref
                              .read(lanSyncProvider.notifier)
                              .startHosting(language: context.locale.languageCode),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Container(height: 1, color: theme.line),
                    const SizedBox(height: 18),
                    Text(
                      'app.sync.anotherDevice'.tr(),
                      style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted, letterSpacing: 1.5),
                    ),
                    const SizedBox(height: 10),
                    _Input(
                      theme: theme,
                      controller: _addressCtrl,
                      hint: 'app.sync.addressPlaceholder'.tr(),
                      label: 'app.sync.addressLabel'.tr(),
                    ),
                    const SizedBox(height: 12),
                    _Input(
                      theme: theme,
                      controller: _codeCtrl,
                      hint: 'app.sync.codePlaceholder'.tr(),
                      label: 'app.sync.codeLabel'.tr(),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () => ref.read(lanSyncProvider.notifier).setSmallPhotos(!st.smallPhotos),
                      child: Row(
                        children: [
                          Icon(
                            st.smallPhotos ? Icons.check_box : Icons.check_box_outline_blank,
                            size: 16,
                            color: st.smallPhotos ? theme.accent : theme.fgMuted,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'app.sync.smallPhotos'.tr(),
                              style: AppTextStyles.mono(fontSize: 11, color: theme.fgMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (st.history.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        'app.sync.lastSync'.tr(
                              namedArgs: {'time': _fmtTime('${st.history.first['lastSyncAt'] ?? ''}')},
                            ) +
                            (('${st.history.first['name'] ?? ''}').isNotEmpty
                                ? ' · ${st.history.first['name']}'
                                : ''),
                        style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted),
                      ),
                    ],
                    if (status != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        st.statusIsError
                            ? 'app.sync.failed'.tr(namedArgs: {'error': status})
                            : (status == 'uptodate'
                                ? 'app.sync.upToDate'.tr()
                                : (status.startsWith('done:')
                                    ? 'app.sync.done'.tr(namedArgs: {'count': status.substring(5)})
                                    : status)),
                        style: AppTextStyles.mono(
                          fontSize: 11,
                          color: st.statusIsError ? theme.danger : theme.accent,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        _FlatBtn(theme: theme, label: 'app.sync.close'.tr(), onTap: widget.onClose),
                        const SizedBox(width: 10),
                        _FlatBtn(
                          theme: theme,
                          label: st.busy ? 'app.sync.syncing'.tr() : 'app.sync.syncNow'.tr(),
                          highlight: true,
                          onTap: st.busy
                              ? null
                              : () {
                                  final addr = _addressCtrl.text.trim();
                                  final code = _codeCtrl.text.trim();
                                  if (addr.isEmpty || code.isEmpty) return;
                                  FocusScope.of(context).unfocus();
                                  ref.read(lanSyncProvider.notifier).syncWith(
                                        address: addr,
                                        code: code,
                                        language: context.locale.languageCode,
                                      );
                                },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RoundBtn extends StatelessWidget {
  final ArkETheme theme;
  final VoidCallback onTap;
  const _RoundBtn({required this.theme, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: theme.bg2,
      shape: CircleBorder(side: BorderSide(color: theme.line)),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 30,
          height: 30,
          child: Center(child: Text('✕', style: AppTextStyles.mono(fontSize: 12, color: theme.fgMuted))),
        ),
      ),
    );
  }
}

class _Input extends StatelessWidget {
  final ArkETheme theme;
  final TextEditingController controller;
  final String hint;
  final String label;
  const _Input({required this.theme, required this.controller, required this.hint, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted)),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          keyboardType: label == 'app.sync.codeLabel'.tr() ? TextInputType.number : TextInputType.url,
          autocorrect: false,
          enableSuggestions: false,
          style: AppTextStyles.mono(fontSize: 12, color: theme.fg),
          cursorColor: theme.accent,
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            hintStyle: AppTextStyles.mono(fontSize: 12, color: theme.fgMuted),
            filled: true,
            fillColor: theme.bg2,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: theme.line),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: theme.accent),
            ),
          ),
        ),
      ],
    );
  }
}

class _FlatBtn extends StatelessWidget {
  final ArkETheme theme;
  final String label;
  final VoidCallback? onTap;
  final bool highlight;
  const _FlatBtn({required this.theme, required this.label, required this.onTap, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = highlight ? theme.accent : theme.fgMuted;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: highlight ? theme.accent : theme.line),
          ),
          child: Text(
            label,
            style: AppTextStyles.mono(fontSize: 11, color: enabled ? color : theme.fgMuted.withOpacity(0.4)),
          ),
        ),
      ),
    );
  }
}

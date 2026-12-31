// lib/screens/theme_studio_modal.dart
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/arke_theme.dart';
import '../providers/theme_provider.dart';
import '../theme/app_text_styles.dart';
import '../widgets/toast.dart';

enum _Filter { all, dark, light, custom }

class ThemeStudioModal extends ConsumerStatefulWidget {
  final VoidCallback onClose;
  const ThemeStudioModal({super.key, required this.onClose});

  @override
  ConsumerState<ThemeStudioModal> createState() => _ThemeStudioModalState();
}

class _ThemeStudioModalState extends ConsumerState<ThemeStudioModal> {
  _Filter _filter = _Filter.all;
  String _search = '';
  bool _editMode = false;
  bool _isNewDraft = false;
  ArkETheme? _draft;

  void _startNew(ArkETheme active) {
    HapticFeedback.selectionClick();
    setState(() {
      _draft = active.copyWith(
        id: 'draft-${DateTime.now().millisecondsSinceEpoch}',
        name: '${active.family} Remix',
        family: 'Custom',
        isCustom: true,
        isEdited: false,
      );
      _isNewDraft = true;
      _editMode = true;
    });
  }

  void _startEdit(ArkETheme t) {
    HapticFeedback.selectionClick();
    setState(() {
      _draft = t;
      _isNewDraft = false;
      _editMode = true;
    });
  }

  Future<void> _pickHexColor(String label, String currentHex, ValueChanged<String> onChanged, ArkETheme uiTheme) async {
    final ctrl = TextEditingController(text: currentHex);
    var hsv = HSVColor.fromColor(ArkETheme.parseHexColor(currentHex, uiTheme.accent));

    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: uiTheme.bg,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: uiTheme.line),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModal) {
          final currentColor = hsv.toColor();
          final currentHexVal = ArkETheme.toHex(currentColor);
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 18, 20, MediaQuery.of(context).viewInsets.bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: currentColor,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: uiTheme.line),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(label, style: AppTextStyles.mono(fontSize: 13, color: uiTheme.fg, weight: FontWeight.bold)),
                    ),
                    Text(currentHexVal, style: AppTextStyles.mono(fontSize: 12, color: uiTheme.fgMuted)),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Hue', style: AppTextStyles.mono(fontSize: 10, color: uiTheme.fgMuted)),
                Slider(
                  value: hsv.hue,
                  min: 0,
                  max: 360,
                  activeColor: currentColor,
                  onChanged: (v) {
                    setModal(() {
                      hsv = hsv.withHue(v);
                      ctrl.text = ArkETheme.toHex(hsv.toColor());
                    });
                  },
                ),
                Text('Saturation', style: AppTextStyles.mono(fontSize: 10, color: uiTheme.fgMuted)),
                Slider(
                  value: hsv.saturation,
                  min: 0,
                  max: 1,
                  activeColor: currentColor,
                  onChanged: (v) {
                    setModal(() {
                      hsv = hsv.withSaturation(v);
                      ctrl.text = ArkETheme.toHex(hsv.toColor());
                    });
                  },
                ),
                Text('Brightness', style: AppTextStyles.mono(fontSize: 10, color: uiTheme.fgMuted)),
                Slider(
                  value: hsv.value,
                  min: 0,
                  max: 1,
                  activeColor: currentColor,
                  onChanged: (v) {
                    setModal(() {
                      hsv = hsv.withValue(v);
                      ctrl.text = ArkETheme.toHex(hsv.toColor());
                    });
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: ctrl,
                  onChanged: (val) {
                    final clean = val.trim();
                    if (RegExp(r'^#?[0-9a-fA-F]{6}$').hasMatch(clean)) {
                      final parsed = ArkETheme.parseHexColor(clean, currentColor);
                      setModal(() => hsv = HSVColor.fromColor(parsed));
                    }
                  },
                  style: AppTextStyles.mono(fontSize: 13, color: uiTheme.fg),
                  decoration: InputDecoration(
                    hintText: '#rrggbb',
                    hintStyle: AppTextStyles.mono(fontSize: 12, color: uiTheme.fgMuted),
                    filled: true,
                    fillColor: uiTheme.bg2,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: uiTheme.line)),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(side: BorderSide(color: uiTheme.line)),
                        child: Text('common.cancel'.tr(), style: AppTextStyles.mono(fontSize: 12, color: uiTheme.fgMuted)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context, ArkETheme.normalizeHex(ctrl.text, currentHexVal)),
                        style: ElevatedButton.styleFrom(backgroundColor: uiTheme.accent, foregroundColor: uiTheme.onAccent),
                        child: Text('common.save'.tr(), style: AppTextStyles.mono(fontSize: 12, color: uiTheme.onAccent, weight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    ctrl.dispose();
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final studio = ref.watch(themeProvider);
    final active = studio.activeTheme;
    final notifier = ref.read(themeProvider.notifier);

    final filtered = studio.allThemes.where((th) {
      if (_filter == _Filter.dark && !th.isDark) return false;
      if (_filter == _Filter.light && th.isDark) return false;
      if (_filter == _Filter.custom && !th.isCustom && !th.isEdited) return false;
      if (_search.trim().isNotEmpty) {
        final q = _search.trim().toLowerCase();
        if (!th.name.toLowerCase().includes(q) && !th.family.toLowerCase().includes(q)) return false;
      }
      return true;
    }).toList();

    return Stack(
      children: [
        GestureDetector(
          onTap: widget.onClose,
          child: Container(color: active.scrim),
        ),
        SafeArea(
          child: Center(
            child: Container(
              margin: const EdgeInsets.all(12),
              constraints: BoxConstraints(maxWidth: 620, maxHeight: MediaQuery.of(context).size.height * 0.9),
              decoration: BoxDecoration(
                color: active.bg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: active.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    decoration: BoxDecoration(
                      color: active.bg2,
                      border: Border(bottom: BorderSide(color: active.line)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'app.themeStudio.title'.tr(),
                                style: AppTextStyles.mono(fontSize: 13, color: active.fg, weight: FontWeight.bold, letterSpacing: 1.5),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'app.themeStudio.subtitle'.tr(namedArgs: {'count': '${studio.allThemes.length}'}),
                                style: AppTextStyles.mono(fontSize: 10, color: active.fgMuted),
                              ),
                            ],
                          ),
                        ),
                        if (!_editMode)
                          ElevatedButton(
                            onPressed: () => _startNew(active),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: active.accent,
                              foregroundColor: active.onAccent,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: Text('+ ${'app.themeStudio.newTheme'.tr()}', style: AppTextStyles.mono(fontSize: 11, color: active.onAccent, weight: FontWeight.bold)),
                          )
                        else
                          OutlinedButton(
                            onPressed: () => setState(() => _editMode = false),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: active.line),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: Text('common.back'.tr(), style: AppTextStyles.mono(fontSize: 11, color: active.fg)),
                          ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: widget.onClose,
                          icon: Icon(Icons.close, size: 18, color: active.fgMuted),
                        ),
                      ],
                    ),
                  ),

                  if (!_editMode) ...[
                    // Filter & Search
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: active.line))),
                      child: Column(
                        children: [
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final f in _Filter.values)
                                  Padding(
                                    padding: const EdgeInsetsDirectional.only(end: 6),
                                    child: GestureDetector(
                                      onTap: () => setState(() => _filter = f),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: _filter == f ? active.accent : active.bg2,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: _filter == f ? active.accent : active.line),
                                        ),
                                        child: Text(
                                          'app.themeStudio.filters.${f.name}'.tr(),
                                          style: AppTextStyles.mono(
                                            fontSize: 11,
                                            color: _filter == f ? active.onAccent : active.fgMuted,
                                            weight: _filter == f ? FontWeight.bold : FontWeight.normal,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            onChanged: (v) => setState(() => _search = v),
                            style: AppTextStyles.mono(fontSize: 12, color: active.fg),
                            decoration: InputDecoration(
                              isDense: true,
                              prefixIcon: Icon(Icons.search, size: 16, color: active.fgMuted),
                              hintText: 'app.themeStudio.searchPlaceholder'.tr(),
                              hintStyle: AppTextStyles.mono(fontSize: 12, color: active.fgMuted),
                              filled: true,
                              fillColor: active.bg2,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: active.line)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.all(14),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final th = filtered[idx];
                          final isSelected = th.id == active.id;
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: th.bg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: isSelected ? th.accent : th.line, width: isSelected ? 1.8 : 1),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(th.name, style: AppTextStyles.mono(fontSize: 13, color: th.fg, weight: FontWeight.bold)),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${th.family} · ${th.isDark ? 'Dark' : 'Light'}${th.isEdited ? ' · ${'app.themeStudio.edited'.tr()}' : ''}${th.isCustom ? ' · ${'app.themeStudio.custom'.tr()}' : ''}',
                                            style: AppTextStyles.mono(fontSize: 10, color: th.fgMuted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        for (final dotColor in [th.bg2, th.accent, th.fg, th.fgMuted])
                                          Container(
                                            width: 14,
                                            height: 14,
                                            margin: const EdgeInsetsDirectional.only(start: 4),
                                            decoration: BoxDecoration(
                                              color: dotColor,
                                              shape: BoxShape.circle,
                                              border: Border.all(color: th.line),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    _miniBtn(
                                      label: 'app.themeStudio.apply'.tr(),
                                      fg: th.fg,
                                      border: th.line,
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        notifier.applyPreview(th);
                                        ref.read(toastProvider.notifier).show('app.themeStudio.appliedPreviewToast'.tr(namedArgs: {'name': th.name}));
                                      },
                                    ),
                                    _miniBtn(
                                      label: isSelected ? '✓ ${'app.themeStudio.active'.tr()}' : 'app.themeStudio.applyAndSave'.tr(),
                                      bg: th.accent,
                                      fg: th.onAccent,
                                      bold: true,
                                      onTap: () async {
                                        HapticFeedback.lightImpact();
                                        await notifier.applyAndSave(th);
                                        ref.read(toastProvider.notifier).show('app.themeStudio.appliedAndSavedToast'.tr(namedArgs: {'name': th.name}));
                                      },
                                    ),
                                    _miniBtn(
                                      label: 'common.edit'.tr(),
                                      fg: th.fgMuted,
                                      border: th.line,
                                      onTap: () => _startEdit(th),
                                    ),
                                    _miniBtn(
                                      label: 'app.themeStudio.duplicate'.tr(),
                                      fg: th.fgMuted,
                                      border: th.line,
                                      onTap: () async {
                                        final dup = await notifier.duplicateTheme(th);
                                        ref.read(toastProvider.notifier).show('app.themeStudio.savedToast'.tr(namedArgs: {'name': dup.name}));
                                      },
                                    ),
                                    if (th.isCustom || th.isEdited)
                                      _miniBtn(
                                        label: th.isCustom ? 'common.delete'.tr() : 'app.themeStudio.resetDefault'.tr(),
                                        fg: th.danger,
                                        border: th.line,
                                        onTap: () async {
                                          await notifier.deleteOrReset(th.id);
                                          ref.read(toastProvider.notifier).show(
                                            th.isCustom
                                                ? 'app.themeStudio.deletedToast'.tr(namedArgs: {'name': th.name})
                                                : 'app.themeStudio.resetToast'.tr(namedArgs: {'name': th.name}),
                                          );
                                        },
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ] else if (_draft != null) ...[
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: _buildEditor(_draft!, active, notifier),
                      ),
                    ),
                  ],

                  // Footer
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    decoration: BoxDecoration(
                      color: active.bg2,
                      border: Border(top: BorderSide(color: active.line)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${'app.themeStudio.activeThemeLabel'.tr()}: ${active.name}',
                          style: AppTextStyles.mono(fontSize: 11, color: active.fgMuted),
                        ),
                        TextButton(
                          onPressed: widget.onClose,
                          child: Text('app.themeStudio.close'.tr(), style: AppTextStyles.mono(fontSize: 11, color: active.fg)),
                        ),
                      ],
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

  Widget _buildEditor(ArkETheme draft, ArkETheme uiTheme, ThemeNotifier notifier) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Live card preview
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: draft.bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: draft.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(draft.name, style: AppTextStyles.mono(fontSize: 12, color: draft.fg, weight: FontWeight.bold, letterSpacing: 1.2)),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: draft.bg2,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: draft.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('A quiet memory preserved forever offline.', style: AppTextStyles.mono(fontSize: 13, color: draft.fg)),
                    const SizedBox(height: 4),
                    Text('Surfaces, borders, and accents harmonize live.', style: AppTextStyles.mono(fontSize: 11, color: draft.fgMuted)),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: draft.accent, borderRadius: BorderRadius.circular(8)),
                      child: Text('Primary Action', style: AppTextStyles.mono(fontSize: 11, color: draft.onAccent, weight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        Text('app.themeStudio.themeName'.tr(), style: AppTextStyles.mono(fontSize: 11, color: uiTheme.fgMuted)),
        const SizedBox(height: 6),
        TextFormField(
          key: ValueKey('name-${draft.id}'),
          initialValue: draft.name,
          onChanged: (v) => _draft = draft.copyWith(name: v),
          style: AppTextStyles.mono(fontSize: 13, color: uiTheme.fg),
          decoration: InputDecoration(
            filled: true,
            fillColor: uiTheme.bg2,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: uiTheme.line)),
          ),
        ),
        const SizedBox(height: 12),

        Row(
          children: [
            Text('app.themeStudio.variant'.tr(), style: AppTextStyles.mono(fontSize: 11, color: uiTheme.fgMuted)),
            const Spacer(),
            ChoiceChip(
              label: Text('Dark', style: AppTextStyles.mono(fontSize: 11, color: draft.isDark ? uiTheme.onAccent : uiTheme.fgMuted)),
              selected: draft.isDark,
              selectedColor: uiTheme.accent,
              backgroundColor: uiTheme.bg2,
              onSelected: (_) => setState(() => _draft = draft.copyWith(isDark: true)),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text('Light', style: AppTextStyles.mono(fontSize: 11, color: !draft.isDark ? uiTheme.onAccent : uiTheme.fgMuted)),
              selected: !draft.isDark,
              selectedColor: uiTheme.accent,
              backgroundColor: uiTheme.bg2,
              onSelected: (_) => setState(() => _draft = draft.copyWith(isDark: false)),
            ),
          ],
        ),
        const SizedBox(height: 12),

        for (final token in [
          ('app.themeStudio.tokens.bg'.tr(), draft.bgHex, (String hex) => setState(() => _draft = draft.copyWith(bgHex: hex))),
          ('app.themeStudio.tokens.bg2'.tr(), draft.bg2Hex, (String hex) => setState(() => _draft = draft.copyWith(bg2Hex: hex))),
          ('app.themeStudio.tokens.fg'.tr(), draft.fgHex, (String hex) => setState(() => _draft = draft.copyWith(fgHex: hex))),
          ('app.themeStudio.tokens.fgMuted'.tr(), draft.fgMutedHex, (String hex) => setState(() => _draft = draft.copyWith(fgMutedHex: hex))),
          ('app.themeStudio.tokens.accent'.tr(), draft.accentHex, (String hex) => setState(() => _draft = draft.copyWith(accentHex: hex))),
          ('app.themeStudio.tokens.line'.tr(), draft.lineHex, (String hex) => setState(() => _draft = draft.copyWith(lineHex: hex))),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: () => _pickHexColor(token.$1, token.$2, token.$3, uiTheme),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: uiTheme.bg2,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: uiTheme.line),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: ArkETheme.parseHexColor(token.$2, uiTheme.accent),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: uiTheme.line),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(token.$1, style: AppTextStyles.mono(fontSize: 12, color: uiTheme.fg))),
                    Text(token.$2, style: AppTextStyles.mono(fontSize: 11, color: uiTheme.fgMuted)),
                  ],
                ),
              ),
            ),
          ),

        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(
              onPressed: () {
                notifier.applyPreview(draft);
                ref.read(toastProvider.notifier).show('app.themeStudio.appliedPreviewToast'.tr(namedArgs: {'name': draft.name}));
              },
              style: OutlinedButton.styleFrom(side: BorderSide(color: uiTheme.line)),
              child: Text('app.themeStudio.apply'.tr(), style: AppTextStyles.mono(fontSize: 12, color: uiTheme.fg)),
            ),
            OutlinedButton(
              onPressed: () async {
                final saved = await notifier.saveTheme(draft, isNew: _isNewDraft);
                setState(() {
                  _draft = saved;
                  _isNewDraft = false;
                });
                ref.read(toastProvider.notifier).show('app.themeStudio.savedToast'.tr(namedArgs: {'name': saved.name}));
              },
              style: OutlinedButton.styleFrom(side: BorderSide(color: uiTheme.line)),
              child: Text('common.save'.tr(), style: AppTextStyles.mono(fontSize: 12, color: uiTheme.fg)),
            ),
            ElevatedButton(
              onPressed: () async {
                final saved = await notifier.saveTheme(draft, isNew: _isNewDraft);
                await notifier.applyAndSave(saved);
                setState(() {
                  _draft = saved;
                  _isNewDraft = false;
                  _editMode = false;
                });
                ref.read(toastProvider.notifier).show('app.themeStudio.appliedAndSavedToast'.tr(namedArgs: {'name': saved.name}));
              },
              style: ElevatedButton.styleFrom(backgroundColor: uiTheme.accent, foregroundColor: uiTheme.onAccent),
              child: Text('app.themeStudio.applyAndSave'.tr(), style: AppTextStyles.mono(fontSize: 12, color: uiTheme.onAccent, weight: FontWeight.bold)),
            ),
            if (!_isNewDraft && (draft.isCustom || draft.isEdited))
              OutlinedButton(
                onPressed: () async {
                  await notifier.deleteOrReset(draft.id);
                  setState(() => _editMode = false);
                  ref.read(toastProvider.notifier).show(
                    draft.isCustom
                        ? 'app.themeStudio.deletedToast'.tr(namedArgs: {'name': draft.name})
                        : 'app.themeStudio.resetToast'.tr(namedArgs: {'name': draft.name}),
                  );
                },
                style: OutlinedButton.styleFrom(side: BorderSide(color: uiTheme.danger.withOpacity(0.5))),
                child: Text(
                  draft.isCustom ? 'common.delete'.tr() : 'app.themeStudio.resetDefault'.tr(),
                  style: AppTextStyles.mono(fontSize: 12, color: uiTheme.danger),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _miniBtn({required String label, Color? bg, required Color fg, Color? border, bool bold = false, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: bg ?? Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: border != null ? Border.all(color: border) : null,
        ),
        child: Text(label, style: AppTextStyles.mono(fontSize: 10, color: fg, weight: bold ? FontWeight.bold : FontWeight.normal)),
      ),
    );
  }
}

extension _StringIncludes on String {
  bool includes(String q) => contains(q);
}

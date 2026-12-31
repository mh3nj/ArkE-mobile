import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/arke_theme.dart';
import '../providers/theme_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class MoodFormData {
  final String label;
  final String emoji;
  final String color;
  const MoodFormData({required this.label, required this.emoji, required this.color});
}

class CreateMoodForm extends ConsumerStatefulWidget {
  final MoodFormData? initial;
  final void Function(MoodFormData) onSave;
  final VoidCallback onCancel;

  const CreateMoodForm({super.key, this.initial, required this.onSave, required this.onCancel});

  @override
  ConsumerState<CreateMoodForm> createState() => _CreateMoodFormState();
}

class _CreateMoodFormState extends ConsumerState<CreateMoodForm> {
  late final TextEditingController _labelController;
  late final TextEditingController _emojiController;
  late Color _color;

  @override
  void initState() {
    super.initState();
    _labelController = TextEditingController(text: widget.initial?.label ?? '');
    _emojiController = TextEditingController(text: widget.initial?.emoji ?? '😌');
    _color = AppColors.fromHex(widget.initial?.color ?? '#6bc577');
  }

  @override
  void dispose() {
    _labelController.dispose();
    _emojiController.dispose();
    super.dispose();
  }

  void _handleSave() {
    final label = _labelController.text.trim();
    if (label.isEmpty) return;
    final emoji = _emojiController.text.trim();
    final argbHex = _color.toARGB32().toRadixString(16).padLeft(8, '0');
    final colorHex = '#${argbHex.substring(2)}';
    widget.onSave(MoodFormData(label: label, emoji: emoji.isEmpty ? '😌' : emoji, color: colorHex));
  }

  Future<void> _pickColor(ArkETheme theme) async {
    const swatches = [
      '#4a6fa5', '#6bc577', '#d4a53c', '#9999bb', '#c57bb5',
      '#e05d5d', '#5dc9e0', '#e0a15d', '#8f5de0', '#5de0a1',
    ];
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: theme.surfaceColor,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20),
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final hex in swatches)
              GestureDetector(
                onTap: () => Navigator.pop(context, hex),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: AppColors.fromHex(hex), shape: BoxShape.circle),
                ),
              ),
          ],
        ),
      ),
    );
    if (picked != null) {
      setState(() => _color = AppColors.fromHex(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(activeThemeProvider);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 40,
                height: 40,
                child: TextField(
                  controller: _emojiController,
                  textAlign: TextAlign.center,
                  maxLength: 4,
                  decoration: InputDecoration(
                    counterText: '',
                    filled: true,
                    fillColor: theme.bgColor,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: theme.borderMedium)),
                  ),
                  style: const TextStyle(fontSize: 18),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _labelController,
                  autofocus: true,
                  decoration: InputDecoration(
                    hintText: 'memoryView.mood'.tr(),
                    hintStyle: AppTextStyles.mono(fontSize: 13, color: theme.fgSubtle),
                    filled: true,
                    fillColor: theme.bgColor,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: theme.borderMedium)),
                  ),
                  style: AppTextStyles.mono(fontSize: 13, color: theme.fgColor),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _pickColor(theme),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _color,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: theme.borderMedium),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: widget.onCancel,
                child: Text('memoryView.cancel'.tr(), style: AppTextStyles.mono(fontSize: 10, color: theme.fgMutedColor)),
              ),
              TextButton(
                onPressed: _handleSave,
                style: TextButton.styleFrom(backgroundColor: theme.accentColor, foregroundColor: theme.onAccent),
                child: Text('memoryView.save'.tr(), style: AppTextStyles.mono(fontSize: 10, color: theme.onAccent)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

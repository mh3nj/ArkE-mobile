// lib/screens/memory_view_screen.dart
//
// Ported from web/src/components/memory/MemoryView.tsx: full-screen photo
// with expand/collapse, story text, mood badge, location, threaded replies
// (up to 3 levels deep via ReplyCard), link previews, reply composer,
// edit/delete, gift trigger.
//
// Takes a memoryId rather than a Memory snapshot (a deliberate improvement
// over how AppShell would otherwise have to pass this down) so this screen
// always reads the live memory from memoriesProvider — same effect as
// App.tsx's dedicated "sync currentMemory when memories changes" useEffect,
// but without needing a parallel piece of state to keep in sync at all.

import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/link_preview.dart';
import '../models/memory.dart';
import '../models/reply.dart';
import '../providers/memories_provider.dart';
import '../providers/mood_provider.dart';
import '../providers/repository_providers.dart';
import '../providers/theme_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/reply_card.dart';
import '../widgets/reply_composer.dart';
import '../widgets/toast.dart';
import 'edit_memory_modal.dart';

class MemoryViewScreen extends ConsumerStatefulWidget {
  final String memoryId;
  final void Function(Memory memory) onOpenGift;
  final VoidCallback onDeleted;

  const MemoryViewScreen({super.key, required this.memoryId, required this.onOpenGift, required this.onDeleted});

  @override
  ConsumerState<MemoryViewScreen> createState() => _MemoryViewScreenState();
}

class _MemoryViewScreenState extends ConsumerState<MemoryViewScreen> {
  bool _showComposer = false;
  Reply? _editingReply;
  bool _showEditMemory = false;
  bool _imgExpanded = false;

  Memory? _findMemory(List<Memory> memories) {
    for (final m in memories) {
      if (m.id == widget.memoryId) return m;
    }
    return null;
  }

  void _handleAddReply(String content, List<String> imagePaths, List<LinkPreview> links, {String? parentReplyId}) {
    ref.read(memoriesProvider.notifier).addReply(
          widget.memoryId,
          content: content.replaceAll('\n', '<br/>'),
          imagePaths: imagePaths,
          links: links,
          parentReplyId: parentReplyId,
        );
    setState(() => _showComposer = false);
    ref.read(toastProvider.notifier).show('app.toasts.replyAdded'.tr());
  }

  void _handleEditReply(String content, List<String> imagePaths, List<LinkPreview> links) {
    final editing = _editingReply;
    if (editing == null) return;
    ref.read(memoriesProvider.notifier).editReply(
          widget.memoryId,
          editing.id,
          content: content.replaceAll('\n', '<br/>'),
          imagePaths: imagePaths,
          links: links,
        );
    setState(() => _editingReply = null);
    ref.read(toastProvider.notifier).show('app.toasts.replyUpdated'.tr());
  }

  Future<void> _handleDeleteReply(String replyId) async {
    final confirmed = await _confirm(
      title: 'memory.deleteConfirm'.tr(),
      body: null,
      confirmLabel: 'memoryView.delete'.tr(),
    );
    if (confirmed != true) return;
    await ref.read(memoriesProvider.notifier).deleteReply(widget.memoryId, replyId);
    ref.read(toastProvider.notifier).show('app.toasts.replyDeleted'.tr());
  }

  Future<bool?> _confirm({required String title, String? body, required String confirmLabel}) {
    final theme = ref.read(activeThemeProvider);
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: theme.bg2,
        title: Text(title, style: AppTextStyles.mono(fontSize: 14, color: theme.fg)),
        content: body != null ? Text(body, style: AppTextStyles.mono(fontSize: 12, color: theme.fgMuted)) : null,
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text('memory.deleteConfirmKeep'.tr(), style: AppTextStyles.mono(fontSize: 12, color: theme.fgMuted))),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(confirmLabel, style: AppTextStyles.mono(fontSize: 12, color: theme.danger))),
        ],
      ),
    );
  }

  Future<void> _handleDeleteMemory() async {
    final confirmed = await _confirm(
      title: '${'common.forget'.tr()}?',
      body: 'memory.deleteConfirmMessage'.tr(),
      confirmLabel: 'memory.deleteConfirmForget'.tr(),
    );
    if (confirmed != true) return;
    await ref.read(memoriesProvider.notifier).deleteMemory(widget.memoryId);
    ref.read(toastProvider.notifier).show('app.toasts.memoryForgotten'.tr());
    widget.onDeleted();
  }

  Future<void> _showActionsMenu() async {
    final theme = ref.read(activeThemeProvider);
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: theme.bg2,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.edit_outlined, size: 18, color: theme.fgMuted),
              title: Text('common.edit'.tr(), style: AppTextStyles.mono(fontSize: 13, color: theme.fg)),
              onTap: () => Navigator.pop(context, 'edit'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, size: 18, color: theme.danger),
              title: Text('common.forget'.tr(), style: AppTextStyles.mono(fontSize: 13, color: theme.danger)),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (action == 'edit') {
      setState(() => _showEditMemory = true);
    } else if (action == 'delete') {
      await _handleDeleteMemory();
    }
  }

  @override
  Widget build(BuildContext context) {
    final memories = ref.watch(memoriesProvider).memories;
    final memory = _findMemory(memories);
    final media = ref.read(mediaStoreProvider);
    final theme = ref.watch(activeThemeProvider);

    if (memory == null) {
      return ColoredBox(color: theme.bg);
    }

    final allMoods = ref.watch(moodsProvider);
    final moodInfo = allMoods.where((m) => m.value == memory.mood).firstOrNull;
    final moodColor = moodInfo != null ? AppColors.fromHex(moodInfo.color) : theme.accent;
    final topLevelReplies = memory.replies.where((r) => r.parentReplyId == null).toList();

    return Stack(
      children: [
        Container(
          color: theme.bg,
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 48), // clears the app shell's floating header
                  GestureDetector(
                    onTap: () => setState(() => _imgExpanded = !_imgExpanded),
                    child: Stack(
                      children: [
                        FutureBuilder<File>(
                          future: media.fileFor(memory.photoPath),
                          builder: (context, snapshot) {
                            final height = _imgExpanded ? MediaQuery.of(context).size.height * 0.85 : 260.0;
                            if (!snapshot.hasData) return Container(height: height, color: AppColors.white10);
                            return Image.file(snapshot.data!, width: double.infinity, height: height, fit: BoxFit.cover);
                          },
                        ),
                        Positioned(
                          bottom: 8,
                          right: 12,
                          child: Text(
                            _imgExpanded ? 'memory.imageCollapse'.tr() : 'memory.imageExpand'.tr(),
                            style: AppTextStyles.mono(fontSize: 10, color: AppColors.white20),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(width: 8, height: 8, decoration: BoxDecoration(color: moodColor, shape: BoxShape.circle)),
                                const SizedBox(width: 6),
                                Text(
                                  moodInfo != null && moodInfo.isCustom ? '${moodInfo.emoji} ${moodInfo.label}' : 'memory.mood.${memory.mood}'.tr(),
                                  style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted),
                                ),
                              ],
                            ),
                            Text('·', style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted)),
                            Text(_formatFullDate(memory.dateAdded), style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted)),
                            if (memory.location?.name != null) ...[
                              Text('·', style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted)),
                              Text('📍 ${memory.location!.name}', style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted)),
                            ],
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          memory.story.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n'),
                          style: AppTextStyles.mono(fontSize: 15, color: theme.fg, height: 1.65),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Text('👁 ${memory.timesViewed} ${'memory.views'.tr()}', style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted)),
                            const SizedBox(width: 16),
                            Text('💬 ${memory.replies.length} ${'memory.replyCount'.plural(memory.replies.length)}', style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(height: 1, color: theme.line),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => setState(() => _showComposer = !_showComposer),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: _showComposer ? theme.accent : theme.line),
                              backgroundColor: theme.bg2,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: Text('✦  ${'memory.replyToSelf'.tr()}', style: AppTextStyles.mono(fontSize: 12, color: theme.fg)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _RoundIconButton(icon: '🎁', bg: theme.bg2, border: theme.line, onTap: () => widget.onOpenGift(memory)),
                        const SizedBox(width: 8),
                        _RoundIconButton(icon: '⋯', bg: theme.bg2, border: theme.line, fg: theme.fg, onTap: _showActionsMenu),
                      ],
                    ),
                  ),
                  if (_showComposer && _editingReply == null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                      child: ReplyComposer(
                        label: 'memoryView.whatWouldYouTell'.tr(),
                        onSubmit: (content, imagePaths, links) => _handleAddReply(content, imagePaths, links),
                        onCancel: () => setState(() => _showComposer = false),
                      ),
                    ),
                  if (_editingReply != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                      child: ReplyComposer(
                        label: 'memoryView.editReply'.tr(),
                        initial: ReplyComposerInitial(
                          content: _editingReply!.content.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n'),
                          imagePaths: _editingReply!.imagePaths,
                          links: _editingReply!.links,
                        ),
                        onSubmit: (content, imagePaths, links) => _handleEditReply(content, imagePaths, links),
                        onCancel: () => setState(() => _editingReply = null),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
                    child: topLevelReplies.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 32),
                            child: Center(
                              child: Column(
                                children: [
                                  Text('${'memory.noReplies'.tr()}.', style: AppTextStyles.mono(fontSize: 12, color: theme.fgMuted)),
                                  const SizedBox(height: 4),
                                  Text('memoryView.whatWouldYouTell'.tr(), style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted.withOpacity(0.7))),
                                ],
                              ),
                            ),
                          )
                        : Column(
                            children: [
                              for (final reply in topLevelReplies)
                                ReplyCard(
                                  reply: reply,
                                  allReplies: memory.replies,
                                  onReply: (parentId, content, imagePaths, links) =>
                                      _handleAddReply(content, imagePaths, links, parentReplyId: parentId),
                                  onEdit: (r) => setState(() {
                                    _editingReply = r;
                                    _showComposer = false;
                                  }),
                                  onDelete: _handleDeleteReply,
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_showEditMemory)
          EditMemoryModal(
            memory: memory,
            onClose: () => setState(() => _showEditMemory = false),
            onSave: (result) {
              ref.read(memoriesProvider.notifier).updateMemory(
                    memory.id,
                    story: result.story,
                    mood: result.mood,
                    location: result.location,
                    clearLocation: result.clearLocation,
                    photoPath: result.photoPath,
                    thumbnailPath: result.thumbnailPath,
                  );
              ref.read(toastProvider.notifier).show('app.toasts.memoryUpdated'.tr());
            },
          ),
      ],
    );
  }

  String _formatFullDate(DateTime d) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }
}

class _RoundIconButton extends StatelessWidget {
  final String icon;
  final VoidCallback onTap;
  final Color bg;
  final Color border;
  final Color? fg;
  const _RoundIconButton({required this.icon, required this.onTap, required this.bg, required this.border, this.fg});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: border)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(width: 44, height: 44, child: Center(child: Text(icon, style: TextStyle(fontSize: 15, color: fg)))),
      ),
    );
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

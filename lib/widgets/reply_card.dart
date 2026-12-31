import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/arke_theme.dart';
import '../models/link_preview.dart';
import '../models/reply.dart';
import '../providers/repository_providers.dart';
import '../providers/theme_provider.dart';
import '../theme/app_text_styles.dart';
import 'reply_composer.dart';
import 'rich_link_card.dart';

class ReplyCard extends ConsumerStatefulWidget {
  final Reply reply;
  final List<Reply> allReplies;
  final void Function(String parentId, String content, List<String> imagePaths, List<LinkPreview> links) onReply;
  final void Function(Reply reply) onEdit;
  final void Function(String replyId) onDelete;
  final int depth;
  final int maxDepth;

  const ReplyCard({
    super.key,
    required this.reply,
    required this.allReplies,
    required this.onReply,
    required this.onEdit,
    required this.onDelete,
    this.depth = 0,
    this.maxDepth = 3,
  });

  @override
  ConsumerState<ReplyCard> createState() => _ReplyCardState();
}

class _ReplyCardState extends ConsumerState<ReplyCard> {
  bool _expanded = false;
  bool _showReplyInput = false;

  String get _plainContent => widget.reply.content.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');

  @override
  Widget build(BuildContext context) {
    final reply = widget.reply;
    final theme = ref.watch(activeThemeProvider);
    final isLong = _plainContent.length > 300;
    final displayContent = isLong && !_expanded ? '${_plainContent.substring(0, 280)}...' : _plainContent;
    final children = widget.allReplies.where((r) => r.parentReplyId == reply.id).toList();
    final canReply = widget.depth < widget.maxDepth;

    return Padding(
      padding: EdgeInsetsDirectional.only(start: widget.depth * 20.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 1,
            margin: const EdgeInsetsDirectional.only(top: 4, end: 12),
            color: theme.borderMedium,
            constraints: const BoxConstraints(minHeight: 20),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_formatDate(reply.timestamp), style: AppTextStyles.mono(fontSize: 10, color: theme.fgSubtle)),
                      GestureDetector(
                        onTap: () => _showActions(context, canReply, theme),
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: Center(child: Text('⋯', style: AppTextStyles.mono(fontSize: 14, color: theme.fgMutedColor))),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(displayContent, style: AppTextStyles.mono(fontSize: 13, color: theme.fgSecondary, height: 1.5)),
                  if (isLong)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: GestureDetector(
                        onTap: () => setState(() => _expanded = !_expanded),
                        child: Text(
                          _expanded ? 'memoryView.collapse'.tr() : 'memoryView.readMore'.tr(),
                          style: AppTextStyles.mono(fontSize: 10, color: theme.accentColor),
                        ),
                      ),
                    ),
                  if (reply.imagePaths.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [for (final path in reply.imagePaths) _ReplyImage(relativePath: path, theme: theme)],
                    ),
                  ],
                  if (reply.links.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Column(
                      children: [
                        for (final link in reply.links)
                          Padding(padding: const EdgeInsets.only(bottom: 8), child: RichLinkCard(link: link)),
                      ],
                    ),
                  ],
                  if (_showReplyInput && canReply)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: ReplyComposer(
                        label: 'memoryView.replyToThisReply'.tr(),
                        onSubmit: (content, imagePaths, links) {
                          widget.onReply(reply.id, content, imagePaths, links);
                          setState(() => _showReplyInput = false);
                        },
                        onCancel: () => setState(() => _showReplyInput = false),
                      ),
                    ),
                  for (final child in children)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: ReplyCard(
                        reply: child,
                        allReplies: widget.allReplies,
                        onReply: widget.onReply,
                        onEdit: widget.onEdit,
                        onDelete: widget.onDelete,
                        depth: widget.depth + 1,
                        maxDepth: widget.maxDepth,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showActions(BuildContext context, bool canReply, ArkETheme theme) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: theme.surfaceColor,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.edit_outlined, size: 18, color: theme.fgSecondary),
              title: Text('memoryView.edit'.tr(), style: AppTextStyles.mono(fontSize: 13, color: theme.fgColor)),
              onTap: () => Navigator.pop(context, 'edit'),
            ),
            if (canReply)
              ListTile(
                leading: Icon(Icons.reply_outlined, size: 18, color: theme.fgSecondary),
                title: Text('memoryView.reply'.tr(), style: AppTextStyles.mono(fontSize: 13, color: theme.fgColor)),
                onTap: () => Navigator.pop(context, 'reply'),
              ),
            ListTile(
              leading: Icon(Icons.delete_outline, size: 18, color: theme.dangerColor),
              title: Text('memoryView.delete'.tr(), style: AppTextStyles.mono(fontSize: 13, color: theme.dangerColor)),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'edit') {
      widget.onEdit(widget.reply);
    } else if (action == 'reply') {
      setState(() => _showReplyInput = true);
    } else if (action == 'delete') {
      widget.onDelete(widget.reply.id);
    }
  }

  String _formatDate(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }
}

class _ReplyImage extends ConsumerWidget {
  final String relativePath;
  final ArkETheme theme;
  const _ReplyImage({required this.relativePath, required this.theme});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () => _openFullscreen(context, ref),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: FutureBuilder<File>(
          future: ref.read(mediaStoreProvider).fileFor(relativePath),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return Container(width: 80, height: 80, color: theme.surfaceElevated);
            return Image.file(snapshot.data!, width: 80, height: 80, fit: BoxFit.cover);
          },
        ),
      ),
    );
  }

  Future<void> _openFullscreen(BuildContext context, WidgetRef ref) async {
    final file = await ref.read(mediaStoreProvider).fileFor(relativePath);
    if (!context.mounted) return;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          child: Image.file(file, fit: BoxFit.contain),
        ),
      ),
    );
  }
}

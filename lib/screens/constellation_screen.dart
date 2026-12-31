// lib/screens/constellation_screen.dart
//
// Mobile-first Constellation & Journal Vault:
// 1. Journal View: clean tactile memory cards with mood glow dots, photo
//    thumbnails, replies badge, and location.
// 2. Constellation Sky View: ultra-lightweight 2D CustomPaint starfield
//    connecting same-mood memories with delicate curved filaments — interactive
//    tap-to-preview without battery-draining 3D WebGL.
// 3. Strictly offline-first: zero backup nagging; your archive stays permanently
//    on your device.

import 'dart:io';
import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/arke_theme.dart';
import '../models/memory.dart';
import '../models/mood.dart';
import '../providers/memories_provider.dart';
import '../providers/mood_provider.dart';
import '../providers/repository_providers.dart';
import '../providers/theme_provider.dart';
import '../theme/app_text_styles.dart';

enum _ConstellationMode { cards, sky }

class ConstellationScreen extends ConsumerStatefulWidget {
  final void Function(Memory) onMemorySelect;
  final VoidCallback onAddMemory;

  const ConstellationScreen({super.key, required this.onMemorySelect, required this.onAddMemory});

  @override
  ConsumerState<ConstellationScreen> createState() => _ConstellationScreenState();
}

class _ConstellationScreenState extends ConsumerState<ConstellationScreen> {
  final _searchController = TextEditingController();
  String? _filterMood;
  bool _showFilters = false;
  _ConstellationMode _mode = _ConstellationMode.cards;
  String? _selectedStarId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Memory> _filtered(List<Memory> memories) {
    final query = _searchController.text.trim().toLowerCase();
    return memories.where((m) {
      if (_filterMood != null && m.mood != _filterMood) return false;
      if (query.isNotEmpty) {
        final text = m.story.replaceAll(RegExp(r'<[^>]*>'), '').toLowerCase();
        final locationName = m.location?.name.toLowerCase() ?? '';
        if (!text.contains(query) && !locationName.contains(query)) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final memories = ref.watch(memoriesProvider).memories;
    final allMoods = ref.watch(moodsProvider);
    final theme = ref.watch(activeThemeProvider);
    final filtered = _filtered(memories);
    final hasFilter = _searchController.text.trim().isNotEmpty || _filterMood != null;

    return Container(
      color: theme.bg,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SizedBox(height: 52), // clears floating shell controls cleanly
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Column(
                children: [
                  // Top vault summary strip + View Mode Switcher (Cards / Sky)
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: theme.bg2,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: theme.line),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(color: theme.accent, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${memories.length} ${'common.memory'.plural(memories.length)} · offline',
                              style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: theme.bg2,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: theme.line),
                        ),
                        child: Row(
                          children: [
                            _modeTab(Icons.view_agenda_outlined, _mode == _ConstellationMode.cards, theme, () {
                              HapticFeedback.selectionClick();
                              setState(() => _mode = _ConstellationMode.cards);
                            }),
                            _modeTab(Icons.auto_awesome_outlined, _mode == _ConstellationMode.sky, theme, () {
                              HapticFeedback.selectionClick();
                              setState(() => _mode = _ConstellationMode.sky);
                            }),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Search + Filter + Add row
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            prefixIcon: Icon(Icons.search, size: 18, color: theme.fgMuted),
                            hintText: 'common.search'.tr(),
                            hintStyle: AppTextStyles.mono(fontSize: 13, color: theme.fgMuted.withOpacity(0.65)),
                            filled: true,
                            fillColor: theme.bg2,
                            contentPadding: const EdgeInsets.symmetric(vertical: 12),
                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: theme.line)),
                            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: theme.accent)),
                          ),
                          style: AppTextStyles.mono(fontSize: 13, color: theme.fg),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _showFilters = !_showFilters);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: (_showFilters || _filterMood != null) ? theme.accent.withOpacity(0.18) : theme.bg2,
                            border: Border.all(color: (_showFilters || _filterMood != null) ? theme.accent : theme.line),
                          ),
                          child: Text(
                            'constellation.filter'.tr() + (_filterMood != null ? ' ${'constellation.filterActive'.tr()}' : ''),
                            style: AppTextStyles.mono(fontSize: 11, color: (_showFilters || _filterMood != null) ? theme.accent : theme.fgMuted),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          widget.onAddMemory();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: theme.accent,
                          ),
                          child: Text('+', style: AppTextStyles.mono(fontSize: 14, color: theme.onAccent, weight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                  if (_showFilters)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _moodChip(
                              label: 'constellation.all'.tr(),
                              selected: _filterMood == null,
                              color: null,
                              theme: theme,
                              onTap: () => setState(() => _filterMood = null),
                            ),
                            for (final m in allMoods)
                              _moodChip(
                                label: m.isCustom ? '${m.emoji} ${m.label}' : 'memory.mood.${m.value}'.tr(),
                                selected: _filterMood == m.value,
                                color: ArkETheme.parseHexColor(m.color, theme.accent),
                                theme: theme,
                                onTap: () => setState(() => _filterMood = _filterMood == m.value ? null : m.value),
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (hasFilter)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${filtered.length} ${'common.memory'.plural(filtered.length)}',
                            style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted),
                          ),
                          GestureDetector(
                            onTap: () => setState(() {
                              _searchController.clear();
                              _filterMood = null;
                            }),
                            child: Text('${'common.clear'.tr()} ✕', style: AppTextStyles.mono(fontSize: 10, color: theme.accent)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? _buildEmptyState(memories.isEmpty, theme)
                  : _mode == _ConstellationMode.cards
                      ? ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, index) => _MemoryCard(
                            memory: filtered[index],
                            theme: theme,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              widget.onMemorySelect(filtered[index]);
                            },
                          ),
                        )
                      : _LightweightSkyMap(
                          memories: filtered,
                          moods: allMoods,
                          theme: theme,
                          selectedId: _selectedStarId,
                          onSelectStar: (id) {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedStarId = id);
                          },
                          onOpenMemory: (m) {
                            HapticFeedback.lightImpact();
                            widget.onMemorySelect(m);
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modeTab(IconData icon, bool active, ArkETheme theme, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? theme.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 15, color: active ? theme.onAccent : theme.fgMuted),
      ),
    );
  }

  Widget _buildEmptyState(bool noMemoriesAtAll, ArkETheme theme) {
    return Center(
      child: noMemoriesAtAll
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('timeline.noMemories'.tr(), style: AppTextStyles.mono(fontSize: 13, color: theme.fgMuted)),
                const SizedBox(height: 6),
                Text('common.tapToAddFirst'.tr(), style: AppTextStyles.mono(fontSize: 11, color: theme.fgMuted.withOpacity(0.7))),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: widget.onAddMemory,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: theme.accent,
                    ),
                    child: Text('+ ${'common.addMemory'.tr()}', style: AppTextStyles.mono(fontSize: 12, color: theme.onAccent, weight: FontWeight.bold)),
                  ),
                ),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('common.noMatches'.tr(), style: AppTextStyles.mono(fontSize: 13, color: theme.fgMuted)),
                const SizedBox(height: 6),
                Text('constellation.tryDifferentWords'.tr(), style: AppTextStyles.mono(fontSize: 11, color: theme.fgMuted.withOpacity(0.7))),
              ],
            ),
    );
  }

  Widget _moodChip({required String label, required bool selected, required Color? color, required ArkETheme theme, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: selected ? theme.accent.withOpacity(0.22) : theme.bg2,
          border: Border.all(color: selected ? (color ?? theme.accent) : theme.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (color != null) ...[
              Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 5),
            ],
            Text(label, style: AppTextStyles.mono(fontSize: 10, color: selected ? theme.fg : theme.fgMuted)),
          ],
        ),
      ),
    );
  }
}

class _MemoryCard extends ConsumerWidget {
  final Memory memory;
  final ArkETheme theme;
  final VoidCallback onTap;

  const _MemoryCard({required this.memory, required this.theme, required this.onTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allMoods = ref.watch(moodsProvider);
    MoodDefinition? mood;
    for (final m in allMoods) {
      if (m.value == memory.mood) {
        mood = m;
        break;
      }
    }
    final moodColor = mood != null ? ArkETheme.parseHexColor(mood.color, theme.accent) : theme.accent;
    final media = ref.read(mediaStoreProvider);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.bg2,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: FutureBuilder<File>(
                future: media.fileFor(memory.thumbnailPath),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return Container(width: 72, height: 72, color: theme.bg);
                  return Image.file(
                    snapshot.data!,
                    width: 72,
                    height: 72,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(width: 72, height: 72, color: theme.bg),
                  );
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _plainTextStory(memory.story),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.mono(fontSize: 13, color: theme.fg, height: 1.35),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      if (mood != null) ...[
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(width: 6, height: 6, decoration: BoxDecoration(color: moodColor, shape: BoxShape.circle)),
                          const SizedBox(width: 4),
                          Text(
                            mood.isCustom ? '${mood.emoji} ${mood.label}' : 'memory.mood.${mood.value}'.tr(),
                            style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted),
                          ),
                        ]),
                        Text('·', style: AppTextStyles.mono(fontSize: 9, color: theme.fgMuted)),
                      ],
                      Text(_formatDate(memory.dateAdded), style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted)),
                      if (memory.replies.isNotEmpty) ...[
                        Text('·', style: AppTextStyles.mono(fontSize: 9, color: theme.fgMuted)),
                        Text('💬 ${memory.replies.length}', style: AppTextStyles.mono(fontSize: 10, color: theme.accent)),
                      ],
                      if (memory.location?.name != null)
                        Text('📍 ${memory.location!.name}', style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _plainTextStory(String story) => story.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' ');

  String _formatDate(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[d.month - 1]} ${d.year}';
  }
}

class _LightweightSkyMap extends StatelessWidget {
  final List<Memory> memories;
  final List<MoodDefinition> moods;
  final ArkETheme theme;
  final String? selectedId;
  final ValueChanged<String> onSelectStar;
  final ValueChanged<Memory> onOpenMemory;

  const _LightweightSkyMap({
    required this.memories,
    required this.moods,
    required this.theme,
    required this.selectedId,
    required this.onSelectStar,
    required this.onOpenMemory,
  });

  List<Offset> _computePositions(Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final maxR = min(size.width, size.height) * 0.38;
    return List.generate(memories.length, (i) {
      final angle = i * 2.39996; // golden angle spiral
      final r = maxR * (0.2 + 0.8 * sqrt((i + 1) / max(1, memories.length)));
      return Offset(cx + cos(angle) * r, cy + sin(angle) * r * 0.88);
    });
  }

  @override
  Widget build(BuildContext context) {
    Memory? selectedMemory;
    for (final m in memories) {
      if (m.id == selectedId) {
        selectedMemory = m;
        break;
      }
    }
    selectedMemory ??= memories.isNotEmpty ? memories.first : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final positions = _computePositions(size);

        return Stack(
          children: [
            GestureDetector(
              onTapDown: (details) {
                final tap = details.localPosition;
                var bestIdx = -1;
                var bestDist = 44.0;
                for (var i = 0; i < positions.length; i++) {
                  final d = (positions[i] - tap).distance;
                  if (d < bestDist) {
                    bestDist = d;
                    bestIdx = i;
                  }
                }
                if (bestIdx != -1) {
                  onSelectStar(memories[bestIdx].id);
                }
              },
              child: CustomPaint(
                size: size,
                painter: _SkyPainter(
                  memories: memories,
                  moods: moods,
                  positions: positions,
                  selectedId: selectedMemory?.id,
                  theme: theme,
                ),
              ),
            ),
            if (selectedMemory != null)
              Positioned(
                left: 16,
                right: 16,
                bottom: 18,
                child: GestureDetector(
                  onTap: () => onOpenMemory(selectedMemory!),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: theme.bg2.withOpacity(0.94),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: theme.accent.withOpacity(0.6)),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 16)],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selectedMemory.story.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.mono(fontSize: 12, color: theme.fg),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'atlas.viewMemory'.tr(),
                                style: AppTextStyles.mono(fontSize: 10, color: theme.accent, weight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(Icons.arrow_forward_ios, size: 14, color: theme.accent),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SkyPainter extends CustomPainter {
  final List<Memory> memories;
  final List<MoodDefinition> moods;
  final List<Offset> positions;
  final String? selectedId;
  final ArkETheme theme;

  _SkyPainter({
    required this.memories,
    required this.moods,
    required this.positions,
    required this.selectedId,
    required this.theme,
  });

  Color _colorForMood(String value) {
    for (final m in moods) {
      if (m.value == value) return ArkETheme.parseHexColor(m.color, theme.accent);
    }
    return theme.accent;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Base hairline sequential constellation threads
    final basePaint = Paint()
      ..color = theme.fg.withOpacity(0.12)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < positions.length - 1; i++) {
      canvas.drawLine(positions[i], positions[i + 1], basePaint);
    }

    // Same-mood curved filaments
    final byMood = <String, List<int>>{};
    for (var i = 0; i < memories.length; i++) {
      byMood.putIfAbsent(memories[i].mood, () => []).add(i);
    }
    for (final entry in byMood.entries) {
      final list = entry.value;
      if (list.length < 2) continue;
      final moodPaint = Paint()
        ..color = _colorForMood(entry.key).withOpacity(0.35)
        ..strokeWidth = 1.25
        ..style = PaintingStyle.stroke;
      for (var i = 0; i < list.length - 1; i++) {
        final a = positions[list[i]];
        final b = positions[list[i + 1]];
        final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2 - 22);
        final path = Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy);
        canvas.drawPath(path, moodPaint);
      }
    }

    // Star orbs
    for (var i = 0; i < memories.length; i++) {
      final pos = positions[i];
      final color = _colorForMood(memories[i].mood);
      final isSelected = memories[i].id == selectedId;
      final r = isSelected ? 10.0 : 6.5;

      canvas.drawCircle(pos, r * 2.1, Paint()..color = color.withOpacity(isSelected ? 0.35 : 0.16));
      canvas.drawCircle(pos, r, Paint()..color = color);
      if (isSelected) {
        canvas.drawCircle(
          pos,
          r + 4,
          Paint()
            ..color = theme.fg
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SkyPainter oldDelegate) => true;
}

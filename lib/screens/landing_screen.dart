// lib/screens/landing_screen.dart
//
// "Memory waves" landing scene.
//
// Several organized curved rails of memory photos drift slowly across the
// window, each rail in its own direction. Every photo keeps its own aspect
// ratio and its own rectangular border. The border is feathered to fully
// transparent with a thin soft edge (haze), and the tone is neutral. Rails
// are spaced so photos never overlap.
//
// Photos sit still on their rail. Every so often one random slot fades from
// its old photo to a new random memory (the new one fades in on top of the
// old one, which stays until the fade ends).
//
// Light by design: each photo is baked once into a small neutral sprite
// (thin edge mask, faint horizontal haze). The painter only draws those
// small sprites with simple offsets, at ~30 fps.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/media_store.dart';
import '../models/arke_theme.dart';
import '../models/memory.dart';
import '../providers/memories_provider.dart';
import '../providers/repository_providers.dart';
import '../providers/theme_provider.dart';
import '../theme/app_text_styles.dart';

const int _kSpriteH = 220;
const int _kSpriteMaxW = 360;
const double _kMaxDisplayAspect = 2.2;
// One baked sprite per memory. The only cap is the sprite size above, so a
// long archive still needs no duplicate copy per slot.
const double _kFadeSeconds = 1.4;

// Neutral tone: 10% of the photo's own color, 90% luminance, dimmed a bit.
const List<double> _kNeutralMatrix = <double>[
  0.25055, 0.55356, 0.05588, 0, 0,
  0.16455, 0.63956, 0.05588, 0, 0,
  0.16455, 0.55356, 0.14188, 0, 0,
  0, 0, 0, 1, 0,
];

/// Slot state for the rails, kept in the state so it survives repaints.
class _WaveState {
  int lanes = 0;
  int count = 0;
  List<int> sprite = <int>[];
  List<int> prev = <int>[];
  List<double> fadeStart = <double>[];
  double nextSwap = 0;
}

class LandingScreen extends ConsumerStatefulWidget {
  final bool hasMemories;
  final VoidCallback onEnter;
  final bool active;

  const LandingScreen({super.key, required this.hasMemories, required this.onEnter, this.active = true});

  @override
  ConsumerState<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends ConsumerState<LandingScreen> with TickerProviderStateMixin {
  late final AnimationController _ui = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  late final Ticker _ticker;
  final ValueNotifier<double> _time = ValueNotifier<double>(0);
  final _WaveState _wave = _WaveState();

  List<ui.Image> _sprites = const [];
  bool _entering = false;
  double _lastTick = -1;
  int _gen = 0;
  String _sig = '__init__';

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      final s = elapsed.inMicroseconds / 1000000.0;
      if (s - _lastTick < 1.0 / 30.0) return; // ~30 fps is plenty for this slow drift
      _lastTick = s;
      _time.value = s;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void didUpdateWidget(covariant LandingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) {
      if (widget.active && !_entering) {
        _startTicker();
      } else {
        _ticker.stop();
      }
    }
  }

  void _startTicker() {
    if (!widget.active || _sprites.isEmpty) return;
    if (!_ticker.isActive) {
      _lastTick = -1;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _ui.dispose();
    _time.dispose();
    for (final s in _sprites) {
      s.dispose();
    }
    super.dispose();
  }

  Animation<double> _fade(double startFraction) =>
      CurvedAnimation(parent: _ui, curve: Interval(startFraction, 1.0, curve: Curves.easeOut));

  Future<void> _handleEnter() async {
    if (_entering) return;
    HapticFeedback.lightImpact();
    setState(() => _entering = true);
    _ticker.stop();
    await Future<void>.delayed(const Duration(milliseconds: 240));
    if (mounted) widget.onEnter();
    if (mounted) {
      setState(() => _entering = false);
      if (widget.active) _startTicker();
    }
  }

  // Rebuild the sprite set when the archive changes.
  Future<void> _sync() async {
    if (!mounted) return;
    final memories = ref.read(memoriesProvider).memories;
    final sig = memories.map((m) => '${m.id}:${m.photoPath}:${m.thumbnailPath}').join('|');
    if (sig == _sig) return;
    _sig = sig;
    final gen = ++_gen;
    _ticker.stop();
    final old = _sprites;
    setState(() => _sprites = const []);
    for (final s in old) {
      s.dispose();
    }
    if (memories.isEmpty) return;

    // Every memory gets its own sprite, in random order. No cap: the list
    // holds all of them and each slot points at one of them.
    final order = List<int>.generate(memories.length, (i) => i)..shuffle(math.Random());
    final result = <ui.Image>[];
    for (final i in order) {
      if (!mounted || gen != _gen) break;
      final sprite = await _buildSpriteFor(memories[i]);
      if (sprite != null) result.add(sprite);
      // The photo bytes stay inside _buildSpriteFor, so this loop keeps no
      // extra copy of the archive.
    }
    if (!mounted || gen != _gen) {
      for (final s in result) {
        s.dispose();
      }
      return;
    }
    setState(() => _sprites = result);
    _startTicker();
  }

  Future<ui.Image?> _buildSpriteFor(Memory m) async {
    final MediaStore store = ref.read(mediaStoreProvider);
    final path = m.photoPath.isNotEmpty ? m.photoPath : m.thumbnailPath;
    if (path.isEmpty) return null;
    ui.Image? decoded;
    try {
      final file = await store.fileFor(path);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      // Big photos are re-encoded at a small size before baking, so the
      // decode buffer stays small while every memory still gets a sprite.
      final small = await _smallBytes(bytes);
      final codec = await ui.instantiateImageCodec(small, targetHeight: 440);
      final frame = await codec.getNextFrame();
      codec.dispose();
      decoded = frame.image;
      return await _bakeSprite(decoded);
    } catch (_) {
      return null;
    } finally {
      decoded?.dispose();
    }
  }

  // Re-encode a big photo at a modest size so its bytes stay small in memory.
  Future<Uint8List> _smallBytes(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 1400);
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (frame.image.width <= 1400 && frame.image.height <= 1400) {
        frame.image.dispose();
        return bytes;
      }
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      frame.image.dispose();
      if (data == null) return bytes;
      final png = data.buffer.asUint8List();
      final small = await _encodePng(png, 900);
      return small ?? png;
    } catch (_) {
      return bytes;
    }
  }

  Future<Uint8List?> _encodePng(Uint8List src, int maxEdge) async {
    try {
      final codec = await ui.instantiateImageCodec(src, targetWidth: maxEdge);
      final frame = await codec.getNextFrame();
      codec.dispose();
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      frame.image.dispose();
      return data?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  // Bake one photo: own ratio, neutral tone, faint horizontal haze, and a
  // thin soft transparent border on all four sides.
  Future<ui.Image> _bakeSprite(ui.Image src) async {
    final iw = src.width.toDouble();
    final ih = src.height.toDouble();
    // Keep the photo's own ratio exactly. No crop, no forced shape.
    // Only very wide photos are baked smaller (same ratio) to save memory.
    final aspect = iw / ih;
    var sw = math.max(1, (_kSpriteH * aspect).round());
    var sh = _kSpriteH;
    if (sw > _kSpriteMaxW) {
      sw = _kSpriteMaxW;
      sh = math.max(1, (sw / aspect).round());
    }
    final wD = sw.toDouble();
    final hD = sh.toDouble();
    final rect = Rect.fromLTWH(0, 0, wD, hD);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, rect);
    canvas.saveLayer(rect, Paint());

    final full = Rect.fromLTWH(0, 0, iw, ih);

    final smear = Paint()
      ..color = const Color.fromRGBO(255, 255, 255, 0.28)
      ..colorFilter = const ColorFilter.matrix(_kNeutralMatrix)
      ..filterQuality = FilterQuality.medium;
    for (final o in const [-5.0, -2.5, 0.0, 2.5, 5.0]) {
      canvas.drawImageRect(src, full, Rect.fromLTWH(o, 0, wD, hD), smear);
    }
    canvas.drawImageRect(
      src,
      full,
      Rect.fromLTWH(0, 0, wD, hD),
      Paint()
        ..color = const Color.fromRGBO(255, 255, 255, 0.50)
        ..colorFilter = const ColorFilter.matrix(_kNeutralMatrix)
        ..filterQuality = FilterQuality.medium,
    );

    // Thin transparent border: four edge ramps, multiplied in.
    final fe = math.max(3.0, hD * 0.14);
    const clear = Color.fromRGBO(255, 255, 255, 0.0);
    const solid = Color.fromRGBO(255, 255, 255, 1.0);
    void ramp(Offset a, Offset b, Color c0, Color c1) {
      canvas.drawRect(
        rect,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = ui.Gradient.linear(a, b, [c0, c1]),
      );
    }

    ramp(const Offset(0, 0), Offset(fe, 0), clear, solid);
    ramp(Offset(wD - fe, 0), Offset(wD, 0), solid, clear);
    ramp(const Offset(0, 0), Offset(0, fe), clear, solid);
    ramp(Offset(0, hD - fe), Offset(0, hD), solid, clear);

    // Overall opacity, baked in.
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..color = const Color.fromRGBO(255, 255, 255, 0.82),
    );
    canvas.restore();

    final pic = recorder.endRecording();
    final img = await pic.toImage(sw, sh);
    pic.dispose();
    return img;
  }

  @override
  Widget build(BuildContext context) {
    final memoriesState = ref.watch(memoriesProvider);
    final memories = memoriesState.memories;
    final theme = ref.watch(activeThemeProvider);

    // Rebuild sprites when the archive changes.
    ref.listen<MemoriesState>(memoriesProvider, (_, __) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
    });

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 240),
      opacity: _entering ? 0.0 : 1.0,
      child: Container(
        color: theme.bg,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _MemoryWavesPainter(
                    time: _time,
                    sprites: _sprites,
                    theme: theme,
                    animate: true,
                    wave: _wave,
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 18),
                child: Column(
                  children: [
                    FadeTransition(
                      opacity: _fade(0.0),
                      child: Column(
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Image.asset('assets/images/logo_mark.png', width: 28, height: 28),
                              const SizedBox(width: 10),
                              Text(
                                'landing.title'.tr(),
                                style: AppTextStyles.mono(fontSize: 28, color: theme.fg, letterSpacing: 8, weight: FontWeight.w600),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'app.tagline'.tr(),
                            textAlign: TextAlign.center,
                            style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted.withValues(alpha: 0.9), letterSpacing: 1.0),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            width: 56,
                            height: 1.2,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Colors.transparent, theme.fg.withValues(alpha: 0.22), Colors.transparent],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    FadeTransition(
                      opacity: _fade(0.25),
                      child: Column(
                        children: [
                          if (!widget.hasMemories)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 4),
                              child: Text(
                                'landing.noMemories'.tr(),
                                textAlign: TextAlign.center,
                                style: AppTextStyles.mono(fontSize: 11, color: theme.fgMuted, height: 1.5),
                              ),
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                              decoration: BoxDecoration(
                                color: theme.bg2.withValues(alpha: theme.isDark ? 0.72 : 0.6),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: theme.line.withValues(alpha: 0.9)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(color: theme.fgMuted.withValues(alpha: 0.7), shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${memories.length} ${'common.memory'.plural(memories.length)} · all on device',
                                    style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted, letterSpacing: 1.1),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 16),
                          _EnterButton(theme: theme, onTap: _handleEnter),
                          const SizedBox(height: 10),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Text(
                              'landing.hint'.tr(),
                              textAlign: TextAlign.center,
                              style: AppTextStyles.mono(fontSize: 9.5, color: theme.fgMuted.withValues(alpha: 0.8), letterSpacing: 1.0),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MemoryWavesPainter extends CustomPainter {
  final ValueListenable<double> time;
  final List<ui.Image> sprites;
  final ArkETheme theme;
  final bool animate;
  final _WaveState wave;

  _MemoryWavesPainter({
    required this.time,
    required this.sprites,
    required this.theme,
    required this.animate,
    required this.wave,
  }) : super(repaint: time);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    final dark = theme.isDark;

    final bg = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, h),
        [
          Color.lerp(theme.bg, theme.bg2, 0.9) ?? theme.bg,
          theme.bg,
          Color.lerp(theme.bg, theme.bg2, 0.65) ?? theme.bg,
        ],
        const [0.0, 0.5, 1.0],
      );
    canvas.drawRect(rect, bg);

    if (sprites.isNotEmpty) {
      final t = animate ? time.value : 0.8;
      final laneCount = (h / 210).round().clamp(4, 7);
      final band = h / laneCount;
      final tileH = band * 0.37;
      final ampBase = band * 0.185;
      final pitch = tileH * (_kMaxDisplayAspect + 0.25);
      final count = ((w + 2 * pitch) / pitch).ceil() + 1;
      final total = count * pitch;
      final totalSlots = laneCount * count;

      if (wave.lanes != laneCount || wave.count != count || wave.sprite.length != totalSlots) {
        wave.lanes = laneCount;
        wave.count = count;
        wave.sprite = List<int>.generate(totalSlots, (_) => math.Random().nextInt(sprites.length));
        wave.prev = List<int>.filled(totalSlots, -1);
        wave.fadeStart = List<double>.filled(totalSlots, -100.0);
        wave.nextSwap = t + 0.5 + math.Random().nextDouble() * 0.9;
      }

      if (animate && sprites.length > 1 && t >= wave.nextSwap) {
        final idx = math.Random().nextInt(totalSlots);
        var ns = math.Random().nextInt(sprites.length);
        var guard = 0;
        while (ns == wave.sprite[idx] && guard++ < 32) {
          ns = math.Random().nextInt(sprites.length);
        }
        wave.prev[idx] = wave.sprite[idx];
        wave.sprite[idx] = ns;
        wave.fadeStart[idx] = t;
        wave.nextSwap = t + 0.7 + math.Random().nextDouble() * 1.2;
      }

      final paint = Paint()..filterQuality = FilterQuality.medium;
      final fadeTint = Paint()..filterQuality = FilterQuality.medium;
      final n = sprites.length;

      for (var i = 0; i < laneCount; i++) {
        final dir = i % 2 == 0 ? 1.0 : -1.0;
        final speed = 10.0 + ((i * 7) % 15);
        final wavelength = w * (0.85 + 0.25 * (((i * 37) % 11) / 10));
        final phase = i * 1.3;
        final amp = ampBase * (0.85 + 0.15 * (((i * 53) % 10) / 10));
        final offset0 = (i * 173.0) % (pitch * 4);
        final centerY = (i + 0.5) * band;
        for (var k = 0; k < count; k++) {
          var x = (offset0 + t * speed * dir + k * pitch) % total;
          if (x < 0) x += total;
          x -= pitch;
          if (x > w + 2 || x + pitch < -2) continue;
          final cx = x + pitch * 0.5;
          final arg = (cx / wavelength) * math.pi * 2 + phase;
          final cy = centerY + amp * math.sin(arg);
          final slope = amp * (math.pi * 2 / wavelength) * math.cos(arg);
          final rot = math.atan(slope) * 0.55;

          final slot = i * count + k;
          final fade = ((t - wave.fadeStart[slot]) / _kFadeSeconds).clamp(0.0, 1.0);
          final ease = fade * fade * (3 - 2 * fade);

          void drawSp(int sIdx, double alpha) {
            if (alpha <= 0.001 || sIdx < 0 || sIdx >= n) return;
            final sp = sprites[sIdx];
            final asp = sp.width / sp.height;
            // Draw at the sprite's own ratio. Only very wide sprites are
            // scaled down (same ratio) so a photo never overlaps its rail.
            var dw = tileH * asp;
            var dh = tileH;
            if (asp > _kMaxDisplayAspect) {
              dw = tileH * _kMaxDisplayAspect;
              dh = dw / asp;
            }
            fadeTint.color = Color.fromRGBO(255, 255, 255, alpha);
            canvas.save();
            canvas.translate(cx, cy);
            canvas.rotate(rot);
            canvas.drawImageRect(
              sp,
              Rect.fromLTWH(0, 0, sp.width.toDouble(), sp.height.toDouble()),
              Rect.fromLTWH(-dw * 0.5, -dh * 0.5, dw, dh),
              alpha >= 0.999 ? paint : fadeTint,
            );
            canvas.restore();
          }

          final p = wave.prev[slot];
          if (p >= 0 && fade < 1.0) {
            drawSp(p, 1.0);
            drawSp(wave.sprite[slot], ease);
          } else {
            if (fade >= 1.0) wave.prev[slot] = -1;
            drawSp(wave.sprite[slot], 1.0);
          }
        }
      }
    }

    // Scrims: soft center behind the text, top/bottom, and fading sides.
    final center = Paint()
      ..shader = ui.Gradient.radial(
        Offset(w * 0.5, h * 0.46),
        math.max(w, h) * 0.42,
        [
          theme.bg.withValues(alpha: dark ? 0.58 : 0.64),
          theme.bg.withValues(alpha: 0.0),
        ],
        const [0.0, 1.0],
      );
    canvas.drawRect(rect, center);

    final tb = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, h),
        [
          theme.bg.withValues(alpha: dark ? 0.55 : 0.60),
          theme.bg.withValues(alpha: 0.0),
          theme.bg.withValues(alpha: 0.0),
          theme.bg.withValues(alpha: dark ? 0.88 : 0.90),
        ],
        const [0.0, 0.22, 0.74, 1.0],
      );
    canvas.drawRect(rect, tb);

    final side = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(w, 0),
        [
          theme.bg.withValues(alpha: dark ? 0.80 : 0.85),
          theme.bg.withValues(alpha: 0.0),
          theme.bg.withValues(alpha: 0.0),
          theme.bg.withValues(alpha: dark ? 0.80 : 0.85),
        ],
        const [0.0, 0.10, 0.90, 1.0],
      );
    canvas.drawRect(rect, side);
  }

  @override
  bool shouldRepaint(covariant _MemoryWavesPainter oldDelegate) =>
      oldDelegate.sprites != sprites ||
      oldDelegate.theme.id != theme.id ||
      oldDelegate.theme.bg != theme.bg ||
      oldDelegate.animate != animate;
}

class _EnterButton extends StatefulWidget {
  final ArkETheme theme;
  final VoidCallback onTap;

  const _EnterButton({required this.theme, required this.onTap});

  @override
  State<_EnterButton> createState() => _EnterButtonState();
}

class _EnterButtonState extends State<_EnterButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 110),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          decoration: BoxDecoration(
            color: _pressed ? theme.fg.withOpacity(0.10) : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: theme.fg.withOpacity(_pressed ? 0.42 : 0.28), width: 1),
          ),
          child: Text(
            'landing.button'.tr(),
            style: AppTextStyles.mono(fontSize: 11.5, color: theme.fg, weight: FontWeight.w600, letterSpacing: 2.4),
          ),
        ),
      ),
    );
  }
}
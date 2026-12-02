import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/motion.dart';
import '../../core/theme/tokens.dart';

/// Beta 6.9 (M7, owner Q2): a short burst of confetti over the screen, only
/// for a record, a new badge or a streak milestone. At most 1.2 s, in the
/// palette's colours, never twice for the same [id] in an app run, nothing
/// under reduced motion. Drawn by hand: no package, so it ships in a patch.
abstract final class FitConfetti {
  static const Duration length = Duration(milliseconds: 1200);

  static final Set<String> _done = <String>{};

  /// Tests start with nothing celebrated.
  @visibleForTesting
  static void reset() => _done.clear();

  /// True when it played (false: already played for [id], reduced motion or
  /// no overlay).
  static bool burst(BuildContext context, {required String id}) {
    if (FitMotion.reduced(context)) return false;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null || !_done.add(id)) return false;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: _Burst(
          key: const ValueKey('fit.confetti'),
          colours: <Color>[
            FitColors.accent,
            FitColors.pine,
            FitColors.amber,
            FitColors.oxide,
          ],
          onDone: () => entry.remove(),
        ),
      ),
    );
    overlay.insert(entry);
    return true;
  }
}

class _Burst extends StatefulWidget {
  const _Burst({required this.colours, required this.onDone, super.key});

  final List<Color> colours;
  final VoidCallback onDone;

  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: FitConfetti.length)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) widget.onDone();
        })
        ..forward();

  late final List<_Bit> _bits = () {
    final r = math.Random(7);
    return <_Bit>[
      for (var i = 0; i < 48; i++)
        _Bit(
          angle: -math.pi / 2 + (r.nextDouble() - 0.5) * math.pi * 0.9,
          speed: 0.55 + r.nextDouble() * 0.45,
          spin: (r.nextDouble() - 0.5) * 12,
          colour: widget.colours[i % widget.colours.length],
          wide: r.nextBool(),
        ),
    ];
  }();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(
          size: Size.infinite,
          painter: _ConfettiPainter(t: _c.value, bits: _bits),
        ),
      );
}

class _Bit {
  const _Bit({
    required this.angle,
    required this.speed,
    required this.spin,
    required this.colour,
    required this.wide,
  });

  final double angle;
  final double speed;
  final double spin;
  final Color colour;
  final bool wide;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.t, required this.bits});

  final double t;
  final List<_Bit> bits;

  @override
  void paint(Canvas canvas, Size size) {
    // From a point a third of the way down: up and out, then falling.
    final origin = Offset(size.width / 2, size.height / 3);
    final reach = size.shortestSide * 0.6;
    final fade = t < 0.7 ? 1.0 : (1 - (t - 0.7) / 0.3).clamp(0.0, 1.0);
    final paint = Paint();
    for (final b in bits) {
      final d = reach * b.speed * Curves.easeOut.transform(t);
      final fall = size.height * 0.35 * t * t;
      final at =
          origin + Offset(math.cos(b.angle) * d, math.sin(b.angle) * d + fall);
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(b.spin * t);
      paint.color = b.colour.withValues(alpha: fade);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: b.wide ? 9 : 5,
            height: b.wide ? 5 : 9,
          ),
          const Radius.circular(1.5),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

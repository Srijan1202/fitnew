import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/motion.dart';

/// Beta 6.9 (M6): a small reward. When [token] changes to a new non-null
/// value (not on the first build), [child] pops (1 → [scale] → 1), [onPop]
/// runs (a haptic, confetti) and, with a [burst] icon, six small copies fly
/// out and fade. Under reduced motion only [onPop] runs.
class FitPop extends StatefulWidget {
  const FitPop({
    required this.token,
    required this.child,
    this.scale = 1.15,
    this.onPop,
    this.burst,
    this.burstColor,
    super.key,
  });

  final Object? token;
  final Widget child;
  final double scale;
  final void Function(Object token)? onPop;

  /// An icon already in the release font (a patch can't add one).
  final IconData? burst;
  final Color? burstColor;

  @override
  State<FitPop> createState() => _FitPopState();
}

class _FitPopState extends State<FitPop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: FitMotion.quick * 2,
  );

  @override
  void didUpdateWidget(FitPop old) {
    super.didUpdateWidget(old);
    final t = widget.token;
    if (t != null && t != old.token) {
      widget.onPop?.call(t);
      if (!FitMotion.reduced(context)) _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _scale(double t) {
    // Up over the first 40%, back over the rest; no overshoot below 1.
    final up = (t / 0.4).clamp(0.0, 1.0);
    final down = ((t - 0.4) / 0.6).clamp(0.0, 1.0);
    final s = widget.scale - 1;
    return 1 +
        s * FitMotion.enter.transform(up) -
        s * Curves.easeInOut.transform(down);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final t = _c.value;
          final popped = Transform.scale(scale: _scale(t), child: child);
          final icon = widget.burst;
          if (icon == null || t == 0 || t == 1) return popped;
          return CustomPaint(
            foregroundPainter: _BurstPainter(
              t: t,
              icon: icon,
              color: widget.burstColor ?? IconTheme.of(context).color!,
            ),
            child: popped,
          );
        },
      );
}

class _BurstPainter extends CustomPainter {
  _BurstPainter({required this.t, required this.icon, required this.color});

  final double t;
  final IconData icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final out = FitMotion.enter.transform(t);
    for (var i = 0; i < 6; i++) {
      final a = -math.pi / 2 + (i - 2.5) * 0.45;
      final at = centre + Offset(math.cos(a), math.sin(a)) * (6 + 22 * out);
      final tp = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            fontSize: 9,
            color: color.withValues(alpha: (1 - t).clamp(0, 1)),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t || old.color != color;
}

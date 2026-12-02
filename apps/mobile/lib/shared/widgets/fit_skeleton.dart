import 'package:flutter/material.dart';

import '../../core/theme/motion.dart';
import '../../core/theme/tokens.dart';
import 'fit_glass.dart';

/// Beta 6.9 (M8): while a screen loads, grey shapes like its content with a
/// soft light sweeping across, instead of a spinner. A button keeps its own
/// small spinner.

/// One grey shape: a line of text, a number, an avatar.
class FitBone extends StatelessWidget {
  const FitBone({
    required this.height,
    this.width,
    this.circle = false,
    super.key,
  });

  final double height;
  final double? width;
  final bool circle;

  @override
  Widget build(BuildContext context) => Container(
        width: circle ? height : width,
        height: height,
        decoration: BoxDecoration(
          color: FitColors.paper2,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius:
              circle ? null : const BorderRadius.all(Radius.circular(6)),
        ),
      );
}

/// A light band crossing [child] every 1.2 s, for 8 s, then still (nothing
/// loops forever: the battery, and tests settle). None under reduced motion.
class FitShimmer extends StatefulWidget {
  const FitShimmer({required this.child, super.key});

  final Widget child;

  static const Duration sweep = Duration(milliseconds: 1200);
  static const Duration length = Duration(seconds: 8);

  @override
  State<FitShimmer> createState() => _FitShimmerState();
}

class _FitShimmerState extends State<FitShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: FitShimmer.length);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!FitMotion.reduced(context) && !_c.isAnimating && _c.value == 0) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (FitMotion.reduced(context)) return widget.child;
    final base = FitColors.paper2;
    final light = Color.lerp(base, FitColors.ink, 0.10)!;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        if (_c.value == 0 || _c.isCompleted) return child!;
        final sweeps =
            FitShimmer.length.inMilliseconds / FitShimmer.sweep.inMilliseconds;
        final at = (_c.value * sweeps) % 1;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rect) => LinearGradient(
            colors: <Color>[base, light, base],
            stops: const <double>[0.35, 0.5, 0.65],
            transform: _Slide(at),
          ).createShader(rect),
          child: child,
        );
      },
    );
  }
}

class _Slide extends GradientTransform {
  const _Slide(this.at);

  final double at;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * (2 * at - 1), 0, 0);
}

/// [count] block-shaped placeholders, as a list of cards loads.
class FitSkeletonList extends StatelessWidget {
  const FitSkeletonList({
    this.count = 3,
    this.padding = const EdgeInsets.fromLTRB(
      FitSpacing.screen,
      FitSpacing.sm,
      FitSpacing.screen,
      FitSpacing.sm,
    ),
    super.key,
  });

  final int count;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => FitShimmer(
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (var i = 0; i < count; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: FitSpacing.md),
                FitBlock(
                  padding: const EdgeInsets.all(FitSpacing.md),
                  child: Row(
                    children: <Widget>[
                      const FitBone(height: 40, circle: true),
                      const SizedBox(width: FitSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            FitBone(height: 14, width: 120 + (i % 3) * 36.0),
                            const SizedBox(height: FitSpacing.sm),
                            const FitBone(height: 12, width: 180),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      );
}

import 'dart:ui' show FontFeature, lerpDouble;

import 'package:flutter/widgets.dart';

import '../../core/theme/motion.dart';

/// Beta 6.9 (M1): numbers that count to their value. From 0 the first time
/// the widget is shown; from the old value when it changes. Fixed-width
/// digits, so the width doesn't jitter. Under reduced motion the final text
/// shows at once.
///
/// [values] are tweened one by one, so a range ("1,580–1,750") counts up as
/// a range; [format] turns the current values into the text.
class FitCountUp extends StatefulWidget {
  const FitCountUp({
    required this.values,
    required this.format,
    this.style,
    this.textKey,
    this.maxLines,
    this.overflow,
    this.textAlign,
    super.key,
  });

  /// One number: [show] gets the current value.
  FitCountUp.one({
    required double value,
    required String Function(double v) show,
    this.style,
    this.textKey,
    this.maxLines,
    this.overflow,
    this.textAlign,
    super.key,
  })  : values = <double>[value],
        format = ((List<double> v) => show(v.first));

  final List<double> values;
  final String Function(List<double> current) format;
  final TextStyle? style;

  /// On the [Text], where tests and semantics look for it.
  final Key? textKey;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;

  @override
  State<FitCountUp> createState() => _FitCountUpState();
}

class _FitCountUpState extends State<FitCountUp>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  late List<double> _from = List<double>.filled(widget.values.length, 0);
  late List<double> _to = widget.values;
  bool _started = false;

  List<double> _now() {
    final t = FitMotion.enter.transform(_c.value);
    return <double>[
      for (var i = 0; i < _to.length; i++) lerpDouble(_from[i], _to[i], t)!,
    ];
  }

  void _run() {
    _c.duration = FitMotion.of(context, FitMotion.emphasis);
    _c.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _run();
    }
  }

  @override
  void didUpdateWidget(FitCountUp old) {
    super.didUpdateWidget(old);
    if (!_same(old.values, widget.values)) {
      final now = _now();
      _from = now.length == widget.values.length
          ? now
          : List<double>.filled(widget.values.length, 0);
      _to = widget.values;
      _run();
    }
  }

  static bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Text(
          widget.format(_now()),
          key: widget.textKey,
          maxLines: widget.maxLines,
          overflow: widget.overflow,
          textAlign: widget.textAlign,
          style: (widget.style ?? const TextStyle()).copyWith(
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      );
}

/// Beta 6.9 (M2): a fill that sweeps in from empty the first time it is
/// shown and slides to a new value when it changes. [builder] gets the
/// current fraction (rings, bars). Under reduced motion it starts full.
class FitFill extends StatelessWidget {
  const FitFill({required this.value, required this.builder, super.key});

  final double value;
  final Widget Function(BuildContext context, double value) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: value),
        duration: FitMotion.of(context, FitMotion.emphasis),
        curve: FitMotion.enter,
        builder: (context, v, _) => builder(context, v),
      );
}

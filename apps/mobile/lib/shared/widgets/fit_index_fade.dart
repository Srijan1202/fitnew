import 'package:flutter/widgets.dart';

import '../../core/theme/motion.dart';

/// Beta 6.9 (M3, M4): when [index] changes, [child] fades in and, with a
/// [shift], slides that far from the side of the choice (a later part comes
/// from the right). The child is kept, not rebuilt, so an [IndexedStack]
/// underneath keeps each part's scroll and state. Under reduced motion it
/// just shows the new part.
class FitIndexFade extends StatefulWidget {
  const FitIndexFade({
    required this.index,
    required this.child,
    this.shift = FitMotion.shift,
    super.key,
  });

  final int index;
  final Widget child;

  /// Logical pixels; 0 for a plain fade (the bottom tabs).
  final double shift;

  @override
  State<FitIndexFade> createState() => _FitIndexFadeState();
}

class _FitIndexFadeState extends State<FitIndexFade>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, value: 1);

  /// +1 when the new part is to the right of the old one, -1 to the left.
  double _side = 0;

  @override
  void didUpdateWidget(FitIndexFade old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      _side = widget.index > old.index ? 1 : -1;
      _c.duration = FitMotion.of(context, FitMotion.standard);
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (_, child) {
          final t = FitMotion.enter.transform(_c.value);
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(_side * widget.shift * (1 - t), 0),
              child: child,
            ),
          );
        },
      );
}

/// The parts under a [FitModeSwitch]: an [IndexedStack] that fades the
/// chosen part in from its side (beta 6.9, M3).
class FitModeStack extends StatelessWidget {
  const FitModeStack({required this.index, required this.children, super.key});

  final int index;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => FitIndexFade(
        index: index,
        child: IndexedStack(index: index, children: children),
      );
}

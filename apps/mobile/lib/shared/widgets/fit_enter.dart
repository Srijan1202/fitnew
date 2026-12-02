import 'package:flutter/widgets.dart';

import '../../core/theme/motion.dart';

/// Beta 6.9 (M5): a block that fades in and rises [FitMotion.shift] px,
/// [FitMotion.stagger] after the block before it ([order]).
///
/// Only while its screen ([group]) is opening: a group opens the first time
/// any of its blocks is built in this app run and stays open for
/// [window], so blocks that arrive with the data still join in. After that
/// nothing in the group animates again: not on a tab switch back, not on a
/// refresh. Under reduced motion it never animates.
class FitEnter extends StatefulWidget {
  const FitEnter({
    required this.group,
    required this.order,
    required this.child,
    super.key,
  });

  final String group;
  final int order;
  final Widget child;

  /// How long a screen counts as opening.
  static const Duration window = Duration(milliseconds: 1500);

  /// The latest an [order] starts: 8 blocks; the rest come with the 8th.
  static const int maxOrder = 8;

  static final Map<String, DateTime> _opened = <String, DateTime>{};

  /// Tests start each case with every screen unopened.
  @visibleForTesting
  static void reset() => _opened.clear();

  @override
  State<FitEnter> createState() => _FitEnterState();
}

class _FitEnterState extends State<FitEnter>
    with SingleTickerProviderStateMixin {
  AnimationController? _c;
  late Animation<double> _t;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c != null || FitMotion.reduced(context)) return;
    final now = DateTime.now();
    final opened = FitEnter._opened.putIfAbsent(widget.group, () => now);
    if (now.difference(opened) > FitEnter.window) return;
    final delay = FitMotion.stagger * widget.order.clamp(0, FitEnter.maxOrder);
    final total = delay + FitMotion.standard;
    final c = AnimationController(vsync: this, duration: total);
    _t = CurvedAnimation(
      parent: c,
      curve: Interval(
        delay.inMicroseconds / total.inMicroseconds,
        1,
        curve: FitMotion.enter,
      ),
    );
    _c = c..forward();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return widget.child;
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (_, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(
          offset: Offset(0, FitMotion.shift * (1 - _t.value)),
          child: child,
        ),
      ),
    );
  }
}

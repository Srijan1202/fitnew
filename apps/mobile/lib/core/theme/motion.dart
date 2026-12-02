import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Beta 6.9 (plan §1): one set of timings for every animation in FITOS.
/// Subtle by the owner's choice (Q4): short, small moves, no overshoot.
///
/// A screen never builds its own `Duration(...)` for motion. It asks
/// [FitMotion.of], which is zero when the phone's "Remove animations" is on,
/// so numbers, rings and pages simply appear.
abstract final class FitMotion {
  /// Taps and ticks.
  static const Duration quick = Duration(milliseconds: 150);

  /// Switches, fades and page changes.
  static const Duration standard = Duration(milliseconds: 250);

  /// Fills and count-ups.
  static const Duration emphasis = Duration(milliseconds: 400);

  /// Between one block and the next in a staggered entrance.
  static const Duration stagger = Duration(milliseconds: 40);

  /// Arriving.
  static const Curve enter = Curves.easeOutCubic;

  /// Leaving.
  static const Curve exit = Curves.easeInCubic;

  /// The largest move, in logical pixels.
  static const double shift = 8;

  /// True when the phone asks for no animations.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [d], or zero under reduced motion.
  static Duration of(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;

  /// A logged set (Q3: Android plays it only when the phone's touch
  /// feedback is on).
  static void light() => HapticFeedback.lightImpact();

  /// A record or a milestone.
  static void medium() => HapticFeedback.mediumImpact();

  /// A switch or a chip.
  static void tick() => HapticFeedback.selectionClick();
}

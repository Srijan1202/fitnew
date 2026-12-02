import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/tokens.dart';
import '../../../exercise/presentation/widgets/exercise_demo_sheet.dart';
import '../../../training/domain/entities/program.dart';
import '../../../training/presentation/widgets/set_row.dart';
import '../../../profile/domain/entities/vocabulary.dart';
import '../../domain/entities/workout.dart';
import '../../../../shared/widgets/fit_action_row.dart';
import '../../../../shared/widgets/fit_glass.dart';
import 'plate_sheet.dart';
import '../../../exercise/data/demo_approvals_api.dart';
import '../../../../core/theme/motion.dart';
import '../../../../shared/widgets/fit_pop.dart';
import '../../../../shared/widgets/fit_confetti.dart';

/// One exercise in the session in progress. Collapsed: number, name,
/// "done / planned sets". Expanded: every set as a row — logged sets in
/// pine with a check, the next one pre-filled with a **done** tap — then
/// "+ Add set", "− Remove set", "Drop set", "Superset with next", Replace,
/// Remove. Beta 3.6: a set row swiped left is removed for this workout.
///
/// Nothing here decides a number: pending values come from the server's
/// prefill (what you did last time, a deload's lighter load, or the plan)
/// or copy the row above. The engine's suggestion is a line with its reason
/// and a one-tap **Apply** (owner, 2026-10-23); in a deload week the plan's
/// original targets show beside the lighter ones.
class SessionExerciseCard extends StatelessWidget {
  const SessionExerciseCard({
    required this.index,
    required this.exercise,
    required this.rows,
    required this.expanded,
    required this.supersetWithNext,
    required this.canSuperset,
    required this.onToggle,
    required this.onPendingChanged,
    required this.onLog,
    required this.onLoggedChanged,
    required this.onDeleteLogged,
    required this.onAddSet,
    required this.onRemoveRow,
    required this.onRemoveSet,
    required this.onDropSet,
    required this.onSupersetToggle,
    required this.onReplace,
    required this.onRemove,
    this.onApplySuggestion,
    this.onRecommendationTap,
    this.prSetIds = const <String>{},
    super.key,
  });

  final int index;
  final SessionExercise exercise;

  /// The rows to show, in order (pending and logged).
  final List<SessionSetRow> rows;
  final bool expanded;
  final bool supersetWithNext;
  final bool canSuperset;
  final VoidCallback onToggle;
  final void Function(SessionSetRow row, PlannedSet values) onPendingChanged;
  final void Function(SessionSetRow row) onLog;
  final void Function(SetLog set, PlannedSet values) onLoggedChanged;
  final void Function(SetLog set) onDeleteLogged;
  final VoidCallback onAddSet;

  /// Beta 3.6: removes a swiped row; null for a row that cannot go (a set
  /// still to do with logged sets after it, or the only row).
  final VoidCallback? Function(SessionSetRow row) onRemoveRow;

  /// Beta 3.6: removes the last set still to do; null when there is none.
  final VoidCallback? onRemoveSet;
  final VoidCallback? onDropSet;
  final VoidCallback onSupersetToggle;
  final VoidCallback onReplace;
  final VoidCallback onRemove;

  /// Owner 2026-10-23: the rows open at last time's numbers; this puts
  /// the suggestion on them. Null when there is nothing to apply.
  final VoidCallback? onApplySuggestion;

  /// Tap on the reason line: the sheet with the full reason, the last
  /// three sessions and Apply.
  final VoidCallback? onRecommendationTap;

  /// Client set ids that beat the prior best when logged (PR moment).
  final Set<String> prSetIds;

  /// Plan §6: pine for increase-load, ink for add-reps / hold, amber for
  /// reduce-load / deload, ink60 for establish-baseline.
  static Color actionColor(ProgressionAction a) => switch (a) {
        ProgressionAction.increaseLoad => FitColors.pine,
        ProgressionAction.addReps || ProgressionAction.hold => FitColors.ink,
        ProgressionAction.reduceLoad ||
        ProgressionAction.deload =>
          FitColors.amber,
        ProgressionAction.establishBaseline => FitColors.ink60,
      };

  static String actionGlyph(ProgressionAction a) => switch (a) {
        ProgressionAction.increaseLoad => '↑',
        ProgressionAction.addReps => '+',
        ProgressionAction.hold => '=',
        ProgressionAction.reduceLoad || ProgressionAction.deload => '↓',
        ProgressionAction.establishBaseline => '·',
      };

  /// The weight the plates sheet opens on: the next set to do, else the
  /// last one shown.
  double? _barKg() {
    for (final r in rows) {
      if (r.logged == null && r.values.weightKg != null) {
        return r.values.weightKg;
      }
    }
    for (final r in rows.reversed) {
      if (r.values.weightKg != null) return r.values.weightKg;
    }
    return null;
  }

  static String _kg(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  /// "65 kg × 6" / "bodyweight × 12" — the recommendation in one line. A
  /// loaded lift with no weight yet (a baseline) says just "3–6 reps", never
  /// "bodyweight" (beta 6.7.1: Barbell Row read "bodyweight × 3–6").
  static String recommendationLabel(
    ProgressionRecommendation r, {
    List<Equipment> equipment = const <Equipment>[],
  }) {
    if (r.weightKg != null) return '${_kg(r.weightKg!)} kg × ${r.repTarget}';
    if (isBodyweightLift(equipment)) return 'bodyweight × ${r.repTarget}';
    return '${r.repTarget} reps';
  }

  /// Plan targets summarised: "4 × 6–12 @ 80 kg".
  static String targetsLabel(List<PlannedSet> targets) {
    if (targets.isEmpty) return 'no sets';
    final t = targets.first;
    final reps =
        t.repsMin == t.repsMax ? '${t.repsMax}' : '${t.repsMin}–${t.repsMax}';
    final load = t.weightKg == null ? '' : ' @ ${_kg(t.weightKg!)} kg';
    return '${targets.length} × $reps$load';
  }

  @override
  Widget build(BuildContext context) => FitBlock(
        // ADR-029: each exercise its own block on the glass palettes.
        margin: const EdgeInsets.fromLTRB(12, 5, 12, 5),
        child: _content(context),
      );

  Widget _content(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final x = exercise;
    final key = 'session.${x.clientExerciseId}';
    final logged = x.sets.where((s) => s.setType == SetType.working).length;
    final planned = x.targets.length;
    final last = x.lastPerformance;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const FitRule(),
        InkWell(
          key: ValueKey('$key.header'),
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: FitSpacing.screen,
              vertical: FitSpacing.md,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  width: 34,
                  child: Text(
                    '$index',
                    style: textTheme.displaySmall?.copyWith(
                      height: 1,
                      color: logged >= planned && planned > 0
                          ? FitColors.pine
                          : FitColors.ink,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(x.name, style: textTheme.titleLarge),
                          ),
                          // Beta 5.0 (owner): how to do it, without leaving
                          // (beta 5.2: once its demo is approved).
                          Consumer(
                            builder: (context, ref, _) => ref.watch(
                                      approvedDemoProvider(x.slug),
                                    ) ==
                                    null
                                ? const SizedBox.shrink()
                                : IconButton(
                                    key: ValueKey('$key.how'),
                                    tooltip: 'How to do it',
                                    onPressed: () => showExerciseDemoSheet(
                                      context,
                                      exerciseId: x.exerciseId,
                                      slug: x.slug,
                                      name: x.name,
                                    ),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints.tightFor(
                                      width: 32,
                                      height: 28,
                                    ),
                                    iconSize: 20,
                                    icon: Icon(
                                      Icons.play_circle_outline,
                                      color: FitColors.ink60,
                                    ),
                                  ),
                          ),
                          // Beta 6.4 (N3): which plates go on the bar.
                          if (x.equipment.contains(Equipment.barbell))
                            IconButton(
                              key: ValueKey('$key.plates'),
                              tooltip: 'Plates',
                              onPressed: () =>
                                  showPlateSheet(context, kg: _barKg()),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints.tightFor(
                                width: 32,
                                height: 28,
                              ),
                              iconSize: 20,
                              icon: Icon(
                                Icons.fitness_center,
                                color: FitColors.ink60,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: FitSpacing.xs),
                      Text(
                        [
                          if (x.primaryMuscles.isNotEmpty)
                            x.primaryMuscles.first.label,
                          x.equipment.map((e) => e.label).join(' + '),
                        ].join(' · '),
                        style: textTheme.bodyMedium,
                      ),
                      if (last != null) ...<Widget>[
                        const SizedBox(height: FitSpacing.xs),
                        Text(
                          'Last time: ${last.sets.map((s) => '${s.weightKg == null ? '—' : _kg(s.weightKg!)}×${s.reps}').join('  ')}',
                          key: ValueKey('$key.last'),
                          style: textTheme.bodyMedium
                              ?.copyWith(color: FitColors.ink60),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      if (x.recommendation != null) ...<Widget>[
                        const SizedBox(height: FitSpacing.xs),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: InkWell(
                                key: ValueKey('$key.recommendation'),
                                onTap: onRecommendationTap,
                                child: Text(
                                  '${actionGlyph(x.recommendation!.action)} ${recommendationLabel(x.recommendation!, equipment: x.equipment)} — ${x.recommendation!.reason}',
                                  style: textTheme.bodyMedium?.copyWith(
                                    color:
                                        actionColor(x.recommendation!.action),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            if (onApplySuggestion != null)
                              TextButton(
                                key: ValueKey('$key.apply'),
                                onPressed: onApplySuggestion,
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  minimumSize: const Size(48, 36),
                                ),
                                child: const Text('Apply'),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: FitSpacing.md),
                if (prSetIds.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: FitSpacing.sm),
                    child: Text(
                      'PR',
                      key: ValueKey('$key.pr'),
                      style:
                          textTheme.labelSmall?.copyWith(color: FitColors.pine),
                    ),
                  ),
                Text(
                  planned > 0 ? '$logged / $planned' : '$logged sets',
                  key: ValueKey('$key.count'),
                  style: textTheme.titleMedium?.copyWith(
                    color: logged >= planned && planned > 0
                        ? FitColors.pine
                        : FitColors.ink,
                  ),
                ),
                const SizedBox(width: FitSpacing.sm),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: Icon(
                      Icons.expand_more,
                      size: 22,
                      color: FitColors.ink60,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (supersetWithNext)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FitSpacing.screen + 34,
              0,
              FitSpacing.screen,
              FitSpacing.sm,
            ),
            child: Text(
              'SUPERSET · alternate sets with the next exercise',
              key: ValueKey('$key.superset'),
              style: textTheme.labelSmall?.copyWith(color: FitColors.ink60),
            ),
          ),
        if (expanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FitSpacing.screen,
              0,
              FitSpacing.screen,
              FitSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (x.originalTargets != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: FitSpacing.sm),
                    child: Text(
                      'DELOAD · plan was ${targetsLabel(x.originalTargets!)}',
                      key: ValueKey('$key.originals'),
                      style: textTheme.labelSmall
                          ?.copyWith(color: FitColors.amber),
                    ),
                  ),
                for (final row in rows) _row(context, key, row),
                const SizedBox(height: FitSpacing.sm),
                // Beta 6.7.1: the sets on one line, the rest in ⋯ (was six
                // links in two rows).
                FitActionRow(
                  menuKey: ValueKey('$key.more'),
                  actions: <FitAction>[
                    FitAction(
                      '+ Add set',
                      onAddSet,
                      key: ValueKey('$key.addSet'),
                    ),
                    FitAction(
                      '− Remove set',
                      onRemoveSet,
                      key: ValueKey('$key.removeSet'),
                    ),
                    FitAction(
                      'Drop set',
                      onDropSet,
                      key: ValueKey('$key.dropSet'),
                    ),
                    if (canSuperset)
                      FitAction(
                        supersetWithNext ? 'Un-superset' : 'Superset with next',
                        onSupersetToggle,
                        key: ValueKey('$key.supersetToggle'),
                      ),
                    FitAction(
                      'Replace',
                      onReplace,
                      key: ValueKey('$key.replace'),
                    ),
                    FitAction(
                      'Remove',
                      onRemove,
                      key: ValueKey('$key.remove'),
                      destructive: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// Last time's heaviest working load, if any.
  static double? _lastWeight(SessionExercise x) {
    final weights = x.lastPerformance?.sets
        .map((s) => s.weightKg)
        .whereType<double>()
        .toList();
    if (weights == null || weights.isEmpty) return null;
    return weights.reduce((a, b) => a > b ? a : b);
  }

  static double? lastWeightOf(SessionExercise x) => _lastWeight(x);

  Widget _row(BuildContext context, String key, SessionSetRow row) {
    final textTheme = Theme.of(context).textTheme;
    final logged = row.logged;
    final rowKey =
        '$key.set.${row.setIndex}${row.setType == SetType.drop ? '.drop' : ''}';
    final remove = onRemoveRow(row);
    final content = _rowContent(context, rowKey, row);
    if (remove == null) return content;
    // The swipe only asks; the row goes (or turns back into a set to do)
    // when the session changes, so the slide never outlives it.
    return Dismissible(
      key: ValueKey(
        '$rowKey.swipe.${logged?.clientSetId ?? exercise.extraRows}',
      ),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) async {
        remove();
        return false;
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: FitSpacing.md),
        color: FitColors.amber.withValues(alpha: 0.18),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.delete_outline, color: FitColors.ink),
            const SizedBox(width: FitSpacing.xs),
            Text('Remove', style: textTheme.labelLarge),
          ],
        ),
      ),
      child: content,
    );
  }

  Widget _rowContent(BuildContext context, String rowKey, SessionSetRow row) {
    final textTheme = Theme.of(context).textTheme;
    final logged = row.logged;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (row.setType != SetType.working)
                Padding(
                  padding: const EdgeInsets.only(left: 34, top: FitSpacing.xs),
                  child: Text(
                    row.setType.label.toUpperCase(),
                    style: textTheme.labelSmall,
                  ),
                ),
              SetRow(
                key: ValueKey(rowKey),
                rowKey: rowKey,
                set: row.values,
                incrementKg: exercise.incrementKg,
                enabled: true,
                onChanged: (next) => logged == null
                    ? onPendingChanged(row, next)
                    : onLoggedChanged(logged, next),
                trailing: _original(context, rowKey, row),
              ),
            ],
          ),
        ),
        const SizedBox(width: FitSpacing.xs),
        // Done: ink circle to tap; pine check once logged (tap again to
        // un-log a mis-tap); a star when the set beat the prior best.
        InkWell(
          key: ValueKey('$rowKey.done'),
          onTap:
              logged == null ? () => onLog(row) : () => onDeleteLogged(logged),
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          child: Semantics(
            button: true,
            label: logged == null
                ? 'Log set ${row.setIndex}'
                : 'Set ${row.setIndex} logged',
            // Beta 6.9 (M6, M7): a logged set pops with a light haptic; a
            // record with a medium one and confetti, once per set.
            child: FitPop(
              token: logged == null
                  ? null
                  : prSetIds.contains(logged.clientSetId)
                      ? 'star:${logged.clientSetId}'
                      : 'set:${logged.clientSetId}',
              onPop: (t) {
                final id = '$t';
                if (id.startsWith('star:')) {
                  FitMotion.medium();
                  FitConfetti.burst(context, id: 'pr:${id.substring(5)}');
                } else {
                  FitMotion.light();
                }
              },
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: logged == null ? FitColors.ink : FitColors.pine,
                ),
                child: Icon(
                  logged == null
                      ? Icons.check
                      : prSetIds.contains(logged.clientSetId)
                          ? Icons.star
                          : Icons.done_all,
                  key: ValueKey(
                    '$rowKey.${logged != null && prSetIds.contains(logged.clientSetId) ? 'star' : 'icon'}',
                  ),
                  size: 20,
                  color: FitColors.paper,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Deload week: the plan's original target for this set, in ink35,
  /// beside the lighter number (plan §6).
  Widget? _original(BuildContext context, String rowKey, SessionSetRow row) {
    final originals = exercise.originalTargets;
    if (originals == null || row.setType != SetType.working) return null;
    if (row.setIndex > originals.length) return null;
    final o = originals[row.setIndex - 1];
    final reps =
        o.repsMin == o.repsMax ? '${o.repsMax}' : '${o.repsMin}–${o.repsMax}';
    return Padding(
      padding: const EdgeInsets.only(left: FitSpacing.xs),
      child: Text(
        o.weightKg == null ? 'plan $reps' : 'plan ${_kg(o.weightKg!)}×$reps',
        key: ValueKey('$rowKey.original'),
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: FitColors.ink35),
      ),
    );
  }
}

/// A row on the card: either a logged set (with its [SetLog]) or a pending
/// one the user has not tapped done on yet.
class SessionSetRow {
  const SessionSetRow({
    required this.setIndex,
    required this.setType,
    required this.values,
    this.logged,
    this.plannedSetId,
  });

  final int setIndex;
  final SetType setType;

  /// reps (min == max), weight, rir — in the plan's set shape so the
  /// existing stepper row renders it.
  final PlannedSet values;
  final SetLog? logged;
  final String? plannedSetId;

  String get key => '$setIndex.${setType.wire}';
}

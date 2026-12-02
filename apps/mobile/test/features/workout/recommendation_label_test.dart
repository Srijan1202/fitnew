import 'package:fitos/features/profile/domain/entities/vocabulary.dart';
import 'package:fitos/features/workout/domain/entities/workout.dart';
import 'package:fitos/features/workout/presentation/widgets/session_exercise_card.dart';
import 'package:flutter_test/flutter_test.dart';

/// Beta 6.7.1: a loaded lift with no weight yet never reads "bodyweight".
void main() {
  ProgressionRecommendation rec(double? kg) => ProgressionRecommendation(
        action: ProgressionAction.establishBaseline,
        weightKg: kg,
        repTarget: '3–6',
        targetRir: 1,
        reason: 'r',
        basis: 'calculated',
        sessionsConsidered: 0,
      );

  test('a weight reads "kg × reps"', () {
    expect(
      SessionExerciseCard.recommendationLabel(
        rec(62.5),
        equipment: const [Equipment.barbell],
      ),
      '62.5 kg × 3–6',
    );
  });

  test('a loaded lift with no weight reads just the reps', () {
    expect(
      SessionExerciseCard.recommendationLabel(
        rec(null),
        equipment: const [Equipment.barbell],
      ),
      '3–6 reps',
    );
    expect(
      SessionExerciseCard.recommendationLabel(
        rec(null),
        equipment: const [Equipment.pullUpBar, Equipment.dumbbell],
      ),
      '3–6 reps',
    );
  });

  test('isBodyweightLift: only no-load equipment', () {
    expect(isBodyweightLift(const [Equipment.pullUpBar]), isTrue);
    expect(
      isBodyweightLift(const [Equipment.bodyweight, Equipment.resistanceBand]),
      isTrue,
    );
    expect(isBodyweightLift(const [Equipment.barbell]), isFalse);
    expect(
      isBodyweightLift(const [Equipment.pullUpBar, Equipment.dumbbell]),
      isFalse,
    );
  });

  test('a bodyweight lift reads "bodyweight × reps"', () {
    expect(
      SessionExerciseCard.recommendationLabel(
        rec(null),
        equipment: const [Equipment.pullUpBar],
      ),
      'bodyweight × 3–6',
    );
    expect(
      SessionExerciseCard.recommendationLabel(rec(null)),
      'bodyweight × 3–6',
    );
  });
}

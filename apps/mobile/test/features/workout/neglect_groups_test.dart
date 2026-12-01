import 'package:fitos/features/exercise/domain/entities/exercise.dart';
import 'package:fitos/features/workout/domain/entities/workout.dart';
import 'package:fitos/features/workout/presentation/screens/volume_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// Beta 6.7.1: the left-behind muscles read as a few grouped lines, in good
/// English ("Not trained yet: …", never "Quads has not been trained").
void main() {
  test('groups by gap: never trained first, then the longest gap', () {
    final g = neglectGroups(const [
      NeglectedMuscle(muscle: MuscleGroup.chest, daysSince: 22),
      NeglectedMuscle(muscle: MuscleGroup.back, daysSince: null),
      NeglectedMuscle(muscle: MuscleGroup.quads, daysSince: null),
      NeglectedMuscle(muscle: MuscleGroup.shoulders, daysSince: 22),
      NeglectedMuscle(muscle: MuscleGroup.calves, daysSince: null),
      NeglectedMuscle(muscle: MuscleGroup.triceps, daysSince: 9),
    ]);
    expect(g.map((x) => x.key), ['never', '22', '9']);
    expect(g[0].text, 'Not trained yet: Back, Quads and Calves.');
    expect(g[1].text, '22 days since a working set: Chest and Shoulders.');
    expect(g[2].text, '9 days since a working set: Triceps.');
  });

  test('nothing left behind, no lines', () {
    expect(neglectGroups(const []), isEmpty);
  });
}

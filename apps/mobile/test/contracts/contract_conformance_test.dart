import 'dart:convert';
import 'dart:io';

import 'package:fitos/features/community/data/community_api.dart';
import 'package:fitos/features/water/data/water_api.dart';
import 'package:fitos/features/water/domain/water.dart';
import 'package:fitos/features/community/domain/community.dart';
import 'package:fitos/features/premium/data/premium_api.dart';
import 'package:fitos/features/premium/domain/avatars.dart';
import 'package:fitos/features/premium/domain/streak_rewards.dart';
import 'package:fitos/features/premium/domain/premium.dart';
import '../support/fake_premium_api.dart';
import 'package:fitos/core/config/app_config.dart';
import 'package:fitos/features/feedback/data/feedback_api.dart';
import 'package:fitos/features/ai/data/ai_api.dart';
import 'package:fitos/features/ai/domain/entities/ai.dart';
import 'package:fitos/features/ai/domain/entities/ai_draft.dart';
import 'package:fitos/features/ai/domain/entities/food_guide.dart';
import 'package:fitos/features/auth/domain/entities/user_profile.dart';
import 'package:fitos/features/exercise/domain/entities/exercise.dart';
import 'package:fitos/features/mess/domain/mess.dart';
import 'package:fitos/features/mess/domain/recommendation.dart';
import 'package:fitos/features/notifications/data/notifications_api.dart';
import 'package:fitos/features/notifications/domain/notifications.dart';
import 'package:fitos/features/privacy/data/privacy_api.dart';
import 'package:fitos/features/privacy/domain/privacy.dart';
import 'package:fitos/features/mess/presentation/widgets/recommend_words.dart';
import 'package:fitos/features/nutrition/domain/entities/food.dart';
import 'package:fitos/features/nutrition/domain/entities/food_log.dart';
import 'package:fitos/features/onboarding/domain/entities/onboarding.dart';
import 'package:fitos/features/profile/domain/entities/profile.dart';
import 'package:fitos/features/profile/data/profile_repository.dart'
    show PersonalDetailsChange;
import 'package:fitos/features/profile/domain/entities/vocabulary.dart';
import 'package:fitos/features/progress/domain/progress.dart';
import 'package:fitos/features/recovery/domain/recovery.dart';
import 'package:fitos/features/today/domain/today.dart';
import 'package:fitos/features/today/presentation/today_words.dart';
import 'package:fitos/features/training/domain/entities/program.dart';
import 'package:fitos/features/workout/data/workout_api.dart';
import 'package:fitos/features/workout/domain/entities/workout.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/ai_drafts.dart';
import '../support/fake_auth_repository.dart';
import '../support/fake_notifications.dart';
import '../support/fake_exercise_repository.dart';
import '../support/fake_food_repository.dart';
import '../support/fake_mess_api.dart';
import '../support/fake_training_repository.dart';
import '../support/fake_onboarding_repository.dart';
import '../support/fake_today_api.dart';
import '../support/fake_workout_api.dart';

/// ADR-004: the Dart DTOs are hand-written, so this test is what stops them
/// drifting from `@fitos/contracts`. It reads the OpenAPI document the API
/// exports from the Zod schemas and checks, for every shape the client
/// speaks:
///
///   * each closed vocabulary here has exactly the server's members, in the
///     server's wire spelling;
///   * each response DTO serialises to exactly the property set the server
///     documents (no field the client cannot receive, none it would drop);
///   * each request DTO sends exactly the properties the server accepts.
///
/// A contract change that is not mirrored here fails ci-mobile.
void main() {
  late Map<String, dynamic> doc;

  setUpAll(() {
    // apps/mobile → repo root. `flutter test` runs from the package dir.
    final file = File('../../packages/contracts/openapi.json');
    expect(
      file.existsSync(),
      isTrue,
      reason: 'run `pnpm --filter @fitos/api openapi:export` first',
    );
    doc = _foldNullable(jsonDecode(file.readAsStringSync()))
        as Map<String, dynamic>;
  });

  Map<String, dynamic> schemaOf(
    String path,
    String method, {
    bool request = false,
  }) {
    final paths = doc['paths'] as Map<String, dynamic>;
    final op =
        (paths[path] as Map<String, dynamic>)[method] as Map<String, dynamic>;
    final holder = request
        ? op['requestBody'] as Map<String, dynamic>
        : ((op['responses'] as Map<String, dynamic>)['200']
            as Map<String, dynamic>);
    final content = holder['content'] as Map<String, dynamic>;
    final json = content['application/json'] as Map<String, dynamic>;
    return json['schema'] as Map<String, dynamic>;
  }

  Map<String, dynamic> properties(Map<String, dynamic> schema) =>
      schema['properties'] as Map<String, dynamic>;

  List<String> enumOf(Map<String, dynamic> schema) {
    final items = schema['items'];
    final source = items is Map<String, dynamic> ? items : schema;
    return (source['enum'] as List<dynamic>).cast<String>();
  }

  Set<String> keysOf(Map<String, dynamic> schema) =>
      properties(schema).keys.toSet();

  group('vocabularies match the server enums', () {
    late Map<String, dynamic> profile;
    late Map<String, dynamic> diet;
    late Map<String, dynamic> prefs;
    late Map<String, dynamic> state;

    setUpAll(() {
      profile = properties(schemaOf('/user/profile', 'get'));
      diet = properties(schemaOf('/user/diet-preferences', 'get'));
      prefs = properties(schemaOf('/user/preferences', 'get'));
      state = properties(schemaOf('/onboarding/state', 'get'));
    });

    void same<T extends Enum>(
      String what,
      List<T> values,
      String Function(T) wire,
      List<String> server,
    ) {
      expect(values.map(wire).toList(), server, reason: what);
    }

    test('GoalType', () {
      final goal = properties(schemaOf('/user/goal', 'get'))['goal']
          as Map<String, dynamic>;
      same(
        'goalType',
        GoalType.values,
        (g) => g.wire,
        enumOf(properties(goal)['goalType'] as Map<String, dynamic>),
      );
    });

    test('Sex, ExperienceLevel, ActivityLevel, TrainingLocation, Equipment',
        () {
      same(
        'sex',
        Sex.values,
        (s) => s.wire,
        enumOf(profile['sex'] as Map<String, dynamic>),
      );
      same(
        'experienceLevel',
        ExperienceLevel.values,
        (e) => e.wire,
        enumOf(profile['experienceLevel'] as Map<String, dynamic>),
      );
      same(
        'activityLevel',
        ActivityLevel.values,
        (a) => a.wire,
        enumOf(profile['activityLevel'] as Map<String, dynamic>),
      );
      same(
        'trainingLocation',
        TrainingLocation.values,
        (t) => t.wire,
        enumOf(profile['trainingLocation'] as Map<String, dynamic>),
      );
      same(
        'equipment',
        Equipment.values,
        (e) => e.wire,
        enumOf(profile['equipment'] as Map<String, dynamic>),
      );
    });

    test('DietType, Allergen, AllergySeverity, BudgetTier', () {
      same(
        'dietType',
        DietType.values,
        (d) => d.wire,
        enumOf(diet['dietType'] as Map<String, dynamic>),
      );
      final allergy = (diet['allergies'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      same(
        'allergen',
        Allergen.values,
        (a) => a.wire,
        enumOf(properties(allergy)['allergen'] as Map<String, dynamic>),
      );
      same(
        'severity',
        AllergySeverity.values,
        (s) => s.wire,
        enumOf(properties(allergy)['severity'] as Map<String, dynamic>),
      );
      same(
        'budgetTier',
        BudgetTier.values,
        (b) => b.wire,
        enumOf(diet['budgetTier'] as Map<String, dynamic>),
      );
    });

    test('Units', () {
      same(
        'units',
        Units.values,
        (u) => u.wire,
        enumOf(prefs['units'] as Map<String, dynamic>),
      );
    });

    test('OnboardingStage: stage includes complete, steps do not', () {
      same(
        'stage',
        OnboardingStage.values,
        (s) => s.wire,
        enumOf(state['stage'] as Map<String, dynamic>),
      );
      same(
        'answered',
        OnboardingStage.steps,
        (s) => s.wire,
        enumOf(state['answered'] as Map<String, dynamic>),
      );
      same(
        'missing',
        OnboardingStage.steps,
        (s) => s.wire,
        enumOf(state['missing'] as Map<String, dynamic>),
      );
    });

    test('ConsentType and the answer discriminator', () {
      final variants =
          (schemaOf('/onboarding/answer', 'post', request: true)['anyOf']
                  as List<dynamic>)
              .cast<Map<String, dynamic>>();
      final steps = variants
          .map((v) => enumOf(properties(v)['step'] as Map<String, dynamic>))
          .map((e) => e.single)
          .toSet();
      expect(steps, OnboardingStage.steps.map((s) => s.wire).toSet());

      final about = variants.firstWhere(
        (v) =>
            enumOf(properties(v)['step'] as Map<String, dynamic>).single ==
            'about',
      );
      final consent = properties(about)['consent'] as Map<String, dynamic>;
      same(
        'consent.types',
        ConsentType.values,
        (c) => c.wire,
        enumOf(properties(consent)['types'] as Map<String, dynamic>),
      );
    });
  });

  group('response DTOs carry exactly the documented properties', () {
    test('UserProfile (auth session user)', () {
      final session = properties(schemaOf('/auth/session', 'post'));
      final user = session['user'] as Map<String, dynamic>;
      expect(testProfile.toJson().keys.toSet(), keysOf(user));
    });

    test('UserProfileDetail', () {
      expect(
        freshProfile.toJson().keys.toSet(),
        keysOf(schemaOf('/user/profile', 'get')),
      );
      final mess = properties(schemaOf('/user/profile', 'get'))['mess']
          as Map<String, dynamic>;
      const ref = MessRef(providerId: 'p', hostelId: 'h', messId: 'm');
      expect(ref.toJson().keys.toSet(), keysOf(mess));
    });

    test('GoalResponse, Goal, NutritionTargets', () {
      final goalResponse = schemaOf('/user/goal', 'get');
      final response =
          GoalResponse(goal: personaCGoal, targets: personaCTargets);
      expect(response.toJson().keys.toSet(), keysOf(goalResponse));
      expect(
        personaCGoal.toJson().keys.toSet(),
        keysOf(properties(goalResponse)['goal'] as Map<String, dynamic>),
      );
      expect(
        personaCTargets.toJson().keys.toSet(),
        keysOf(properties(goalResponse)['targets'] as Map<String, dynamic>),
      );
    });

    test('DietPreferences and Allergy', () {
      final diet = schemaOf('/user/diet-preferences', 'get');
      const value = DietPreferences(
        dietType: DietType.vegetarian,
        allergies: [
          Allergy(allergen: Allergen.milk, severity: AllergySeverity.mild),
        ],
        excludedDishIds: [],
        budgetTier: null,
      );
      expect(value.toJson().keys.toSet(), keysOf(diet));
      final allergy = (properties(diet)['allergies']
          as Map<String, dynamic>)['items'] as Map<String, dynamic>;
      expect(value.allergies.single.toJson().keys.toSet(), keysOf(allergy));
    });

    test('OnboardingState', () {
      expect(
        freshState.toJson().keys.toSet(),
        keysOf(schemaOf('/onboarding/state', 'get')),
      );
      expect(
        freshState.toJson().keys.toSet(),
        keysOf(schemaOf('/onboarding/answer', 'post')),
        reason: 'answer returns the same state shape',
      );
    });

    test('OnboardingCompleteResponse', () {
      final complete = OnboardingCompleteResponse(
        profile: freshProfile,
        goal: personaCGoal,
        targets: personaCTargets,
      );
      expect(
        complete.toJson().keys.toSet(),
        keysOf(schemaOf('/onboarding/complete', 'post')),
      );
    });
  });

  group('request DTOs send exactly the accepted properties', () {
    test('PutGoalRequest', () {
      const body = PutGoalRequest(goalType: GoalType.general);
      expect(
        body.toJson().keys.toSet(),
        keysOf(schemaOf('/user/goal', 'put', request: true)),
      );
    });

    test('every OnboardingAnswer variant', () {
      final variants =
          (schemaOf('/onboarding/answer', 'post', request: true)['anyOf']
                  as List<dynamic>)
              .cast<Map<String, dynamic>>();
      Map<String, dynamic> variant(String step) => variants.firstWhere(
            (v) =>
                enumOf(properties(v)['step'] as Map<String, dynamic>).single ==
                step,
          );

      const answers = <OnboardingAnswer>[
        OnboardingAnswer.goal(goalType: GoalType.fatLoss),
        OnboardingAnswer.about(
          displayName: 'Persona',
          sex: Sex.female,
          birthDate: '2005-03-14',
          heightCm: 160,
          weightKg: 58,
          consent: ConsentGrant(
            policyVersion: '2026-09-21',
            types: ConsentType.values,
          ),
        ),
        OnboardingAnswer.experience(
          experienceLevel: ExperienceLevel.beginner,
          trainingDaysPerWeek: 3,
          activityLevel: ActivityLevel.light,
        ),
        OnboardingAnswer.training(
          trainingLocation: TrainingLocation.campusGym,
          equipment: [Equipment.barbell],
        ),
        OnboardingAnswer.food(dietType: DietType.eggetarian, allergies: []),
        OnboardingAnswer.vit(isVitStudent: false, mess: null),
      ];
      for (final answer in answers) {
        final json = answer.toJson();
        final step = json['step'] as String;
        expect(json.keys.toSet(), keysOf(variant(step)), reason: step);
      }

      final consent =
          properties(variant('about'))['consent'] as Map<String, dynamic>;
      const grant = ConsentGrant(policyVersion: 'v', types: ConsentType.values);
      expect(grant.toJson().keys.toSet(), keysOf(consent));
    });
  });

  group('exercise library (Phase 3)', () {
    late Map<String, dynamic> detail;
    late List<Map<String, dynamic>> params;

    setUpAll(() {
      detail = properties(schemaOf('/exercises/{id}', 'get'));
      final op = ((doc['paths'] as Map<String, dynamic>)['/exercises']
          as Map<String, dynamic>)['get'] as Map<String, dynamic>;
      params = (op['parameters'] as List<dynamic>).cast<Map<String, dynamic>>();
    });

    Map<String, dynamic> param(String name) =>
        params.firstWhere((p) => p['name'] == name)['schema']
            as Map<String, dynamic>;

    test(
        'MuscleGroup, MovementPattern, Difficulty, MuscleRole, AlternativeReason, BodyPart',
        () {
      expect(
        MuscleGroup.values.map((m) => m.wire).toList(),
        enumOf(detail['primaryMuscles'] as Map<String, dynamic>),
      );
      expect(
        MovementPattern.values.map((p) => p.wire).toList(),
        enumOf(detail['movementPattern'] as Map<String, dynamic>),
      );
      expect(
        Difficulty.values.map((d) => d.wire).toList(),
        enumOf(detail['difficulty'] as Map<String, dynamic>),
      );
      final muscle = (detail['muscles'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      expect(
        MuscleRole.values.map((r) => r.wire).toList(),
        enumOf(properties(muscle)['role'] as Map<String, dynamic>),
      );
      final alt = (detail['alternatives'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      expect(
        AlternativeReason.values.map((r) => r.wire).toList(),
        enumOf(properties(alt)['reason'] as Map<String, dynamic>),
      );
      expect(
        BodyPart.values.map((b) => b.wire).toList(),
        enumOf(detail['contraindications'] as Map<String, dynamic>),
      );
    });

    test('ExerciseSummary, ExerciseDetail, ExerciseListResponse shapes', () {
      final list = schemaOf('/exercises', 'get');
      const page = ExerciseListResponse(
        items: [squat],
        total: 1,
        limit: 200,
        offset: 0,
      );
      expect(page.toJson().keys.toSet(), keysOf(list));
      final item = (properties(list)['items'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      expect(squat.toJson().keys.toSet(), keysOf(item));
      expect(
        squatDetail.toJson().keys.toSet(),
        keysOf(schemaOf('/exercises/{id}', 'get')),
      );
      final muscle = (detail['muscles'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      expect(squatDetail.muscles.first.toJson().keys.toSet(), keysOf(muscle));
      final alt = (detail['alternatives'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      expect(squatDetail.alternatives.first.toJson().keys.toSet(), keysOf(alt));
    });

    test('ExerciseQuery sends exactly the documented query parameters', () {
      final documented = params.map((p) => p['name'] as String).toSet();
      const full = ExerciseQuery(
        q: 'x',
        equipment: {Equipment.barbell},
        muscle: MuscleGroup.chest,
        pattern: MovementPattern.squat,
      );
      expect(full.toQueryParameters().keys.toSet(), documented);
      // Equipment is the enum list, sent comma-separated; limit within bounds.
      expect(
        enumOf(param('equipment')),
        Equipment.values.map((e) => e.wire).toList(),
      );
      expect(
        const ExerciseQuery().limit,
        lessThanOrEqualTo(param('limit')['maximum'] as int),
      );
    });
  });

  group('training programme (Phase 4)', () {
    late Map<String, dynamic> program;

    setUpAll(() {
      program = schemaOf('/training/program', 'get');
    });

    test('SplitType, ProgramSource, ShortfallReason', () {
      final props = properties(program);
      expect(
        SplitType.values.map((s) => s.wire).toList(),
        enumOf(props['splitType'] as Map<String, dynamic>),
      );
      expect(
        ProgramSource.values.map((s) => s.wire).toList(),
        enumOf(props['source'] as Map<String, dynamic>),
      );
      final shortfall = (props['shortfalls'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      expect(
        ShortfallReason.values.map((r) => r.wire).toList(),
        enumOf(properties(shortfall)['reason'] as Map<String, dynamic>),
      );
    });

    test('PlannedSet shape and the day/program day-of-week bounds', () {
      final day = (properties(program)['days'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      final px = (properties(day)['exercises'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      final set = (properties(px)['sets'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      expect(plannedSquat.sets.first.toJson().keys.toSet(), keysOf(set));
    });

    test('templates: list item, preview day and preview exercise shapes', () {
      final list = schemaOf('/training/templates', 'get');
      final item = (properties(list)['items'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      expect(pplTemplate.toJson().keys.toSet(), keysOf(item));
      final tday = (properties(item)['days'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      expect(pplTemplate.days.first.toJson().keys.toSet(), keysOf(tday));
      expect(
        TemplateLevel.values.map((l) => l.wire).toList(),
        enumOf(properties(item)['level'] as Map<String, dynamic>),
      );

      final preview = schemaOf('/training/templates/{slug}', 'get');
      expect(pplPreview.toJson().keys.toSet(), keysOf(preview));
      final pday = (properties(preview)['days']
          as Map<String, dynamic>)['items'] as Map<String, dynamic>;
      expect(pplPreview.days.first.toJson().keys.toSet(), keysOf(pday));
      final pex = (properties(pday)['exercises']
          as Map<String, dynamic>)['items'] as Map<String, dynamic>;
      expect(
        pplPreview.days.first.exercises.first.toJson().keys.toSet(),
        keysOf(pex),
      );
      expect(
        Program.fromJson(
          jsonDecode(jsonEncode(generatedProgram.toJson()))
              as Map<String, dynamic>,
        ).source,
        ProgramSource.generated,
      );
    });

    test('Program, ProgramDay, PlannedExercise, VolumeShortfall shapes', () {
      expect(generatedProgram.toJson().keys.toSet(), keysOf(program));
      final day = (properties(program)['days'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      expect(generatedProgram.days.first.toJson().keys.toSet(), keysOf(day));
      final px = (properties(day)['exercises'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      expect(plannedSquat.toJson().keys.toSet(), keysOf(px));
      final shortfall = (properties(program)['shortfalls']
          as Map<String, dynamic>)['items'] as Map<String, dynamic>;
      expect(
        generatedProgram.shortfalls.first.toJson().keys.toSet(),
        keysOf(shortfall),
      );
      // Every day and exercise the server can send parses back.
      expect(
        Program.fromJson(
          jsonDecode(jsonEncode(generatedProgram.toJson()))
              as Map<String, dynamic>,
        ),
        generatedProgram,
      );
    });

    test('request bodies send exactly the accepted properties', () {
      // generate: the body is optional; when sent, only the two overrides.
      final gen = schemaOf('/training/program/generate', 'post', request: true);
      // zod 3 wrote the optional body as anyOf [nothing, the object];
      // zod 4 writes the object alone.
      final variant = gen['anyOf'] is List
          ? (gen['anyOf'] as List<dynamic>)
              .cast<Map<String, dynamic>>()
              .firstWhere((v) => v.containsKey('properties'))
          : gen;
      const full = GenerateProgramRequest(
        daysPerWeek: 3,
        preferredSessionMinutes: 45,
        emphasis: [MuscleGroup.chest],
      );
      expect(withoutNulls(full.toJson()).keys.toSet(), keysOf(variant));
      expect(
        enumOf(
          (properties(variant)['emphasis'] as Map<String, dynamic>)['items']
              as Map<String, dynamic>,
        ),
        MuscleGroup.values.map((m) => m.wire).toList(),
      );
      expect(withoutNulls(const GenerateProgramRequest().toJson()), isEmpty);

      // put: name + days; each day; each exercise (incrementKg optional).
      final put = schemaOf('/training/program', 'put', request: true);
      const exercise = CustomExercise(
        exerciseId: 'x',
        setCount: 3,
        repMin: 6,
        repMax: 12,
        targetRir: 2,
        incrementKg: 2.5,
        startingWeightKg: 40,
        sets: [
          CustomSet(repsMin: 10, repsMax: 10, weightKg: 40, rir: 2),
          CustomSet(repsMin: 10, repsMax: 10, weightKg: 40, rir: 2),
          CustomSet(repsMin: 8, repsMax: 8, weightKg: 42.5, rir: 1),
        ],
      );
      const body = PutProgramRequest(
        name: 'n',
        days: [
          CustomDay(dayOfWeek: 1, sessionName: 'A', exercises: [exercise]),
        ],
      );
      expect(body.toJson().keys.toSet(), keysOf(put));
      final day = (properties(put)['days'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      expect(body.days.first.toJson().keys.toSet(), keysOf(day));
      final px = (properties(day)['exercises'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      expect(exercise.toJson().keys.toSet(), keysOf(px));
      expect(
        (px['required'] as List<dynamic>).cast<String>().toSet(),
        {'exerciseId', 'setCount', 'repMin', 'repMax', 'targetRir'},
        reason: 'increment, starting weight and per-set targets are optional',
      );
      final customSet = (properties(px)['sets']
          as Map<String, dynamic>)['items'] as Map<String, dynamic>;
      expect(exercise.sets!.first.toJson().keys.toSet(), keysOf(customSet));

      // patch: both optional; at least one sent.
      final patch = schemaOf(
        '/training/program/days/{id}',
        'patch',
        request: true,
      );
      const patchBody = PatchProgramDayRequest(
        sessionName: 's',
        focus: [MuscleGroup.chest],
        exercises: [exercise],
      );
      expect(withoutNulls(patchBody.toJson()).keys.toSet(), keysOf(patch));
      // rename
      final rename = schemaOf('/training/program', 'patch', request: true);
      expect(keysOf(rename), {'name'});
    });
  });

  group('workout logging (Phase 5)', () {
    late Map<String, dynamic> session;
    late Map<String, dynamic> sessionExercise;

    Map<String, dynamic> items(Map<String, dynamic> schema, String key) =>
        (properties(schema)[key] as Map<String, dynamic>)['items']
            as Map<String, dynamic>;

    setUpAll(() {
      session = schemaOf('/training/sessions', 'post');
      sessionExercise = items(session, 'exercises');
    });

    const sampleSet = SetLog(
      id: '00000000-0000-4000-8000-000000000001',
      clientSetId: '00000000-0000-4000-8000-000000000002',
      setIndex: 1,
      setType: SetType.working,
      weightKg: 60,
      reps: 10,
      rir: 2,
      isPr: false,
      loggedAt: '2026-09-21T10:00:00.000Z',
      plannedSetId: null,
    );
    const sampleExercise = SessionExercise(
      id: '00000000-0000-4000-8000-000000000003',
      clientExerciseId: '00000000-0000-4000-8000-000000000004',
      exerciseId: '11111111-1111-4111-8111-111111111111',
      slug: 'barbell-back-squat',
      name: 'Barbell Back Squat',
      movementPattern: MovementPattern.squat,
      equipment: [Equipment.barbell],
      difficulty: Difficulty.intermediate,
      primaryMuscles: [MuscleGroup.quads],
      secondaryMuscles: [MuscleGroup.hamstrings],
      incrementKg: 5,
      orderIndex: 0,
      supersetGroup: null,
      plannedExerciseId: null,
      targets: [
        PlannedSet(
          setIndex: 1,
          repsMin: 6,
          repsMax: 12,
          weightKg: null,
          rir: 1,
        ),
      ],
      prefill: [
        SetPrefill(
          setIndex: 1,
          reps: 12,
          weightKg: null,
          rir: 1,
          weightSource: 'none',
        ),
      ],
      lastPerformance: LastPerformance(
        sessionId: '00000000-0000-4000-8000-000000000005',
        completedAt: '2026-09-14T10:00:00.000Z',
        sets: [LastSet(setIndex: 1, weightKg: 60, reps: 10, rir: 2)],
      ),
      sets: [sampleSet],
    );
    const sampleSummary = SessionSummary(
      durationSeconds: 3300,
      totalSets: 1,
      workingSets: 1,
      tonnageKg: 600,
      hardSetsByMuscle: {'quads': 1},
      exercisesCompleted: 1,
      exercisesSkipped: 0,
      prs: [
        PersonalRecord(
          prType: PrType.weight,
          exerciseId: '11111111-1111-4111-8111-111111111111',
          exerciseName: 'Barbell Back Squat',
          value: 60,
          previous: 55,
          setLogId: '00000000-0000-4000-8000-000000000001',
          reason: 'r',
        ),
      ],
    );
    const sampleSession = WorkoutSession(
      id: '00000000-0000-4000-8000-000000000006',
      clientSessionId: '00000000-0000-4000-8000-000000000007',
      status: SessionStatus.completed,
      programId: null,
      programDayId: null,
      name: 'Legs',
      startedAt: '2026-09-21T10:00:00.000Z',
      completedAt: '2026-09-21T10:55:00.000Z',
      durationSeconds: 3300,
      notes: null,
      exercises: [sampleExercise],
      summary: sampleSummary,
    );

    test('SetType, SessionStatus, PrType', () {
      expect(
        SessionStatus.values.map((s) => s.wire).toList(),
        enumOf(properties(session)['status'] as Map<String, dynamic>),
      );
      final set = items(sessionExercise, 'sets');
      expect(
        SetType.values.map((s) => s.wire).toList(),
        enumOf(properties(set)['setType'] as Map<String, dynamic>),
      );
      final summary = properties(session)['summary'] as Map<String, dynamic>;
      final pr = items(summary, 'prs');
      expect(
        PrType.values.map((p) => p.wire).toList(),
        enumOf(properties(pr)['prType'] as Map<String, dynamic>),
      );
    });

    test(
        'session, exercise, set, last performance, prefill, summary and record shapes',
        () {
      expect(sampleSession.toJson().keys.toSet(), keysOf(session));
      // Beta 3.6: extraRows is the phone's own (rows added or removed in
      // this workout); the server never sends or reads it.
      expect(
        sampleExercise.toJson().keys.toSet().difference({'extraRows'}),
        keysOf(sessionExercise),
      );
      expect(
        SessionExercise.fromJson(
          (jsonDecode(jsonEncode(sampleExercise.toJson()))
              as Map<String, dynamic>)
            ..remove('extraRows'),
        ).extraRows,
        0,
      );
      expect(
        sampleSet.toJson().keys.toSet(),
        keysOf(items(sessionExercise, 'sets')),
      );
      final last = properties(sessionExercise)['lastPerformance']
          as Map<String, dynamic>;
      expect(
        sampleExercise.lastPerformance!.toJson().keys.toSet(),
        keysOf(last),
      );
      expect(
        sampleExercise.lastPerformance!.sets.first.toJson().keys.toSet(),
        keysOf(items(last, 'sets')),
      );
      expect(
        sampleExercise.prefill.first.toJson().keys.toSet(),
        keysOf(items(sessionExercise, 'prefill')),
      );
      final summary = properties(session)['summary'] as Map<String, dynamic>;
      expect(sampleSummary.toJson().keys.toSet(), keysOf(summary));
      expect(
        sampleSummary.prs.first.toJson().keys.toSet(),
        keysOf(items(summary, 'prs')),
      );
    });

    test('today and today-exercise shapes', () {
      final today = schemaOf('/training/today', 'get');
      final fake = FakeWorkoutApi().todayResponse;
      expect(fake.toJson().keys.toSet(), keysOf(today));
      expect(
        fake.exercises.first.toJson().keys.toSet(),
        keysOf(items(today, 'exercises')),
      );
    });

    test('history list and item shapes', () {
      final list = schemaOf('/training/sessions', 'get');
      const item = SessionListItem(
        id: 'x',
        status: SessionStatus.completed,
        name: 'Legs',
        startedAt: 's',
        completedAt: null,
        durationSeconds: null,
        exerciseCount: 1,
        workingSets: 1,
        tonnageKg: 1,
        prCount: 0,
      );
      expect(
        const SessionListResponse(items: [item], nextBefore: null)
            .toJson()
            .keys
            .toSet(),
        keysOf(list),
      );
      expect(item.toJson().keys.toSet(), keysOf(items(list, 'items')));
    });

    test(
        'Phase 6.6 Gate 7: one weekday convention — ISO 1..7 in the API and in Dart; the start names its day by id, and the ad-hoc resend omits it',
        () {
      // The API's dayOfWeek (programme days, /today?dayOfWeek) is ISO 1..7
      // on a weekday programme; beta 6.1 (F2): a cycle's place, up to 14.
      final days = schemaOf('/training/program', 'get');
      final day = (properties(days)['days'] as Map<String, dynamic>)['items']
          as Map<String, dynamic>;
      final dow = properties(day)['dayOfWeek'] as Map<String, dynamic>;
      expect(dow['minimum'], 1);
      expect(dow['maximum'], 14);
      expect(programDayLabel(3, cycle: false), 'Wednesday');
      expect(programDayLabel(9, cycle: false), 'Day 9');
      // Dart's DateTime.weekday is the same ISO numbering: the S24's week.
      expect(
        [for (var d = 21; d <= 27; d++) DateTime(2026, 9, d).weekday],
        [1, 2, 3, 4, 5, 6, 7],
      );
      expect(DateTime(2026, 9, 23).weekday, 3, reason: 'Wednesday');
      // The start body identifies the day by id — no weekday at all.
      final start = schemaOf('/training/sessions', 'post', request: true);
      expect(keysOf(start), isNot(contains('dayOfWeek')));
      expect(keysOf(start), contains('programDayId'));
      expect(
        DioWorkoutApi.startJson(
          const StartSessionRequest(clientSessionId: 'c', startedAt: 's'),
        ).keys,
        isNot(contains('programDayId')),
        reason: 'the ad-hoc resend must omit it, not send null',
      );
    });

    test('request bodies send exactly the accepted properties', () {
      final start = schemaOf('/training/sessions', 'post', request: true);
      final startBody = DioWorkoutApi.startJson(
        const StartSessionRequest(
          clientSessionId: 'c',
          programDayId: 'd',
          startedAt: 's',
          exercises: [
            SeededExercise(
              clientExerciseId: 'e',
              exerciseId: 'x',
              plannedExerciseId: 'p',
              orderIndex: 0,
            ),
          ],
        ),
      );
      expect(startBody.keys.toSet(), keysOf(start));
      expect(
        (startBody['exercises'] as List<Map<String, dynamic>>)
            .first
            .keys
            .toSet(),
        keysOf(items(start, 'exercises')),
      );

      final log =
          schemaOf('/training/sessions/{id}/sets', 'post', request: true);
      expect(keysOf(log), {'sets', 'merge'});
      final setBody = DioWorkoutApi.setJson(
        const LogSetInput(
          clientSetId: 'c',
          clientExerciseId: 'e',
          setIndex: 1,
          setType: SetType.working,
          weightKg: 60,
          reps: 10,
          rir: 2,
          loggedAt: 't',
          plannedSetId: 'p',
        ),
      );
      // The server takes sessionExerciseId OR clientExerciseId; the client always sends the client id.
      expect(keysOf(items(log, 'sets')).containsAll(setBody.keys), isTrue);
      expect(setBody.keys, isNot(contains('sessionExerciseId')));

      final patchSet = schemaOf(
        '/training/sessions/{id}/sets/{setId}',
        'patch',
        request: true,
      );
      final patchBody = DioWorkoutApi.patchSetJson(
        const PatchSetRequest(
          setType: SetType.drop,
          weightKg: 1,
          reps: 1,
          rir: 1,
        ),
      );
      expect(patchBody.keys.toSet(), keysOf(patchSet));
      expect(
        DioWorkoutApi.patchSetJson(
          const PatchSetRequest(weightCleared: true),
        ),
        {'weightKg': null},
      );

      final add =
          schemaOf('/training/sessions/{id}/exercises', 'post', request: true);
      expect(
        withoutNulls(
          const AddSessionExerciseRequest(
            clientExerciseId: 'c',
            exerciseId: 'x',
            plannedExerciseId: 'p',
            orderIndex: 0,
            supersetGroup: 1,
          ).toJson(),
        ).keys.toSet(),
        keysOf(add),
      );
      final patchEx = schemaOf(
        '/training/sessions/{id}/exercises/{exerciseId}',
        'patch',
        request: true,
      );
      expect(
        DioWorkoutApi.patchExerciseJson(
          const PatchSessionExerciseRequest(
            orderIndex: 0,
            supersetGroup: 1,
            exerciseId: 'x',
            removed: true,
          ),
        ).keys.toSet(),
        keysOf(patchEx),
      );
      final complete =
          schemaOf('/training/sessions/{id}/complete', 'post', request: true);
      expect(
        withoutNulls(
          const CompleteSessionRequest(completedAt: 't', notes: 'n').toJson(),
        ).keys.toSet(),
        keysOf(complete),
      );
    });

    test('a session round-trips through JSON', () {
      expect(
        WorkoutSession.fromJson(
          jsonDecode(jsonEncode(sampleSession.toJson()))
              as Map<String, dynamic>,
        ),
        sampleSession,
      );
    });
  });

  group('progression, volume and deload (Phase 6)', () {
    Map<String, dynamic> items(Map<String, dynamic> schema, String key) =>
        (properties(schema)[key] as Map<String, dynamic>)['items']
            as Map<String, dynamic>;
    Map<String, dynamic> nested(Map<String, dynamic> schema, String key) =>
        properties(schema)[key] as Map<String, dynamic>;

    const recommendation = ProgressionRecommendation(
      action: ProgressionAction.increaseLoad,
      weightKg: 65,
      repTarget: '6',
      targetRir: 1,
      reason: 'Every working set hit 12 reps at 1 RIR or better at 60 kg.',
      basis: 'calculated',
      sessionsConsidered: 1,
    );
    const priorBest = PriorBest(
      weightKg: 60,
      repsAtBestWeight: 12,
      estimated1rm: 84,
    );
    const substitution = Substitution(
      trigger: SubstitutionTrigger.equipment,
      alternative: SubstitutionAlternative(
        exerciseId: '33333333-3333-4333-8333-333333333333',
        slug: 'dumbbell-goblet-squat',
        name: 'Dumbbell Goblet Squat',
        equipment: [Equipment.dumbbell],
      ),
      reason: 'Needs a barbell, which is no longer in your kit.',
    );
    const deload = DeloadState(
      state: DeloadStatus.offered,
      trigger: DeloadTrigger.fatigue,
      reason: 'Fatigue on two lead lifts in the last seven days.',
      endsOn: null,
    );

    test('enums match the server', () {
      final session = schemaOf('/training/sessions', 'post');
      final exercise = items(session, 'exercises');
      final rec = nested(exercise, 'recommendation');
      expect(
        ProgressionAction.values.map((a) => a.wire).toList(),
        enumOf(nested(rec, 'action')),
      );
      expect(
        enumOf(nested(items(exercise, 'prefill'), 'weightSource')),
        contains('recommendation'),
      );
      final today = schemaOf('/training/today', 'get');
      final sub = nested(items(today, 'exercises'), 'substitution');
      expect(
        SubstitutionTrigger.values.map((t) => t.wire).toList(),
        enumOf(nested(sub, 'trigger')),
      );
      final dl = nested(today, 'deload');
      expect(
        DeloadStatus.values.map((t) => t.wire).toList(),
        enumOf(nested(dl, 'state')),
      );
      expect(
        DeloadTrigger.values.map((t) => t.wire).toList(),
        enumOf(nested(dl, 'trigger')),
      );
      final volume = schemaOf('/training/volume', 'get');
      final week = items(items(volume, 'weeks'), 'muscles');
      expect(
        LandmarkStatus.values.map((t) => t.wire).toList(),
        enumOf(nested(week, 'status')),
      );
    });

    test('recommendation, prior best, substitution and deload shapes', () {
      final session = schemaOf('/training/sessions', 'post');
      final exercise = items(session, 'exercises');
      expect(
        recommendation.toJson().keys.toSet(),
        keysOf(nested(exercise, 'recommendation')),
      );
      expect(
        priorBest.toJson().keys.toSet(),
        keysOf(nested(exercise, 'priorBest')),
      );
      final today = schemaOf('/training/today', 'get');
      final todayExercise = items(today, 'exercises');
      expect(
        substitution.toJson().keys.toSet(),
        keysOf(nested(todayExercise, 'substitution')),
      );
      expect(
        substitution.alternative!.toJson().keys.toSet(),
        keysOf(nested(nested(todayExercise, 'substitution'), 'alternative')),
      );
      expect(deload.toJson().keys.toSet(), keysOf(nested(today, 'deload')));
      expect(
        const NeglectedMuscle(muscle: MuscleGroup.calves, daysSince: 9)
            .toJson()
            .keys
            .toSet(),
        keysOf(items(today, 'neglected')),
      );
    });

    test('volume and progression-detail shapes', () {
      final volume = schemaOf('/training/volume', 'get');
      const muscleWeek = MuscleWeek(
        muscle: MuscleGroup.chest,
        hardSets: 12,
        tonnageKg: 4800,
        status: LandmarkStatus.mevToMav,
        landmarks:
            VolumeLandmarks(mv: 4, mev: 8, mavLow: 12, mavHigh: 20, mrv: 22),
        owned: true,
      );
      const response = VolumeResponse(
        weeks: [
          VolumeWeek(isoWeek: '2026-W39', muscles: [muscleWeek]),
        ],
        owned: [MuscleGroup.chest],
        neglected: [],
        mesocycleWeek: 2,
        deload: deload,
      );
      expect(response.toJson().keys.toSet(), keysOf(volume));
      final week = items(volume, 'weeks');
      expect(response.weeks.first.toJson().keys.toSet(), keysOf(week));
      expect(
        muscleWeek.toJson().keys.toSet(),
        keysOf(items(week, 'muscles')),
      );
      expect(
        muscleWeek.landmarks.toJson().keys.toSet(),
        keysOf(nested(items(week, 'muscles'), 'landmarks')),
      );

      final detailSchema =
          schemaOf('/training/progression/{exerciseId}', 'get');
      const detail = ProgressionDetail(
        exerciseId: '11111111-1111-4111-8111-111111111111',
        name: 'Barbell Back Squat',
        target: ProgressionTarget(
          repMin: 6,
          repMax: 12,
          targetRir: 1,
          sets: 3,
          incrementKg: 5,
        ),
        recommendation: recommendation,
        history: [
          ProgressionHistoryEntry(
            sessionId: '00000000-0000-4000-8000-000000000006',
            date: '2026-09-18',
            sets: [
              ProgressionHistorySet(
                setIndex: 1,
                weightKg: 60,
                reps: 12,
                rir: 1,
              ),
            ],
          ),
        ],
      );
      expect(detail.toJson().keys.toSet(), keysOf(detailSchema));
      expect(
        detail.target!.toJson().keys.toSet(),
        keysOf(nested(detailSchema, 'target')),
      );
      final history = items(detailSchema, 'history');
      expect(detail.history.first.toJson().keys.toSet(), keysOf(history));
      expect(
        detail.history.first.sets.first.toJson().keys.toSet(),
        keysOf(items(history, 'sets')),
      );
      // Deload accept/decline answer the deload state.
      expect(
        deload.toJson().keys.toSet(),
        keysOf(schemaOf('/training/deload/accept', 'post')),
      );
      expect(
        deload.toJson().keys.toSet(),
        keysOf(schemaOf('/training/deload/decline', 'post')),
      );
    });

    test('a Phase 5 cached "today" without the Phase 6 fields still parses',
        () {
      // Offline path: JSON cached before this build lacks the new keys.
      final fake = FakeWorkoutApi().todayResponse;
      // Through the wire first: freezed's toJson leaves nested objects.
      final old =
          (jsonDecode(jsonEncode(fake.toJson())) as Map<String, dynamic>)
            ..remove('mesocycleWeek')
            ..remove('deload')
            ..remove('neglected');
      for (final x in old['exercises'] as List<dynamic>) {
        (x as Map<String, dynamic>)
          ..remove('recommendation')
          ..remove('priorBest')
          ..remove('originalTargets')
          ..remove('substitution');
      }
      final parsed = TodayResponse.fromJson(
        jsonDecode(jsonEncode(old)) as Map<String, dynamic>,
      );
      expect(parsed.deload, DeloadState.none);
      expect(parsed.neglected, isEmpty);
      expect(parsed.exercises.first.recommendation, isNull);
      expect(parsed.exercises.first.priorBest, PriorBest.none);
    });

    test('Phase 6 DTOs round-trip through JSON', () {
      Object? wire(Object? v) => jsonDecode(jsonEncode(v));
      expect(
        ProgressionRecommendation.fromJson(
          wire(recommendation.toJson()) as Map<String, dynamic>,
        ),
        recommendation,
      );
      expect(
        Substitution.fromJson(
          wire(substitution.toJson()) as Map<String, dynamic>,
        ),
        substitution,
      );
      expect(
        DeloadState.fromJson(wire(deload.toJson()) as Map<String, dynamic>),
        deload,
      );
    });
  });

  test(
      'Personal details (Phase 6.6 Gate 7): the editor sends only keys PATCH /user/profile accepts, in its enum values',
      () {
    final patch = schemaOf('/user/profile', 'patch', request: true);
    const everything = PersonalDetailsChange(
      displayName: 'A',
      sex: Sex.male,
      heightCm: 170,
      weightKg: 70,
      activityLevel: ActivityLevel.moderate,
    );
    expect(keysOf(patch), containsAll(everything.toJson().keys));
    expect(
      Sex.values.map((v) => v.wire).toList(),
      enumOf(properties(patch)['sex'] as Map<String, dynamic>),
    );
    expect(
      ActivityLevel.values.map((v) => v.wire).toList(),
      enumOf(properties(patch)['activityLevel'] as Map<String, dynamic>),
    );
    // Targets are the server's: no target field is writable through PATCH.
    for (final k in [
      'kcal',
      'proteinG',
      'carbG',
      'fatG',
      'fiberG',
      'targets',
    ]) {
      expect(keysOf(patch), isNot(contains(k)));
    }
  });

  group('FITOS AI (Phase 6.6)', () {
    Map<String, dynamic> items(Map<String, dynamic> schema, String key) =>
        (properties(schema)[key] as Map<String, dynamic>)['items']
            as Map<String, dynamic>;

    test('status, chat request and chat response shapes; action and role enums',
        () {
      final status = schemaOf('/ai/status', 'get');
      expect(
        const AiStatus(
          configured: true,
          provider: 'gemini',
          model: 'm',
          excludes: ['health-connect'],
        ).toJson().keys.toSet(),
        keysOf(status),
      );
      final request = schemaOf('/ai/chat', 'post', request: true);
      final body = DioAiApi.chatJson(
        const AiChatRequest(
          message: 'hi',
          history: [AiChatMessage(role: AiRole.assistant, content: 'x')],
        ),
      );
      expect(body.keys.toSet(), keysOf(request));
      expect(
        (body['history'] as List<Map<String, dynamic>>).first.keys.toSet(),
        keysOf(items(request, 'history')),
      );
      expect(
        AiRole.values.map((r) => r.wire).toList(),
        enumOf(
          properties(items(request, 'history'))['role'] as Map<String, dynamic>,
        ),
      );
      final response = schemaOf('/ai/chat', 'post');
      const answer = AiChatResponse(
        text: 't',
        actions: [AiAction(type: AiActionType.openWorkout, label: 'l')],
        toolsUsed: ['get_today'],
        model: 'm',
      );
      expect(answer.toJson().keys.toSet(), keysOf(response));
      expect(
        answer.actions.first.toJson().keys.toSet(),
        keysOf(items(response, 'actions')),
      );
      expect(
        AiActionType.values.map((a) => a.wire).toList(),
        enumOf(
          properties(items(response, 'actions'))['type']
              as Map<String, dynamic>,
        ),
      );
      // Gate 5: the apply-program action carries the structured request,
      // whose shape is exactly the server's (no exercises, no sets).
      final actionProps = properties(items(response, 'actions'));
      const proposed = AiProgramRequest(
        daysPerWeek: 5,
        preferredSessionMinutes: 60,
        template: 'bodybuilding-5',
        emphasis: [MuscleGroup.chest],
      );
      expect(
        withoutNulls(proposed.toJson()).keys.toSet(),
        keysOf(actionProps['programRequest'] as Map<String, dynamic>),
      );
      expect(
        AiAction.fromJson(
          jsonDecode(
            jsonEncode(
              const AiAction(
                type: AiActionType.applyProgram,
                label: 'l',
                programRequest: proposed,
              ).toJson(),
            ),
          ) as Map<String, dynamic>,
        ).programRequest,
        proposed,
      );
      // Excludes name what the server never sees.
      expect(
        enumOf(properties(status)['excludes'] as Map<String, dynamic>),
        // Beta 5.4: today's food is shared; earlier days never are.
        ['health-connect', 'food-log', 'food-log-history'],
      );
    });
  });

  group('food library (Phase 7)', () {
    late Map<String, dynamic> search;
    late Map<String, dynamic> item;
    late Map<String, dynamic> nutrition;
    late Map<String, dynamic> created;
    late Map<String, dynamic> request;

    setUpAll(() {
      final paths = doc['paths'] as Map<String, dynamic>;
      final op = (paths['/nutrition/foods/search']
          as Map<String, dynamic>)['get'] as Map<String, dynamic>;
      final params = (op['parameters'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map((p) => p['name'])
          .toSet();
      expect(params, {'q', 'limit'});
      search = schemaOf('/nutrition/foods/search', 'get');
      item = properties(search)['items']['items'] as Map<String, dynamic>;
      nutrition =
          properties(item)['nutrition']['items'] as Map<String, dynamic>;
      created = schemaOf('/nutrition/foods', 'post');
      request = schemaOf('/nutrition/foods', 'post', request: true);
    });

    test('FoodSource, NutritionBasis, NutritionConfidence, FoodMatchKind', () {
      expect(
        FoodSource.values.map((v) => v.wire).toList(),
        enumOf(properties(item)['source'] as Map<String, dynamic>),
      );
      expect(
        NutritionBasis.values.map((v) => v.wire).toList(),
        enumOf(properties(nutrition)['basis'] as Map<String, dynamic>),
      );
      expect(
        NutritionConfidence.values.map((v) => v.wire).toList(),
        enumOf(properties(nutrition)['confidence'] as Map<String, dynamic>),
      );
      expect(
        FoodMatchKind.values.map((v) => v.wire).toList(),
        enumOf(properties(item)['match'] as Map<String, dynamic>),
      );
      expect(
        NutritionBasis.values.map((v) => v.wire).toList(),
        enumOf(properties(request)['basis'] as Map<String, dynamic>),
      );
    });

    test('Food, FoodNutrition, FoodSearchResult, FoodSearchResponse', () {
      expect(keysOf(search), {'items'});
      expect(
        const FoodSearchResponse(items: []).toJson().keys.toSet(),
        keysOf(search),
      );
      const hit = FoodSearchResult(food: honey, match: FoodMatchKind.exact);
      expect(hit.toJson().keys.toSet(), keysOf(item));
      expect(honey.toJson().keys.toSet(), keysOf(created));
      expect(honey.nutrition.first.toJson().keys.toSet(), keysOf(nutrition));
      // A created food is the same shape as a search hit, minus `match`.
      expect(keysOf(item).difference(keysOf(created)), {'match'});
    });

    test('CreateFoodRequest sends exactly the accepted properties', () {
      const full = CreateFoodRequest(
        clientFoodId: '0b1f6a8e-4d2c-4b8e-9d5f-1a2b3c4d5e6f',
        name: 'Protein bar',
        brand: 'Brand',
        basis: NutritionBasis.perServing,
        servingLabel: '1 bar',
        servingGrams: 60,
        kcal: 220,
        proteinG: 20,
        carbG: 22,
        fatG: 7,
        fibreG: 3,
        // Beta 3.2 (ADR-032): only sent when on.
        shareWithCommunity: true,
      );
      expect(full.toJson().keys.toSet(), keysOf(request));
      expect(request['additionalProperties'], isFalse);
      // A per-100 g label omits the serving label (the contract has it
      // optional, not nullable) and still sends only accepted keys.
      const per100 = CreateFoodRequest(
        clientFoodId: '0b1f6a8e-4d2c-4b8e-9d5f-1a2b3c4d5e6f',
        name: 'Oats',
        brand: null,
        basis: NutritionBasis.per100g,
        servingLabel: null,
        servingGrams: null,
        kcal: 389,
        proteinG: 13.2,
        carbG: 67.7,
        fatG: 7.6,
        fibreG: null,
      );
      expect(per100.toJson().containsKey('servingLabel'), isFalse);
      expect(keysOf(request).containsAll(per100.toJson().keys), isTrue);
      final required = (request['required'] as List<dynamic>).cast<String>();
      expect(per100.toJson().keys.toSet().containsAll(required), isTrue);
    });

    test('Food and search results round-trip through JSON', () {
      Object? wire(Object? v) => jsonDecode(jsonEncode(v));
      for (final food in [honey, dalTadka, lassi]) {
        expect(
          Food.fromJson(wire(food.toJson()) as Map<String, dynamic>),
          food,
        );
      }
      final hit = FoodSearchResult.fromJson(
        wire(
          const FoodSearchResult(food: dalTadka, match: FoodMatchKind.alias)
              .toJson(),
        ) as Map<String, dynamic>,
      );
      expect(hit.food, dalTadka);
      expect(hit.match, FoodMatchKind.alias);
    });
  });

  group('food logging (Phase 8)', () {
    late Map<String, dynamic> day;
    late Map<String, dynamic> totals;
    late Map<String, dynamic> log;
    late Map<String, dynamic> item;
    late Map<String, dynamic> remaining;
    late Map<String, dynamic> range;
    late List<Map<String, dynamic>> createVariants;
    late Map<String, dynamic> recent;
    late Map<String, dynamic> savedMeal;
    late List<Map<String, dynamic>> savedItemVariants;

    Map<String, dynamic> p(Map<String, dynamic> s, String k) =>
        properties(s)[k] as Map<String, dynamic>;

    setUpAll(() {
      day = schemaOf('/nutrition/today', 'get');
      totals = p(day, 'totals');
      log = p(day, 'logs')['items'] as Map<String, dynamic>;
      item = p(log, 'items')['items'] as Map<String, dynamic>;
      remaining = p(day, 'remaining');
      range = p(remaining, 'kcal');
      createVariants =
          (schemaOf('/nutrition/logs', 'post', request: true)['anyOf']
                  as List<dynamic>)
              .cast<Map<String, dynamic>>();
      recent = p(schemaOf('/nutrition/foods/recent', 'get'), 'items')['items']
          as Map<String, dynamic>;
      savedMeal = p(schemaOf('/nutrition/saved-meals', 'get'), 'items')['items']
          as Map<String, dynamic>;
      savedItemVariants = ((p(savedMeal, 'items')['items']
              as Map<String, dynamic>)['anyOf'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
    });

    const item0 = FoodLogItem(
      id: 'i',
      position: 0,
      foodId: null,
      foodName: 'Quick add',
      foodSource: FoodSource.user,
      basis: null,
      servingLabel: null,
      servingGrams: null,
      servings: 1,
      grams: null,
      kcalLow: 250,
      kcalHigh: 250,
      proteinLow: 10,
      proteinHigh: 10,
      carbLow: 30,
      carbHigh: 30,
      fatLow: 9,
      fatHigh: 9,
      fibreLow: null,
      fibreHigh: null,
      confidence: NutritionConfidence.medium,
    );
    const totals0 = NutritionTotals(
      kcalLow: 250,
      kcalHigh: 250,
      proteinLow: 10,
      proteinHigh: 10,
      carbLow: 30,
      carbHigh: 30,
      fatLow: 9,
      fatHigh: 9,
      fibreKnownLow: 0,
      fibreKnownHigh: 0,
      fibreUnknownItems: 1,
      itemCount: 1,
    );
    const log0 = FoodLog(
      id: 'l',
      clientLogId: 'c',
      loggedAt: '2026-09-24T07:30:00.000Z',
      localDate: '2026-09-24',
      mealSlot: MealSlot.lunch,
      entryMethod: EntryMethod.quickAdd,
      savedMealId: null,
      items: [item0],
      totals: totals0,
    );
    const range0 = RemainingRange(
      target: 2400,
      low: 2150,
      high: 2150,
      state: RemainingState.under,
    );
    const day0 = NutritionDay(
      date: '2026-09-24',
      today: '2026-09-24',
      timezone: 'Asia/Kolkata',
      targets: null,
      totals: totals0,
      remaining: NutritionRemaining(
        kcal: range0,
        protein: range0,
        carb: range0,
        fat: range0,
      ),
      logs: [log0],
    );

    test('MealSlot, EntryMethod, RemainingState', () {
      expect(
        MealSlot.values.map((v) => v.wire).toList(),
        enumOf(p(log, 'mealSlot')),
      );
      expect(
        EntryMethod.values.map((v) => v.wire).toList(),
        enumOf(p(log, 'entryMethod')),
      );
      expect(
        RemainingState.values.map((v) => v.wire).toList(),
        enumOf(p(range, 'state')),
      );
    });

    test('NutritionDay, NutritionTotals, FoodLog, FoodLogItem, remaining', () {
      expect(day0.toJson().keys.toSet(), keysOf(day));
      expect(keysOf(schemaOf('/nutrition/day/{date}', 'get')), keysOf(day));
      expect(totals0.toJson().keys.toSet(), keysOf(totals));
      expect(log0.toJson().keys.toSet(), keysOf(log));
      expect(item0.toJson().keys.toSet(), keysOf(item));
      expect(day0.remaining!.toJson().keys.toSet(), keysOf(remaining));
      expect(range0.toJson().keys.toSet(), keysOf(range));
    });

    test('CreateLogResponse, DeleteLogResponse, RecentFood, SavedMeal', () {
      expect(
        const CreateLogResponse(log: log0, day: day0).toJson().keys.toSet(),
        keysOf(schemaOf('/nutrition/logs', 'post')),
      );
      expect(
        const DeleteLogResponse(day: day0).toJson().keys.toSet(),
        keysOf(schemaOf('/nutrition/logs/{clientLogId}', 'delete')),
      );
      expect(
        const RecentFood(
          food: honey,
          lastLoggedAt: '2026-09-24T07:30:00.000Z',
          lastBasis: NutritionBasis.perServing,
          lastServingLabel: '1 tbsp',
          lastServings: 2,
        ).toJson().keys.toSet(),
        keysOf(recent),
      );
      final meal = SavedMeal(
        id: 'm',
        clientMealId: 'c',
        name: 'Dinner',
        createdAt: '2026-09-24T07:30:00.000Z',
        items: [
          SavedFoodItem(
            foodId: 'f',
            foodName: 'Dal',
            basis: NutritionBasis.perServing,
            servingLabel: '1 katori',
            servings: 1,
            grams: 150,
            row: honey.nutrition.first,
          ),
          const SavedQuickAddItem(
            quickAddName: 'Curd',
            kcal: 60,
            proteinG: 3,
            carbG: 4,
            fatG: 3,
            fibreG: null,
          ),
        ],
      );
      expect(meal.toJson().keys.toSet(), keysOf(savedMeal));
      expect(
        keysOf(schemaOf('/nutrition/saved-meals', 'post')),
        keysOf(savedMeal),
      );
      expect(meal.items[0].toJson().keys.toSet(), keysOf(savedItemVariants[0]));
      expect(meal.items[1].toJson().keys.toSet(), keysOf(savedItemVariants[1]));
      // The hand-written union parses what it sends.
      Object? wire(Object? v) => jsonDecode(jsonEncode(v));
      final back =
          SavedMeal.fromJson(wire(meal.toJson()) as Map<String, dynamic>);
      expect(back.items[0], isA<SavedFoodItem>());
      expect(back.items[1], isA<SavedQuickAddItem>());
      expect(
        NutritionDay.fromJson(wire(day0.toJson()) as Map<String, dynamic>),
        day0,
      );
    });

    test('each CreateLogRequest variant sends exactly its accepted properties',
        () {
      final search = const CreateLogRequest.search(
        clientLogId: '0b1f6a8e-4d2c-4b8e-9d5f-1a2b3c4d5e6f',
        loggedAt: '2026-09-24T07:30:00.000Z',
        mealSlot: MealSlot.lunch,
        items: [
          LogFoodItemRequest(
            foodId: '0b1f6a8e-4d2c-4b8e-9d5f-1a2b3c4d5e6f',
            basis: NutritionBasis.perServing,
            servingLabel: '1 katori',
            servings: 1.5,
          ),
        ],
      ).toJson();
      final quick = const CreateLogRequest.quickAdd(
        clientLogId: '0b1f6a8e-4d2c-4b8e-9d5f-1a2b3c4d5e6f',
        loggedAt: '2026-09-24T07:30:00.000Z',
        mealSlot: MealSlot.snacks,
        quickAdd: QuickAdd(
          name: 'Samosa',
          kcal: 260,
          proteinG: 4,
          carbG: 28,
          fatG: 15,
          fibreG: 2,
        ),
      ).toJson();
      final saved = const CreateLogRequest.savedMeal(
        clientLogId: '0b1f6a8e-4d2c-4b8e-9d5f-1a2b3c4d5e6f',
        loggedAt: '2026-09-24T07:30:00.000Z',
        mealSlot: MealSlot.dinner,
        savedMealId: '0b1f6a8e-4d2c-4b8e-9d5f-1a2b3c4d5e6f',
      ).toJson();
      Map<String, dynamic> variant(String method) => createVariants.firstWhere(
            (v) => enumOf(p(v, 'entryMethod')).single == method,
          );
      expect(search.keys.toSet(), keysOf(variant('search')));
      expect(quick.keys.toSet(), keysOf(variant('quick-add')));
      expect(saved.keys.toSet(), keysOf(variant('saved-meal')));
      final itemSchema =
          p(variant('search'), 'items')['items'] as Map<String, dynamic>;
      final itemJson =
          (search['items'] as List<dynamic>).first as Map<String, dynamic>;
      expect(keysOf(itemSchema).containsAll(itemJson.keys), isTrue);
      expect(
        (quick['quickAdd'] as Map<String, dynamic>).keys.toSet(),
        keysOf(p(variant('quick-add'), 'quickAdd')),
      );
      expect(
        const CreateSavedMealRequest(
          clientMealId: 'c',
          name: 'n',
          fromClientLogIds: ['a'],
        ).toJson().keys.toSet(),
        keysOf(schemaOf('/nutrition/saved-meals', 'post', request: true)),
      );
    });
  });

  group('VIT mess (Phase 9)', () {
    Map<String, dynamic> p(Map<String, dynamic> s, String k) =>
        properties(s)[k] as Map<String, dynamic>;

    late Map<String, dynamic> messes;
    late Map<String, dynamic> menu;

    setUpAll(() {
      messes = schemaOf('/mess/providers/{slug}/messes', 'get');
      menu = schemaOf('/mess/menu', 'get');
    });

    final menu0 = FakeMessApi.defaultMenu(
      'mens-veg',
      '2026-09-24',
      logged: const [
        MessLoggedDish(
          dishSlug: 'phulka',
          mealSlot: MealSlot.lunch,
          clientLogId: 'c',
        ),
      ],
    );

    test('DietClass matches the server; unknown is a member', () {
      final dish = p(
        p(menu, 'meals')['items'] as Map<String, dynamic>,
        'dishes',
      )['items'] as Map<String, dynamic>;
      expect(
        DietClass.values.map((d) => d.wire).toList(),
        enumOf(p(dish, 'diet')),
      );
      final fresh = p(
        p(messes, 'items')['items'] as Map<String, dynamic>,
        'freshness',
      );
      expect(
        MirrorError.values.map((e) => e.wire).toSet(),
        enumOf(p(fresh, 'lastError')).toSet(),
      );
    });

    test('providers, messes, freshness', () {
      final response = MessesResponse(
        provider: const MessProviderInfo(
          slug: 'vit-vellore',
          displayName: 'VIT Vellore',
          status: 'active',
        ),
        items: [FakeMessApi.messOf('mens-veg')],
      );
      expect(response.toJson().keys.toSet(), keysOf(messes));
      expect(
        response.provider.toJson().keys.toSet(),
        keysOf(p(messes, 'provider')),
      );
      final item = p(messes, 'items')['items'] as Map<String, dynamic>;
      expect(response.items.first.toJson().keys.toSet(), keysOf(item));
      expect(
        response.items.first.freshness.toJson().keys.toSet(),
        keysOf(p(item, 'freshness')),
      );
      expect(
        keysOf(
          p(schemaOf('/mess/providers', 'get'), 'items')['items']
              as Map<String, dynamic>,
        ),
        response.provider.toJson().keys.toSet(),
      );
    });

    test('menu, resolution variants, meal, dish, estimate, logged', () {
      expect(menu0.toJson().keys.toSet(), keysOf(menu));
      final variants = (p(menu, 'resolution')['anyOf'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      Map<String, dynamic> variant(String kind) =>
          variants.firstWhere((v) => enumOf(p(v, 'kind')).single == kind);
      expect(
        const ExactMenu('2026-09-24').toJson().keys.toSet(),
        keysOf(variant('exact')),
      );
      expect(
        const InferredMenu(
          '2026-10-02',
          sourceDate: '2026-09-18',
          cycleLengthDays: 14,
        ).toJson().keys.toSet(),
        keysOf(variant('cycle-inferred')),
      );
      expect(
        const UnavailableMenu('2026-10-02', latestAvailable: null)
            .toJson()
            .keys
            .toSet(),
        keysOf(variant('unavailable')),
      );
      final meal = p(menu, 'meals')['items'] as Map<String, dynamic>;
      expect(menu0.meals.first.toJson().keys.toSet(), keysOf(meal));
      final dish = p(meal, 'dishes')['items'] as Map<String, dynamic>;
      final withEstimate = menu0
          .meal(MealSlot.lunch)!
          .dishes
          .firstWhere((d) => d.nutrition != null);
      expect(withEstimate.toJson().keys.toSet(), keysOf(dish));
      expect(
        (withEstimate.toJson()['nutrition'] as Map<String, dynamic>)
            .keys
            .toSet(),
        keysOf(p(dish, 'nutrition')),
      );
      expect(
        menu0.logged.first.toJson().keys.toSet(),
        keysOf(p(menu, 'logged')['items'] as Map<String, dynamic>),
      );
      // The hand-written parsers read what the server sends.
      Object? wire(Object? v) => jsonDecode(jsonEncode(v));
      final back =
          MessMenu.fromJson(wire(menu0.toJson()) as Map<String, dynamic>);
      expect(back.toJson(), wire(menu0.toJson()));
    });

    test('corrections: each field sends only accepted properties; the answer',
        () {
      final accepted = keysOf(
        schemaOf('/mess/dishes/{slug}/correction', 'post', request: true),
      );
      for (final r in [
        const MessCorrectionRequest(
          clientCorrectionId: 'c',
          field: CorrectionField.kcal,
          low: 1,
          high: 2,
          note: 'n',
        ),
        const MessCorrectionRequest(
          clientCorrectionId: 'c',
          field: CorrectionField.diet,
          diet: DietClass.egg,
        ),
        const MessCorrectionRequest(
          clientCorrectionId: 'c',
          field: CorrectionField.other,
          note: 'n',
        ),
      ]) {
        expect(accepted.containsAll(r.toJson().keys), isTrue);
      }
      expect(
        CorrectionField.values.map((f) => f.wire).toList(),
        enumOf(
          p(
            schemaOf('/mess/dishes/{slug}/correction', 'post', request: true),
            'field',
          ),
        ),
      );
      const answer = MessCorrection(
        id: 'i',
        clientCorrectionId: 'c',
        dishSlug: 'phulka',
        field: CorrectionField.kcal,
        low: 1,
        high: 2,
        diet: null,
        note: null,
        status: 'pending',
        createdAt: '2026-09-24T07:30:00.000Z',
      );
      expect(
        answer.toJson().keys.toSet(),
        keysOf(schemaOf('/mess/dishes/{slug}/correction', 'post')),
      );
    });

    test('a mess log sends the mess, the date and dishes — and no numbers', () {
      final request = const CreateLogRequest.mess(
        clientLogId: '0b1f6a8e-4d2c-4b8e-9d5f-1a2b3c4d5e6f',
        loggedAt: '2026-09-24T07:30:00.000Z',
        mealSlot: MealSlot.lunch,
        mess: 'mens-veg',
        menuDate: '2026-09-24',
        messItems: [LogMessDishRequest(dishSlug: 'phulka', servings: 1.5)],
      ).toJson();
      final variants =
          (schemaOf('/nutrition/logs', 'post', request: true)['anyOf']
                  as List<dynamic>)
              .cast<Map<String, dynamic>>();
      final mess = variants
          .firstWhere((v) => enumOf(p(v, 'entryMethod')).single == 'mess');
      expect(request.keys.toSet(), keysOf(mess));
      final itemSchema = p(mess, 'items')['items'] as Map<String, dynamic>;
      final item =
          (request['items'] as List<dynamic>).first as Map<String, dynamic>;
      expect(keysOf(itemSchema).containsAll(item.keys), isTrue);
      expect(item.keys.any((k) => k.startsWith('kcal')), isFalse);
      // It survives the queue: parsed back exactly.
      expect(
        CreateLogRequest.fromJson(
          jsonDecode(jsonEncode(request)) as Map<String, dynamic>,
        ).toJson(),
        request,
      );
    });

    test('a saved mess item is its own kind (owner D11) and round-trips', () {
      final savedMeal =
          p(schemaOf('/nutrition/saved-meals', 'get'), 'items')['items']
              as Map<String, dynamic>;
      final variants = ((p(savedMeal, 'items')['items']
              as Map<String, dynamic>)['anyOf'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final mess =
          variants.firstWhere((v) => enumOf(p(v, 'kind')).single == 'mess');
      const item = SavedMessItem(
        dishSlug: 'dhal-makhani',
        dishName: 'Dhal Makhani',
        servings: 2,
        row: FakeMessApi.dal,
      );
      expect(item.toJson().keys.toSet(), keysOf(mess));
      expect(
        (item.toJson()['row'] as Map<String, dynamic>).keys.toSet(),
        keysOf(p(mess, 'row')),
      );
      final back = SavedMealItem.fromJson(
        jsonDecode(jsonEncode(item.toJson())) as Map<String, dynamic>,
      );
      expect(back, isA<SavedMessItem>());
      expect((back as SavedMessItem).row, FakeMessApi.dal);
    });

    test('the profile carries isVitStudent; PATCH accepts the mess', () {
      final patch = keysOf(schemaOf('/user/profile', 'patch', request: true));
      expect(patch.containsAll(['isVitStudent', 'mess']), isTrue);
    });
  });

  group('mess recommendations (Phase 10)', () {
    Map<String, dynamic> p(Map<String, dynamic> s, String k) =>
        properties(s)[k] as Map<String, dynamic>;
    Map<String, dynamic> items(Map<String, dynamic> s, String k) =>
        p(s, k)['items'] as Map<String, dynamic>;

    late Map<String, dynamic> rec;
    setUpAll(() => rec = schemaOf('/mess/menu/recommend', 'get'));

    final full = FakeMessApi.defaultRecommendation(
      'mens-veg',
      '2026-09-24',
      allergies: const [Allergen.peanut],
      proteinShortfall: const Gap(
        target: 85,
        gapLow: 45.3,
        gapHigh: 60,
        menuMax: 46,
        menuCanMeet: false,
      ),
      kcalShortfall: const Gap(
        target: 900,
        gapLow: 100,
        gapHigh: 200,
        menuMax: 1000,
        menuCanMeet: true,
      ),
    );

    test('status, basis and reason-code vocabularies match the server', () {
      expect(
        RecommendationStatus.values.map((s) => s.wire).toList(),
        enumOf(p(rec, 'status')),
      );
      expect(enumOf(p(rec, 'basis')), ['published', 'inferred']);
      final reason = items(items(rec, 'plates'), 'reasons');
      final codes = enumOf(p(reason, 'code'));
      // Every code the server can send has words — never the raw code.
      for (final code in codes) {
        final r = Reason(code, const {'dishSlug': 'dal'});
        final words = {
          ReasonText.plate(r, const {'dal': 'Dal'}),
          ReasonText.dish(r, DietType.vegetarian),
        };
        expect(words.any((w) => w != code), isTrue, reason: code);
      }
      expect(
        Allergen.values.map((a) => a.wire).toSet(),
        enumOf(p(reason, 'allergen')).toSet(),
      );
    });

    test('response, plate, item, totals, target, gap, dish, alternative', () {
      expect(full.toJson().keys.toSet(), keysOf(rec));
      expect(
        (full.toJson()['filters'] as Map<String, dynamic>).keys.toSet(),
        keysOf(p(rec, 'filters')),
      );
      expect(full.target!.toJson().keys.toSet(), keysOf(p(rec, 'target')));
      final plate = items(rec, 'plates');
      expect(full.plates.first.toJson().keys.toSet(), keysOf(plate));
      expect(
        full.plates.first.items.first.toJson().keys.toSet(),
        keysOf(items(plate, 'items')),
      );
      expect(
        full.plates.first.totals.toJson().keys.toSet(),
        keysOf(p(plate, 'totals')),
      );
      // ADR-016: the plate's structure and each item's component.
      expect(
        full.plates.first.structure.toJson().keys.toSet(),
        keysOf(p(plate, 'structure')),
      );
      expect(
        StructureKind.values.map((k) => k.wire).toList(),
        enumOf(p(p(plate, 'structure'), 'kind')),
      );
      expect(
        MealComponent.values.map((c) => c.wire).toList(),
        enumOf(p(items(plate, 'items'), 'component')),
      );
      final shortfall = full.toJson()['shortfall'] as Map<String, dynamic>;
      expect(shortfall.keys.toSet(), keysOf(p(rec, 'shortfall')));
      expect(
        full.proteinShortfall!.toJson().keys.toSet(),
        keysOf(p(p(rec, 'shortfall'), 'protein')),
      );
      final dish = items(rec, 'dishes');
      expect(full.dishes.first.toJson().keys.toSet(), keysOf(dish));
      final alternative = items(dish, 'alternatives');
      final withAlternative = full.dishes.firstWhere(
        (d) => d.alternatives.isNotEmpty,
        orElse: () => throw StateError('the fake needs a dish alternative'),
      );
      expect(
        withAlternative.alternatives.first.toJson().keys.toSet(),
        keysOf(alternative),
      );
      // Reasons only ever carry documented values.
      final reasonKeys = keysOf(items(plate, 'reasons'));
      for (final r in [
        ...full.plates.expand((x) => x.reasons),
        ...full.dishes.expand((d) => d.reasons),
      ]) {
        expect(reasonKeys.containsAll(r.toJson().keys), isTrue, reason: r.code);
      }
    });

    test('the query sends only date, mess and slot', () {
      final params = (doc['paths']['/mess/menu/recommend']['get']['parameters']
              as List<dynamic>)
          .map((e) => (e as Map<String, dynamic>)['name'])
          .toSet();
      expect(params, {'date', 'mess', 'slot'});
    });

    test('a recommendation round-trips through its own JSON', () {
      final back = MessRecommendation.fromJson(
        jsonDecode(jsonEncode(full.toJson())) as Map<String, dynamic>,
      );
      expect(jsonEncode(back.toJson()), jsonEncode(full.toJson()));
    });
  });

  group('TODAY (Phase 11)', () {
    Map<String, dynamic> p(Map<String, dynamic> s, String k) =>
        properties(s)[k] as Map<String, dynamic>;

    late Map<String, dynamic> plan;
    late Map<String, dynamic> action;
    late List<Map<String, dynamic>> reasons;
    setUpAll(() {
      plan = schemaOf('/today', 'get');
      action = p(plan, 'actions')['items'] as Map<String, dynamic>;
      reasons = (p(action, 'reason')['anyOf'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
    });

    /// A value of the documented type (enough to exercise the words).
    // OpenAPI 3.1 writes a nullable as `type: [x, "null"]`; sample the non-null type.
    Object? typeOf(Map<String, dynamic> s) => switch (s['type']) {
          final List<dynamic> types => types.firstWhere(
              (t) => t != 'null',
              orElse: () => null,
            ),
          final other => other,
        };

    Object? sample(String name, Map<String, dynamic> s) => switch (typeOf(s)) {
          'boolean' => true,
          'number' || 'integer' => 2,
          'array' => ['knee'],
          _ when (s['pattern'] as String?)?.contains(r'\d{4}') ?? false =>
            '2026-09-26',
          _ when s['enum'] != null => (s['enum'] as List<dynamic>).first,
          _ => '$name value',
        };

    TodayReason sampleReason(Map<String, dynamic> variant) {
      final code = (p(variant, 'code')['enum'] as List<dynamic>?)?.first ??
          p(variant, 'code')['const'];
      final values = p(variant, 'values');
      return TodayReason(code as String, {
        for (final e in properties(values).entries)
          e.key: sample(e.key, e.value as Map<String, dynamic>),
      });
    }

    test('kinds, bases, targets and events are exactly the server\'s', () {
      expect(
        TodayKind.values.map((k) => k.wire).toList(),
        enumOf(p(action, 'kind')),
      );
      expect(
        ActionBasis.values.map((b) => b.wire).toList(),
        enumOf(p(action, 'basis')),
      );
      expect(
        ActionTarget.values.map((t) => t.wire).toList(),
        enumOf(p(action, 'target')),
      );
      final request =
          schemaOf('/today/actions/{id}/event', 'post', request: true);
      expect(
        TodayEventName.values.map((e) => e.wire).toList(),
        enumOf(p(request, 'event')),
      );
    });

    test('the plan and an action have exactly the documented properties', () {
      final a = FakeTodayApi.action(TodayKind.startWorkout);
      final full = TodayPlan(
        date: '2026-09-24',
        generatedAt: '2026-09-24T06:30:00.000Z',
        engineVersion: 'today-1',
        actions: [a],
      );
      expect(full.toJson().keys.toSet(), keysOf(plan));
      expect(a.toJson().keys.toSet(), keysOf(action));
      expect(a.reason.toJson().keys.toSet(), {'code', 'values'});
    });

    test('every reason code the server can send is worded from its values', () {
      expect(
        reasons,
        hasLength(
          13,
        ),
      ); // Phase 12 calorie-target-off-trend, Phase 13 readiness-low,
      // beta 4.1 run-scheduled
      for (final variant in reasons) {
        final r = sampleReason(variant);
        expect(TodayWords.facts(r), isNotEmpty, reason: r.code);
      }
    });

    test(
        'the event request sends exactly clientEventId, event, occurredAt; the stored event reads back',
        () {
      final request =
          schemaOf('/today/actions/{id}/event', 'post', request: true);
      const body = TodayEventRequest(
        clientEventId: '11111111-1111-4111-8111-111111111111',
        event: TodayEventName.shown,
        occurredAt: '2026-09-24T06:30:00.000Z',
      );
      expect(body.toJson().keys.toSet(), keysOf(request));
      final response = schemaOf('/today/actions/{id}/event', 'post');
      final record = TodayEventRecord.fromJson({
        'event': {
          'id': 'e',
          'recommendationId': 'r',
          'event': 'shown',
          'clientEventId': body.clientEventId,
          'occurredAt': body.occurredAt,
          'receivedAt': body.occurredAt,
        },
      });
      expect(keysOf(response), {'event'});
      expect(record.toJson().keys.toSet(), keysOf(p(response, 'event')));
    });

    test('a plan round-trips through its own JSON (the offline cache)', () {
      final full = TodayPlan(
        date: '2026-09-24',
        generatedAt: '2026-09-24T06:30:00.000Z',
        engineVersion: 'today-1',
        actions: [
          FakeTodayApi.action(
            TodayKind.eatProtein,
            subjectKey: 'lunch',
            reason: const TodayReason('protein-behind', {
              'slot': 'lunch',
              'proteinTarget': 106,
              'proteinLow': 0,
              'proteinHigh': 8,
              'kcalLeftLow': 2100,
              'kcalLeftHigh': 2276,
            }),
          ),
        ],
      );
      final back = TodayPlan.fromJson(
        jsonDecode(jsonEncode(full.toJson())) as Map<String, dynamic>,
      );
      expect(jsonEncode(back.toJson()), jsonEncode(full.toJson()));
    });
  });

  group('Recovery (Phase 13)', () {
    Map<String, dynamic> p(Map<String, dynamic> s, String k) =>
        properties(s)[k] as Map<String, dynamic>;

    late Map<String, dynamic> today;
    setUpAll(() => today = schemaOf('/recovery/today', 'get'));

    const full = RecoveryToday(
      date: '2026-09-24',
      log: RecoveryLog(
        date: '2026-09-24',
        sleepHours: 6.5,
        sleepQuality: 3,
        soreness: 2,
        energy: 4,
        stress: 1,
      ),
      readiness: Readiness(
        score: 71,
        band: ReadinessBand.advisory,
        advice: 'A little under par.',
        components: [
          ReadinessComponent(
            key: ReadinessComponentKey.sleep,
            penalty: 10,
            max: 25,
            available: true,
          ),
        ],
        lowDays: 0,
      ),
    );

    test('bands, components and the source are exactly the server\'s', () {
      final r = p(today, 'readiness');
      expect(
        ReadinessBand.values.map((b) => b.wire).toList(),
        enumOf(p(r, 'band')),
      );
      expect(
        ReadinessComponentKey.values.map((k) => k.wire).toList(),
        enumOf(p(p(r, 'components')['items'] as Map<String, dynamic>, 'key')),
      );
      expect(enumOf(p(p(today, 'log'), 'source')), ['manual']);
    });

    test('today, the log and readiness have exactly the documented properties',
        () {
      final j = full.toJson();
      expect(j.keys.toSet(), keysOf(today));
      expect(full.log!.toJson().keys.toSet(), keysOf(p(today, 'log')));
      expect(
        full.readiness!.toJson().keys.toSet(),
        keysOf(p(today, 'readiness')),
      );
      expect(
        full.readiness!.components.first.toJson().keys.toSet(),
        keysOf(
          p(p(today, 'readiness'), 'components')['items']
              as Map<String, dynamic>,
        ),
      );
      // Every RecoveryScale names a real check-in question.
      for (final s in RecoveryScale.values) {
        expect(keysOf(p(today, 'log')), contains(s.wire));
      }
    });

    test('the check-in sends exactly the documented questions (and the date)',
        () {
      final req = schemaOf('/recovery/log', 'post', request: true);
      expect(
        const LogRecoveryRequest(date: '2026-09-24', soreness: 2)
            .toJson()
            .keys
            .toSet(),
        keysOf(req),
      );
    });

    test('today round-trips through its own JSON (the offline cache)', () {
      final back = RecoveryToday.fromJson(
        jsonDecode(jsonEncode(full.toJson())) as Map<String, dynamic>,
      );
      expect(jsonEncode(back.toJson()), jsonEncode(full.toJson()));
      const empty = RecoveryToday(date: '2026-09-24');
      expect(
        RecoveryToday.fromJson(empty.toJson()).toJson(),
        empty.toJson(),
      );
    });
  });

  group('Progress (Phase 12)', () {
    Map<String, dynamic> p(Map<String, dynamic> s, String k) =>
        properties(s)[k] as Map<String, dynamic>;
    Map<String, dynamic> items(Map<String, dynamic> s, String k) =>
        p(s, k)['items'] as Map<String, dynamic>;

    late Map<String, dynamic> sum;
    setUpAll(() => sum = schemaOf('/progress/summary', 'get'));

    const full = ProgressSummary(
      window: ProgressWindow.d30,
      today: '2026-09-24',
      from: '2026-08-26',
      weight: WeightProgress(
        points: [WeightPoint(date: '2026-09-24', rawKg: 75.4, trendKg: 75.1)],
        currentTrendKg: 75.1,
        weeklyChangeKg: -0.3,
        daysOfData: 14,
        isReliable: true,
        windowChangeKg: -0.5,
        windowChangeDays: 13,
      ),
      measurements: [
        SiteProgress(
          site: MeasurementSite.waist,
          latestDate: '2026-09-24',
          latestCm: 84.5,
          changeCm: -1.5,
          changeDays: 20,
        ),
      ],
      prs: [
        PrRecord(
          id: '11111111-1111-4111-8111-111111111111',
          exerciseId: '22222222-2222-4222-8222-222222222222',
          exerciseName: 'Bench',
          prType: 'weight',
          value: 85,
          previous: 80,
          reason: 'r',
          achievedOn: '2026-09-20',
        ),
      ],
      bestLifts: [
        BestLift(
          exerciseId: '22222222-2222-4222-8222-222222222222',
          exerciseName: 'Bench',
          estimated1RmKg: 93.5,
          weightKg: 85,
          reps: 3,
          date: '2026-09-20',
        ),
      ],
      adherence: Adherence(
        protein: AdherenceCount(met: 2, of: 4, percent: 50),
        calories: AdherenceCount(met: 2, of: 4, percent: 50),
        loggedDays: 4,
        daysWithoutTarget: 0,
      ),
      consistency: Consistency(
        weeks: [
          WeekConsistency(isoWeek: '2026-W39', completed: 2, planned: 2),
        ],
        completed: 2,
        planned: 2,
        percent: 100,
      ),
    );

    test('windows and measurement sites are exactly the server\'s', () {
      expect(
        ProgressWindow.values.map((w) => w.wire).toList(),
        enumOf(
          ((doc['paths']['/progress/summary']['get']['parameters']
                      as List<dynamic>)
                  .cast<Map<String, dynamic>>()
                  .firstWhere((q) => q['name'] == 'window')['schema'])
              as Map<String, dynamic>,
        ),
      );
      expect(
        MeasurementSite.values.map((s) => s.wire).toList(),
        enumOf(p(items(sum, 'measurements'), 'site')),
      );
    });

    test(
        'the summary and every nested shape have exactly the documented properties',
        () {
      final j = full.toJson();
      expect(j.keys.toSet(), keysOf(sum));
      expect((j['weight'] as Map).keys.toSet(), keysOf(p(sum, 'weight')));
      expect(
        full.weight.points.first.toJson().keys.toSet(),
        keysOf(items(p(sum, 'weight'), 'points')),
      );
      expect(
        full.measurements.first.toJson().keys.toSet(),
        keysOf(items(sum, 'measurements')),
      );
      expect(full.prs.first.toJson().keys.toSet(), keysOf(items(sum, 'prs')));
      expect(
        full.bestLifts.first.toJson().keys.toSet(),
        keysOf(items(sum, 'bestLifts')),
      );
      expect(full.adherence.toJson().keys.toSet(), keysOf(p(sum, 'adherence')));
      expect(
        full.adherence.protein.toJson().keys.toSet(),
        keysOf(p(p(sum, 'adherence'), 'protein')),
      );
      expect(
        full.consistency.toJson().keys.toSet(),
        keysOf(p(sum, 'consistency')),
      );
      expect(
        full.consistency.weeks.first.toJson().keys.toSet(),
        keysOf(items(p(sum, 'consistency'), 'weeks')),
      );
    });

    test('the two writes send exactly weightKg/date and site/valueCm/date', () {
      final w = schemaOf('/progress/weight', 'post', request: true);
      expect(
        const LogWeightRequest(weightKg: 70, date: '2026-09-24')
            .toJson()
            .keys
            .toSet(),
        keysOf(w),
      );
      final m = schemaOf('/progress/measurement', 'post', request: true);
      expect(
        const LogMeasurementRequest(
          site: MeasurementSite.hip,
          valueCm: 98,
          date: '2026-09-24',
        ).toJson().keys.toSet(),
        keysOf(m),
      );
    });

    test('a summary round-trips through its own JSON (the offline cache)', () {
      final back = ProgressSummary.fromJson(
        jsonDecode(jsonEncode(full.toJson())) as Map<String, dynamic>,
      );
      expect(jsonEncode(back.toJson()), jsonEncode(full.toJson()));
    });
  });

  group('Privacy (Phase 17)', () {
    Map<String, dynamic> prop(Map<String, dynamic> schema, String key) =>
        properties(schema)[key] as Map<String, dynamic>;

    test('consents: response and request shapes; every purpose', () {
      final response = schemaOf('/user/consents', 'get');
      final c = Consents(
        currentPolicyVersion: 'v',
        needsReconsent: false,
        items: [
          ConsentState(
            type: 'ai-processing',
            granted: true,
            policyVersion: 'v',
            at: DateTime.utc(2026, 10, 22),
            required: false,
          ),
        ],
      );
      expect(c.toJson().keys.toSet(), keysOf(response));
      final item = prop(response, 'items')['items'] as Map<String, dynamic>;
      expect(c.items.single.toJson().keys.toSet(), keysOf(item));
      expect(
        ConsentType.values.map((t) => t.wire).toList(),
        enumOf(prop(item, 'type')),
      );
      final request = schemaOf('/user/consents', 'post', request: true);
      expect(
        DioPrivacyApi.consentJson(ConsentType.aiProcessing, granted: true)
            .keys
            .toSet(),
        keysOf(request),
      );
    });

    test('export and delete', () {
      expect(
        keysOf(schemaOf('/user/export', 'post')),
        {'format', 'version', 'exportedAt', 'userId', 'notes', 'tables'},
      );
      final paths = doc['paths'] as Map<String, dynamic>;
      final del = (paths['/user'] as Map<String, dynamic>)['delete']
          as Map<String, dynamic>;
      final body = (((del['requestBody'] as Map<String, dynamic>)['content']
              as Map<String, dynamic>)['application/json']
          as Map<String, dynamic>)['schema'] as Map<String, dynamic>;
      expect(keysOf(body), {'confirm'});
      final ok = ((((del['responses'] as Map<String, dynamic>)['200']
                  as Map<String, dynamic>)['content']
              as Map<String, dynamic>)['application/json']
          as Map<String, dynamic>)['schema'] as Map<String, dynamic>;
      expect(keysOf(ok), {'deleted', 'signInRemoved'});
    });
  });

  group('Feedback and the start-up config (Phase 19)', () {
    test('POST /feedback sends exactly the accepted properties; every category',
        () {
      final request = schemaOf('/feedback', 'post', request: true);
      expect(
        DioFeedbackApi.requestJson(
          category: FeedbackCategory.bug,
          message: 'm',
          appVersion: '1',
        ).keys.toSet(),
        keysOf(request),
      );
      expect(
        FeedbackCategory.values.map((c) => c.wire).toList(),
        enumOf(properties(request)['category'] as Map<String, dynamic>),
      );
      expect(
        (properties(request)['message'] as Map<String, dynamic>)['maxLength'],
        kFeedbackMaxLength,
      );
    });

    test(
        'beta 3.6: the pictures and the phone as the server takes them; GET /feedback/mine read field by field',
        () {
      Map<String, dynamic> items(Map<String, dynamic> schema, String key) =>
          (properties(schema)[key] as Map<String, dynamic>)['items']
              as Map<String, dynamic>;
      final request = schemaOf('/feedback', 'post', request: true);
      final device = properties(request)['device'] as Map<String, dynamic>;
      const d = FeedbackDevice(model: 'M', os: 'Android 15', screen: '/');
      // device is nullable: its object is the first of anyOf/oneOf, or itself.
      final deviceObject = ((device['anyOf'] ?? device['oneOf']) as List?)
              ?.cast<Map<String, dynamic>>()
              .firstWhere((s) => s['type'] == 'object') ??
          device;
      expect(d.toJson().keys.toSet(), keysOf(deviceObject));
      final picture = items(request, 'pictures');
      expect(keysOf(picture), {'type', 'data'});
      expect(
        enumOf(properties(picture)['type'] as Map<String, dynamic>),
        ['image/jpeg', 'image/png', 'image/webp'],
      );
      expect(
        (properties(request)['pictures'] as Map<String, dynamic>)['maxItems'],
        kFeedbackMaxPictures,
      );

      final mine = schemaOf('/feedback/mine', 'get');
      expect(keysOf(mine), {'items', 'unread'});
      final item = items(mine, 'items');
      expect(keysOf(item), {
        'id',
        'category',
        'message',
        'status',
        'createdAt',
        'pictures',
        'replies',
      });
      expect(
        keysOf(items(item, 'replies')),
        {'id', 'message', 'createdAt', 'readAt'},
      );
      final parsed = MyFeedbackList.fromJson({
        'items': [
          {
            'id': 'f',
            'category': 'idea',
            'message': 'm',
            'status': 'done',
            'createdAt': '2026-10-24T10:00:00.000Z',
            'pictures': 2,
            'replies': [
              {
                'id': 'r',
                'message': 'Thanks',
                'createdAt': '2026-10-24T11:00:00.000Z',
                'readAt': null,
              },
            ],
          },
        ],
        'unread': 1,
      });
      expect(parsed.items.single.statusLabel, 'Done');
      expect(parsed.items.single.replies.single.readAt, isNull);
      expect(parsed.unread, 1);
    });

    test('GET /meta/config: the flags and the minimum build', () {
      const c = AppConfig(flags: {'describe-meal': true}, minimumBuild: 3);
      expect(c.toJson().keys.toSet(), keysOf(schemaOf('/meta/config', 'get')));
      final back = AppConfig.fromJson(c.toJson());
      expect(back.flags, c.flags);
      expect(back.minimumBuild, c.minimumBuild);
    });
  });

  group('Water (beta 6.0, ADR-059)', () {
    test('the day the server sends parses, and the PUT sends the total only',
        () {
      final today = schemaOf('/water/today', 'get');
      expect(keysOf(today), {'date', 'ml', 'targetMl', 'fromWeight'});
      final day = WaterDay.fromJson({
        'date': '2026-11-08',
        'ml': 750,
        'targetMl': 2750,
        'fromWeight': true,
      });
      expect(day.toJson().keys.toSet(), keysOf(today));
      expect(
        DioWaterApi.setJson(250).keys.toSet(),
        keysOf(schemaOf('/water/days/{date}', 'put', request: true)),
      );
    });
  });

  group('Community (beta 5.8, ADR-057)', () {
    /// A value of the schema's type, enough for fromJson.
    Object? sample(Map<String, dynamic> schema) {
      if (schema['enum'] != null) {
        return (schema['enum'] as List<dynamic>).first;
      }
      final t = schema['type'];
      final type = t is List ? t.firstWhere((x) => x != 'null') : t;
      return switch (type) {
        'string' => schema['format'] == 'date-time'
            ? '2026-11-08T10:00:00.000Z'
            : schema['format'] == 'uuid'
                ? '11111111-1111-4111-8111-111111111111'
                : 'x',
        'integer' || 'number' => 1,
        'boolean' => true,
        'array' => [sample(schema['items'] as Map<String, dynamic>)],
        'object' => {
            for (final e in properties(schema).entries)
              e.key: sample(e.value as Map<String, dynamic>),
          },
        _ => null,
      };
    }

    Map<String, dynamic> example(Map<String, dynamic> schema) =>
        sample(schema)! as Map<String, dynamic>;

    test('every response the client reads parses from the server shape', () {
      final me =
          CommunityMe.fromJson(example(schemaOf('/community/me', 'get')));
      expect(me.joined, isTrue);
      final friends =
          FriendLists.fromJson(example(schemaOf('/community/friends', 'get')));
      expect(friends.friends.single.handle, 'x');
      final board =
          Board.fromJson(example(schemaOf('/community/boards/world', 'get')));
      expect(board.rows.single.rank, 1);
      final clubs = schemaOf('/community/clubs', 'get');
      final club = Club.fromJson(
        (example(clubs)['items'] as List<dynamic>).single
            as Map<String, dynamic>,
      );
      expect(club.members, 1);
      // A person carries only what anyone may see.
      final person =
          (properties(schemaOf('/community/friends', 'get'))['friends']
              as Map<String, dynamic>)['items'] as Map<String, dynamic>;
      expect(keysOf(person), {'userId', 'handle', 'avatarId', 'country'});
      final row =
          (properties(schemaOf('/community/boards/world', 'get'))['rows']
              as Map<String, dynamic>)['items'] as Map<String, dynamic>;
      expect(keysOf(row), {
        'rank',
        'userId',
        'handle',
        'avatarId',
        'country',
        'sessions',
        'runM',
        'streak',
        // Beta 6.2 (C11): with the policy of 2026-11-11.
        'activeDays',
        'keptPct',
        'me',
      });
      // Beta 6.2 (C4, C12): a friend's week and last week's podium.
      final profile = PersonProfile.fromJson(
        example(schemaOf('/community/people/{userId}', 'get')),
      );
      expect(profile.weeks.single.sessions, 1);
      expect(profile.clubsInCommon.single.name, 'x');
      expect(board.lastWeek?.podium.single.handle, 'x');
      final removed = schemaOf('/community/clubs/{id}/removed', 'get');
      expect(
        CommunityPerson.fromJson(
          (example(removed)['items'] as List<dynamic>).single
              as Map<String, dynamic>,
        ).handle,
        'x',
      );
      // Beta 6.3: the feed, suggestions, the nudge state and the period.
      expect(profile.nudge, NudgeState.can);
      expect(me.profile!.feed, {FeedKind.session});
      final feed = Feed.fromJson(example(schemaOf('/community/feed', 'get')));
      expect(feed.items.single.kind, PostKind.session);
      expect(feed.items.single.cheeredBy.single.handle, 'x');
      expect(feed.nudges.single.person.handle, 'x');
      final suggestions = schemaOf('/community/suggestions', 'get');
      expect(
        Suggestion.fromJson(
          (example(suggestions)['items'] as List<dynamic>).single
              as Map<String, dynamic>,
        ).mutualFriends,
        1,
      );
      expect(board.period, BoardPeriod.week);
      expect(board.periodFrom, 'x');
    });

    test('beta 6.3: the client knows every feed kind, post kind and period',
        () {
      final profile = properties(schemaOf('/community/me', 'get'))['profile']
          as Map<String, dynamic>;
      final p = (profile['anyOf'] as List<dynamic>?)
              ?.cast<Map<String, dynamic>>()
              .firstWhere((s) => s['type'] == 'object') ??
          profile;
      expect(
        FeedKind.values.map((k) => k.wire).toList(),
        enumOf(
          (properties(p)['feed'] as Map<String, dynamic>)['items']
              as Map<String, dynamic>,
        ),
      );
      final post = (properties(schemaOf('/community/feed', 'get'))['items']
          as Map<String, dynamic>)['items'] as Map<String, dynamic>;
      expect(
        PostKind.values.map((k) => k.wire).toList(),
        enumOf(properties(post)['kind'] as Map<String, dynamic>),
      );
      expect(
        BoardPeriod.values.map((x) => x.wire).toList(),
        enumOf(
          properties(schemaOf('/community/boards/world', 'get'))['period']
              as Map<String, dynamic>,
        ),
      );
    });

    test('join, change and report send exactly the accepted properties', () {
      expect(
        DioCommunityApi.joinJson(
          handle: 'srijan',
          country: 'IN',
          onWorld: false,
          policyVersion: 'v',
        ).keys.toSet(),
        keysOf(schemaOf('/community/me', 'post', request: true)),
      );
      final update = keysOf(schemaOf('/community/me', 'patch', request: true));
      expect(
        DioCommunityApi.updateJson(
          handle: 'a_b',
          country: 'IN',
          onWorld: true,
          feed: {FeedKind.run, FeedKind.session},
          suggest: false,
          notify: true,
        ).keys.toSet(),
        update,
      );
      // In the contract's order, whatever the set's.
      expect(
        DioCommunityApi.updateJson(feed: {FeedKind.streak, FeedKind.session}),
        {
          'feed': ['session', 'streak'],
        },
      );
      expect(
        DioCommunityApi.updateJson(clearCountry: true),
        {'country': null},
      );
      final report = schemaOf('/community/reports', 'post', request: true);
      expect(
        DioCommunityApi.reportJson(
          userId: 'u',
          reason: ReportReason.handle,
          note: 'n',
        ).keys.toSet(),
        keysOf(report)..remove('clubId'),
      );
      expect(
        ReportReason.values.map((r) => r.wire).toList(),
        enumOf(properties(report)['reason'] as Map<String, dynamic>),
      );
      expect(
        BoardMetric.values.map((m) => m.wire).toList(),
        enumOf(
          properties(schemaOf('/community/boards/world', 'get'))['metric']
              as Map<String, dynamic>,
        ),
      );
    });

    test('the countries are the contracts\' list', () {
      final source =
          File('../../packages/contracts/src/community.ts').readAsStringSync();
      final codes = RegExp(r'^  ([A-Z]{2}): ', multiLine: true)
          .allMatches(source)
          .map((m) => m.group(1))
          .toList();
      expect(kCountries.keys.toList(), codes);
      expect(kCountries['IN'], 'India');
      expect(flagOf('IN'), '🇮🇳');
    });
  });

  group('Premium (Phase 19)', () {
    test('GET /premium: the status and the latest request, every field',
        () async {
      final api = FakePremiumApi()..approve(note: 'ok');
      final status = (await api.status())
          .when(ok: (s) => s, err: (_) => throw StateError('no'));
      final schema = schemaOf('/premium', 'get');
      expect(status.toJson().keys.toSet(), keysOf(schema));
      final request = properties(schema)['request'] as Map<String, dynamic>;
      final requestSchema = (request['anyOf'] as List<dynamic>?)
              ?.cast<Map<String, dynamic>>()
              .firstWhere((m) => m.containsKey('properties')) ??
          request;
      expect(status.request!.toJson().keys.toSet(), keysOf(requestSchema));
      expect(
        PremiumRequestStatus.values.map((s) => s.wire).toList(),
        enumOf(properties(requestSchema)['status'] as Map<String, dynamic>),
      );
    });

    test(
        'POST /premium/request and PUT /user/avatar send exactly the accepted properties',
        () {
      expect(
        DioPremiumApi.requestJson(message: 'please').keys.toSet(),
        keysOf(schemaOf('/premium/request', 'post', request: true)),
      );
      final avatar = schemaOf('/user/avatar', 'put', request: true);
      expect(DioPremiumApi.avatarJson('runner').keys.toSet(), keysOf(avatar));
    });

    test(
        'the pictures are the server\'s, in its order; three premium, two streak rewards (beta 3.4)',
        () {
      final avatar =
          properties(schemaOf('/user/avatar', 'put', request: true))['avatarId']
              as Map<String, dynamic>;
      final options = (avatar['anyOf'] as List<dynamic>?)
              ?.cast<Map<String, dynamic>>()
              .firstWhere((m) => m.containsKey('enum')) ??
          avatar;
      expect(
        kAvatars.map((a) => a.id).toList(),
        (options['enum'] as List<dynamic>).cast<String>(),
      );
      expect(
        kAvatars.where((a) => a.premium).map((a) => a.id),
        ['crown', 'flame', 'trophy'],
      );
      expect(
        kAvatars.where((a) => a.reward != null).map((a) => a.id),
        ['spark', 'century'],
      );
    });

    test('beta 3.4: the streak rewards match the server, ids and days in order',
        () {
      final source =
          File('../../packages/contracts/src/premium.ts').readAsStringSync();
      final start = source.indexOf('export const STREAK_REWARDS = [');
      final block =
          source.substring(start, source.indexOf('] as const;', start));
      final rows = RegExp(r"id: '([a-z-]+)', days: (\d+)")
          .allMatches(block)
          .map((m) => (m.group(1), int.parse(m.group(2)!)))
          .toList();
      expect(rows, StreakReward.values.map((r) => (r.id, r.days)).toList());
      expect(keysOf(schemaOf('/user/rewards', 'get')), {'earned', 'unlockAll'});
    });

    test('GET /progress/weekly: the report has the documented sections', () {
      expect(
        keysOf(schemaOf('/progress/weekly', 'get')),
        {
          'isoWeek',
          'from',
          'to',
          'complete',
          'weeks',
          'training',
          'volume',
          'prs',
          'nutrition',
          'weight',
          'highlights',
        },
      );
    });
  });

  group('Notifications (Phase 15)', () {
    Map<String, dynamic> prop(Map<String, dynamic> schema, String key) =>
        properties(schema)[key] as Map<String, dynamic>;

    test('settings: every key, every kind, the tone vocabulary', () {
      final schema = schemaOf('/notifications/settings', 'get');
      final s = defaultNotifySettings();
      expect(s.toJson().keys.toSet(), keysOf(schema));
      expect(
        NotifyKind.values.map((k) => k.wire).toSet(),
        keysOf(prop(schema, 'kinds')),
      );
      expect(
        NotifyTone.values.map((t) => t.wire).toList(),
        enumOf(prop(schema, 'tone')),
      );
      // The PATCH accepts the same keys.
      expect(
        keysOf(schemaOf('/notifications/settings', 'patch', request: true)),
        keysOf(schema),
      );
    });

    test('the plan: request events and the response items, every nested shape',
        () {
      final request = schemaOf('/notifications/plan', 'post', request: true);
      final event = NotifyEvent(
        id: 'a1111111-1111-4111-8111-111111111111',
        event: 'opened',
        at: DateTime.utc(2026, 10, 19),
      );
      final body = DioNotificationsApi.planJson([event]);
      expect(body.keys.toSet(), keysOf(request));
      final eventSchema =
          prop(request, 'events')['items'] as Map<String, dynamic>;
      expect(event.toJson().keys.toSet(), keysOf(eventSchema));
      expect(
        enumOf(prop(eventSchema, 'event')),
        ['delivered', 'opened', 'cancelled'],
      );

      final response = schemaOf('/notifications/plan', 'post');
      final item = plannedItem(
        'a1111111-1111-4111-8111-111111111111',
        at: DateTime.utc(2026, 10, 19, 11, 30),
        cancelOn: const [
          CancelRule(
            event: 'protein-reached',
            localDate: '2026-10-19',
            grams: 90,
          ),
        ],
      );
      final plan = NotifyPlan(
        generatedAt: DateTime.utc(2026, 10, 19),
        timeZone: 'Asia/Kolkata',
        settings: defaultNotifySettings(),
        items: [item],
        // Beta 6.9 (M10).
        backoff: const {
          'protein-gap': NotifyBackoff(weekly: true, ignored: 6),
          'weigh-in': NotifyBackoff(weekly: false, ignored: 3),
        },
      );
      expect(plan.toJson().keys.toSet(), keysOf(response));
      final itemSchema =
          prop(response, 'items')['items'] as Map<String, dynamic>;
      expect(item.toJson().keys.toSet(), keysOf(itemSchema));
      final rule =
          prop(itemSchema, 'cancelOn')['items'] as Map<String, dynamic>;
      // Beta 3.5: slot is optional, sent only on a meal's rule.
      const meal = CancelRule(
        event: 'food-logged',
        localDate: '2026-10-19',
        slot: 'lunch',
      );
      expect(meal.toJson().keys.toSet(), keysOf(rule));
      expect(
        item.cancelOn.single.toJson().keys.toSet(),
        keysOf(rule).difference({'slot'}),
      );
      expect(
        CancelRule.fromJson(meal.toJson()).slot,
        enumOf(prop(rule, 'slot'))[1],
      );
      expect(
        NotifyKind.values.map((k) => k.wire).toList(),
        enumOf(prop(itemSchema, 'kind')),
      );
      expect(
        enumOf(prop(itemSchema, 'screen')),
        ['today', 'plan', 'food-log', 'progress'],
      );
      // Round trip through the wire.
      final back = NotifyPlan.fromJson(
        jsonDecode(jsonEncode(plan.toJson())) as Map<String, dynamic>,
      );
      expect(back.toJson(), plan.toJson());
    });

    test('preview and token requests', () {
      expect(
        keysOf(schemaOf('/notifications/preview', 'post', request: true)),
        {'kind'},
      );
      expect(
        keysOf(schemaOf('/notifications/preview', 'post')),
        {'title', 'body'},
      );
      expect(
        keysOf(schemaOf('/notifications/token', 'post', request: true)),
        {'token', 'platform'},
      );
    });
  });

  group('FITOS AI drafts and explanations (Phase 14)', () {
    Map<String, dynamic> prop(Map<String, dynamic> schema, String key) =>
        properties(schema)[key] as Map<String, dynamic>;
    Map<String, dynamic> itemsOf(Map<String, dynamic> schema) =>
        schema['items'] as Map<String, dynamic>;

    test('beta 3.6: the food guide request and response, every nested shape',
        () {
      final request = schemaOf('/nutrition/guide', 'post', request: true);
      const r = FoodGuideRequest(
        slot: MealSlot.dinner,
        fromMess: true,
        have: ['curd'],
        feel: null,
      );
      expect(r.toJson().keys.toSet(), keysOf(request));
      expect(
        (properties(request)['have'] as Map<String, dynamic>)['maxItems'],
        kGuideHaveMax,
      );
      final response = schemaOf('/nutrition/guide', 'post');
      expect(keysOf(response), {
        'slot',
        'date',
        'mess',
        'remaining',
        'options',
        'unknown',
        'refused',
        'messNote',
        'model',
      });
      final option = itemsOf(prop(response, 'options'));
      expect(keysOf(option), {'title', 'why', 'items', 'totals', 'caution'});
      expect(
        keysOf(itemsOf(prop(option, 'items'))),
        {
          'source',
          'name',
          'servings',
          'servingLabel',
          'macros',
          'food',
          'dishSlug',
        },
      );
      final parsed = FoodGuideResponse.fromJson({
        'slot': 'dinner',
        'date': '2026-10-24',
        'mess': {'code': 'mens-veg', 'menuDate': '2026-10-24'},
        'remaining': {'kcal': 700, 'proteinG': 40},
        'options': [
          {
            'title': 'Dal and rice',
            'why': '',
            'items': [
              {
                'source': 'mess',
                'name': 'Dal tadka',
                'servings': 1.5,
                'servingLabel': '1 katori',
                'macros': {
                  'kcalLow': 150,
                  'kcalHigh': 210,
                  'proteinLow': 8,
                  'proteinHigh': 11,
                  'carbLow': 20,
                  'carbHigh': 26,
                  'fatLow': 4,
                  'fatHigh': 7,
                },
                'food': null,
                'dishSlug': 'dal-tadka',
              },
            ],
            'totals': {
              'kcalLow': 150,
              'kcalHigh': 210,
              'proteinLow': 8,
              'proteinHigh': 11,
              'carbLow': 20,
              'carbHigh': 26,
              'fatLow': 4,
              'fatHigh': 7,
            },
            'caution': <String>[],
          },
        ],
        'unknown': <String>[],
        'refused': <String>[],
        'messNote': null,
        'model': 'm',
      });
      expect(parsed.messCode, 'mens-veg');
      expect(parsed.options.single.items.single.fromMess, isTrue);
      expect(parsed.options.single.totals.kcal, 180);
      expect(parsed.remainingProteinG, 40);
    });

    test('parse request and the AiDraft response, every nested shape', () {
      expect(
        keysOf(schemaOf('/nutrition/parse', 'post', request: true)),
        {'text'},
      );
      final response = schemaOf('/nutrition/parse', 'post');
      final answer = mealDraft();
      final json = answer.toJson();
      expect(json.keys.toSet(), keysOf(response));
      final draft = prop(response, 'draft');
      expect(answer.draft.toJson().keys.toSet(), keysOf(draft));
      expect(enumOf(prop(draft, 'source')), [answer.draft.source]);
      expect(prop(draft, 'requiresConfirmation')['enum'], [true]);
      final item = itemsOf(prop(prop(draft, 'data'), 'items'));
      for (final i in answer.draft.items) {
        expect(i.toJson().keys.toSet(), keysOf(item));
      }
      expect(
        AiConfidence.values.map((c) => c.wire).toList(),
        enumOf(prop(item, 'confidence')),
      );
      final match = prop(item, 'match');
      expect(chapatiMatch.toJson().keys.toSet(), keysOf(match));
      expect(chapatiRow.toJson().keys.toSet(), keysOf(prop(match, 'row')));
      expect(
        chapatiMatch.snapshot.keys.toSet(),
        keysOf(prop(match, 'snapshot')),
      );
      expect(
        FoodMatchKind.values.map((k) => k.wire).toList(),
        enumOf(prop(match, 'matchKind')),
      );
      expect(barEstimate.toJson().keys.toSet(), keysOf(prop(item, 'estimate')));
    });

    test('beta 5.5: the photo request and response; a mess dish line', () {
      expect(
        keysOf(schemaOf('/nutrition/parse-photo', 'post', request: true)),
        {'image', 'mimeType', 'slot', 'date'},
      );
      final response = schemaOf('/nutrition/parse-photo', 'post');
      final answer = photoDraft();
      expect(answer.toJson().keys.toSet(), keysOf(response));
      final item =
          itemsOf(prop(prop(prop(response, 'draft'), 'data'), 'items'));
      for (final i in answer.draft.items) {
        expect(i.toJson().keys.toSet(), keysOf(item));
      }
      final dish = prop(item, 'messDish');
      expect(phulkaDish.toJson().keys.toSet(), keysOf(dish));
      final perServing = prop(dish, 'perServing');
      expect(phulkaDish.perServing.keys.toSet(), keysOf(perServing));
      expect(phulkaDish.snapshot.keys.toSet(), keysOf(prop(dish, 'snapshot')));
      Map<String, dynamic> wire(Object? v) =>
          jsonDecode(jsonEncode(v)) as Map<String, dynamic>;
      for (final a in [photoDraft(), photoDraft(messCode: null)]) {
        final back = ParseFoodPhotoResponse.fromJson(wire(a.toJson()));
        expect(back.toJson(), wire(a.toJson()));
      }
      expect(photoDraft().draft.items.first.loggable, isTrue);
    });

    test('explain request and response; the source vocabulary', () {
      expect(
        keysOf(schemaOf('/ai/explain', 'post', request: true)),
        {'actionId'},
      );
      final response = schemaOf('/ai/explain', 'post');
      const answer = ExplainResponse(
        text: 't',
        source: ExplainSource.engine,
        discarded: 'new-number',
      );
      expect(answer.toJson().keys.toSet(), keysOf(response));
      expect(
        ExplainSource.values.map((s) => s.wire).toList(),
        enumOf(prop(response, 'source')),
      );
      expect(
        enumOf(prop(response, 'discarded')),
        containsAll(<String>['new-number', 'empty', 'too-long']),
      );
    });

    test('drafts and explanations round-trip through their own JSON', () {
      Map<String, dynamic> wire(Object? v) =>
          jsonDecode(jsonEncode(v)) as Map<String, dynamic>;
      final back = ParseFoodResponse.fromJson(wire(mealDraft().toJson()));
      expect(back.toJson(), wire(mealDraft().toJson()));
      expect(back.draft.requiresConfirmation, isTrue);
      expect(
        back.draft.items.map((i) => i.loggable),
        [true, true, true, false],
      );
      const e = ExplainResponse(text: 't', source: ExplainSource.ai);
      expect(ExplainResponse.fromJson(wire(e.toJson())).toJson(), e.toJson());
    });
  });

  test('every DTO round-trips through its own JSON', () {
    // `fromJson(toJson())` — the generated parsers accept what they emit,
    // which is the same shape the server sends (checked above).
    Object? wire(Object? v) => jsonDecode(jsonEncode(v));
    expect(
      UserProfile.fromJson(wire(testProfile.toJson()) as Map<String, dynamic>),
      testProfile,
    );
    expect(
      OnboardingState.fromJson(
        wire(midwayState.toJson()) as Map<String, dynamic>,
      ),
      midwayState,
    );
    expect(
      NutritionTargets.fromJson(
        wire(personaCTargets.toJson()) as Map<String, dynamic>,
      ),
      personaCTargets,
    );
    expect(
      GoalResponse.fromJson(
        wire(GoalResponse(goal: personaCGoal, targets: null).toJson())
            as Map<String, dynamic>,
      ),
      GoalResponse(goal: personaCGoal, targets: null),
    );
  });
}

/// Beta 4.8 (zod 4): "X or null" is written `anyOf: [X, {type: null}]`;
/// zod 3 folded the null into X's `type`; and a discriminated union is
/// `oneOf`, where zod 3 wrote `anyOf`. Folded back here, so every check
/// reads one shape whichever zod wrote the document.
Object? _foldNullable(Object? node) {
  if (node is List) return node.map(_foldNullable).toList();
  if (node is! Map) return node;
  final m = <String, dynamic>{
    for (final e in node.entries) e.key as String: _foldNullable(e.value),
  };
  // zod 4 writes a discriminated union as oneOf; zod 3 wrote anyOf.
  if (m['oneOf'] is List && !m.containsKey('anyOf')) {
    m['anyOf'] = m.remove('oneOf');
  }
  final any = m['anyOf'];
  if (any is List && any.length == 2) {
    bool isNull(Object? x) => x is Map && x['type'] == 'null' && x.length == 1;
    final rest = any.where((x) => !isNull(x)).toList();
    if (rest.length == 1 && rest.single is Map) {
      final other = Map<String, dynamic>.from(rest.single as Map);
      final t = other['type'];
      if (t != null) other['type'] = t is List ? [...t, 'null'] : [t, 'null'];
      m
        ..remove('anyOf')
        ..addAll(other);
    }
  }
  return m;
}

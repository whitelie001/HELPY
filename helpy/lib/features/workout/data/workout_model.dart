import '../../../core/utils/score_calculator.dart';
import '../domain/pose_analyzer.dart';

/// 사용자가 운동 시작 전에 설정하는 값.
class WorkoutConfig {
  const WorkoutConfig({
    required this.exercise,
    required this.sets,
    required this.repsPerSet,
    required this.restSeconds,
  });

  final ExerciseType exercise;
  final int sets;
  final int repsPerSet;
  final int restSeconds;

  WorkoutConfig copyWith({int? sets, int? repsPerSet, int? restSeconds}) {
    return WorkoutConfig(
      exercise: exercise,
      sets: sets ?? this.sets,
      repsPerSet: repsPerSet ?? this.repsPerSet,
      restSeconds: restSeconds ?? this.restSeconds,
    );
  }
}

/// 한 세트 결과.
class SetResult {
  const SetResult({
    required this.setNumber,
    required this.reps,
    required this.validReps,
    required this.avgAccuracy,
    required this.duration,
  });

  final int setNumber;
  final int reps;
  final int validReps;
  final double avgAccuracy; // 0~100
  final Duration duration;

  double get validRatio => reps == 0 ? 0 : validReps / reps;
}

/// 전체 운동 종료 후 집계.
class WorkoutResult {
  const WorkoutResult({
    required this.config,
    required this.setResults,
    required this.score,
    required this.totalDuration,
  });

  final WorkoutConfig config;
  final List<SetResult> setResults;
  final HelpyScore score;
  final Duration totalDuration;

  int get totalReps =>
      setResults.fold(0, (sum, s) => sum + s.reps);

  int get totalValidReps =>
      setResults.fold(0, (sum, s) => sum + s.validReps);
}

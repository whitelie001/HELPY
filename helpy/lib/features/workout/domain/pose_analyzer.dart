import 'dart:async';

import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../../../core/utils/angle_calculator.dart';
import '../../../services/pose_service.dart';
import '../../../services/tts_service.dart';
import 'rep_counter.dart';

/// 종목 종류.
enum ExerciseType { squat, pushUp, deadlift }

/// 화면이 구독할 분석 결과 1프레임 단위.
class AnalysisFrame {
  const AnalysisFrame({
    required this.pose,
    required this.angle,
    required this.repEvent,
    required this.exercise,
  });

  final Pose? pose;
  final double? angle;
  final RepEvent? repEvent;
  final ExerciseType exercise;

  int get reps => repEvent?.count ?? 0;
}

/// 포즈 스트림 + 각도 계산 + 횟수 카운트 + TTS 발화를 한 번에 묶는 코디네이터.
///
/// 사용:
///   final analyzer = PoseAnalyzer(
///     poseService: poseService,
///     tts: tts,
///     exercise: ExerciseType.squat,
///   );
///   analyzer.start();
///   analyzer.frames.listen((f) { ... });
class PoseAnalyzer {
  PoseAnalyzer({
    required PoseService poseService,
    required TtsService tts,
    required this.exercise,
  })  : _poseService = poseService,
        _tts = tts,
        _counter = _counterFor(exercise);

  final PoseService _poseService;
  final TtsService _tts;
  final ExerciseType exercise;
  final RepCounter _counter;

  StreamSubscription<List<Pose>>? _sub;
  final StreamController<AnalysisFrame> _out =
      StreamController<AnalysisFrame>.broadcast();

  Stream<AnalysisFrame> get frames => _out.stream;
  int get reps => _counter.count;

  void start() {
    _sub ??= _poseService.poseStream.listen(_onPoses);
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }

  Future<void> dispose() async {
    await stop();
    await _out.close();
  }

  void reset() => _counter.reset();

  void _onPoses(List<Pose> poses) {
    if (poses.isEmpty) {
      _out.add(AnalysisFrame(
        pose: null,
        angle: null,
        repEvent: null,
        exercise: exercise,
      ));
      return;
    }
    final pose = poses.first;
    final angle = _measureAngle(pose);
    if (angle == null) {
      _out.add(AnalysisFrame(
        pose: pose,
        angle: null,
        repEvent: null,
        exercise: exercise,
      ));
      return;
    }
    final event = _counter.update(angle);
    if (event.message != null) {
      _tts.speak(event.message!);
    } else if (event.valid && event.phase == RepPhase.top && event.count > 0) {
      // 카운트 직후 발화 (top 진입 = 1회 완료 시점)
      _tts.speak('${event.count}회');
    }
    _out.add(AnalysisFrame(
      pose: pose,
      angle: angle,
      repEvent: event,
      exercise: exercise,
    ));
  }

  double? _measureAngle(Pose pose) {
    final lm = pose.landmarks;
    switch (exercise) {
      case ExerciseType.squat:
      case ExerciseType.deadlift:
        return AngleCalculator.kneeAngle(lm) ??
            AngleCalculator.kneeAngle(lm, left: false);
      case ExerciseType.pushUp:
        return AngleCalculator.elbowAngle(lm) ??
            AngleCalculator.elbowAngle(lm, left: false);
    }
  }

  static RepCounter _counterFor(ExerciseType e) {
    switch (e) {
      case ExerciseType.squat:
        return RepCounterPresets.squat();
      case ExerciseType.pushUp:
        return RepCounterPresets.pushUp();
      case ExerciseType.deadlift:
        return RepCounterPresets.deadlift();
    }
  }
}

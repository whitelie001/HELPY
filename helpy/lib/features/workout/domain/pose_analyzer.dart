import 'dart:async';

import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../../../core/utils/angle_calculator.dart';
import '../../../services/pose_service.dart';
import '../../../services/tts_service.dart';
import 'rep_counter.dart';

/// 종목 종류.
enum ExerciseType { squat, pushUp, deadlift }

/// 화면이 구독할 분석 결과 1프레임.
class AnalysisFrame {
  const AnalysisFrame({
    required this.pose,
    required this.angle,
    required this.repEvent,
    required this.exercise,
    required this.accuracyAvg,
  });

  final Pose? pose;
  final double? angle;
  final RepEvent? repEvent;
  final ExerciseType exercise;

  /// 지금까지 측정된 동작 정확도 평균(0~100).
  final double accuracyAvg;

  int get reps => repEvent?.count ?? 0;
  int get totalAttempts => repEvent?.totalAttempts ?? 0;
}

/// 종목별 기준 최저점 각도(스쿼트 무릎 90° 등).
double _bottomAngleFor(ExerciseType e) {
  switch (e) {
    case ExerciseType.squat:
    case ExerciseType.pushUp:
    case ExerciseType.deadlift:
      return 90;
  }
}

/// 포즈 스트림 + 각도 + 횟수 + TTS + 정확도 집계 코디네이터.
class PoseAnalyzer {
  PoseAnalyzer({
    required PoseService poseService,
    required TtsService tts,
    required this.exercise,
  })  : _poseService = poseService,
        _tts = tts,
        _counter = _counterFor(exercise),
        _bottomAngle = _bottomAngleFor(exercise);

  final PoseService _poseService;
  final TtsService _tts;
  final ExerciseType exercise;
  final RepCounter _counter;
  final double _bottomAngle;

  StreamSubscription<List<Pose>>? _sub;
  final StreamController<AnalysisFrame> _out =
      StreamController<AnalysisFrame>.broadcast();

  double _accuracySum = 0;
  int _accuracySamples = 0;
  RepPhase _prevPhase = RepPhase.top;

  Stream<AnalysisFrame> get frames => _out.stream;
  int get reps => _counter.count;
  int get totalAttempts => _counter.totalAttempts;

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

  void reset() {
    _counter.reset();
    _accuracySum = 0;
    _accuracySamples = 0;
    _prevPhase = RepPhase.top;
  }

  double get _accuracyAvg =>
      _accuracySamples == 0 ? 0 : _accuracySum / _accuracySamples;

  void _onPoses(List<Pose> poses) {
    if (poses.isEmpty) {
      _out.add(AnalysisFrame(
        pose: null,
        angle: null,
        repEvent: null,
        exercise: exercise,
        accuracyAvg: _accuracyAvg,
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
        accuracyAvg: _accuracyAvg,
      ));
      return;
    }
    final event = _counter.update(angle);

    // 최저점 진입 순간에 정확도 1회 샘플링 (descending → bottom 또는 ascending → bottom).
    if (_prevPhase != RepPhase.bottom && event.phase == RepPhase.bottom) {
      final acc = AngleCalculator.accuracyScore(
        targetAngle: _bottomAngle,
        measuredAngle: angle,
      );
      _accuracySum += acc;
      _accuracySamples++;
    }
    _prevPhase = event.phase;

    if (event.message != null) {
      _tts.speak(event.message!);
    } else if (event.valid &&
        event.phase == RepPhase.top &&
        event.count > 0) {
      _tts.speak('${event.count}회');
    }

    _out.add(AnalysisFrame(
      pose: pose,
      angle: angle,
      repEvent: event,
      exercise: exercise,
      accuracyAvg: _accuracyAvg,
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

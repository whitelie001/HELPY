import 'dart:async';

import '../../../core/utils/score_calculator.dart';
import '../../../services/tts_service.dart';
import '../data/workout_model.dart';

/// 세션 단계.
enum SessionPhase { ready, exercising, resting, completed }

/// UI가 구독할 세션 상태 1프레임.
class SessionState {
  const SessionState({
    required this.phase,
    required this.currentSet,
    required this.repsInSet,
    required this.targetReps,
    required this.restRemaining,
    this.result,
  });

  final SessionPhase phase;
  final int currentSet;
  final int repsInSet;
  final int targetReps;
  final Duration restRemaining;

  /// completed 단계일 때만 채워진다.
  final WorkoutResult? result;

  bool get isExercising => phase == SessionPhase.exercising;
  bool get isResting => phase == SessionPhase.resting;
  bool get isCompleted => phase == SessionPhase.completed;
}

/// 세트 루프 + 휴식 타이머 + 결과 집계.
///
/// 사용 패턴:
///   final session = WorkoutSession(config: cfg, tts: tts);
///   session.start();
///   session.states.listen((s) => setState(...));
///
///   // PoseAnalyzer.frames 구독해서 매 frame마다:
///   session.recordFrame(reps: f.reps, accuracy: ..., valid: ...);
class WorkoutSession {
  WorkoutSession({
    required this.config,
    required TtsService tts,
  }) : _tts = tts;

  final WorkoutConfig config;
  final TtsService _tts;

  final StreamController<SessionState> _states =
      StreamController<SessionState>.broadcast();
  Stream<SessionState> get states => _states.stream;

  final List<SetResult> _setResults = [];
  int _currentSet = 1;
  int _setStartReps = 0; // 세트 시작 시점의 분석기 누적 횟수
  int _setStartValidReps = 0;
  double _accuracySum = 0;
  int _accuracySamples = 0;
  DateTime? _setStartedAt;
  DateTime? _sessionStartedAt;

  Timer? _restTicker;
  int _restRemainingSec = 0;

  SessionPhase _phase = SessionPhase.ready;
  int _lastReps = 0;
  int _lastValidReps = 0;

  void start() {
    _sessionStartedAt = DateTime.now();
    _beginSet();
  }

  void _beginSet() {
    _phase = SessionPhase.exercising;
    _setStartReps = _lastReps;
    _setStartValidReps = _lastValidReps;
    _accuracySum = 0;
    _accuracySamples = 0;
    _setStartedAt = DateTime.now();
    _tts.speak('${_currentSet}세트 시작', interrupt: true);
    _emit();
  }

  /// PoseAnalyzer가 주는 매 frame을 흘려넣는다.
  /// 누적 횟수([reps])가 목표 도달 시 자동으로 세트 종료/휴식 진입.
  void recordFrame({
    required int reps,
    required int validReps,
    double? accuracy,
  }) {
    _lastReps = reps;
    _lastValidReps = validReps;

    if (accuracy != null) {
      _accuracySum += accuracy;
      _accuracySamples++;
    }

    if (_phase != SessionPhase.exercising) return;

    // 세트 완료 판정은 "유효 횟수" 기준 — 부분 동작은 카운트되지 않는다.
    final validInSet = validReps - _setStartValidReps;
    if (validInSet >= config.repsPerSet) {
      _completeSet();
    } else {
      _emit();
    }
  }

  void _completeSet() {
    final repsInSet = _lastReps - _setStartReps;
    final validInSet = _lastValidReps - _setStartValidReps;
    final avgAcc =
        _accuracySamples == 0 ? 0.0 : _accuracySum / _accuracySamples;
    final duration = _setStartedAt == null
        ? Duration.zero
        : DateTime.now().difference(_setStartedAt!);

    _setResults.add(SetResult(
      setNumber: _currentSet,
      reps: repsInSet,
      validReps: validInSet,
      avgAccuracy: avgAcc,
      duration: duration,
    ));

    if (_currentSet >= config.sets) {
      _complete();
      return;
    }

    _phase = SessionPhase.resting;
    _restRemainingSec = config.restSeconds;
    _tts.speak('${_currentSet}세트 완료. ${config.restSeconds}초 휴식.',
        interrupt: true);
    _restTicker?.cancel();
    _restTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      _restRemainingSec--;
      if (_restRemainingSec <= 0) {
        _restTicker?.cancel();
        _currentSet++;
        _beginSet();
      } else {
        if (_restRemainingSec == 3) _tts.speak('3');
        if (_restRemainingSec == 2) _tts.speak('2');
        if (_restRemainingSec == 1) _tts.speak('1');
        _emit();
      }
    });
    _emit();
  }

  void _complete() {
    _phase = SessionPhase.completed;
    final totalDuration = _sessionStartedAt == null
        ? Duration.zero
        : DateTime.now().difference(_sessionStartedAt!);

    final totalReps = _setResults.fold<int>(0, (s, r) => s + r.reps);
    final totalValid =
        _setResults.fold<int>(0, (s, r) => s + r.validReps);
    final accAvg = _setResults.isEmpty
        ? 0.0
        : _setResults.map((r) => r.avgAccuracy).reduce((a, b) => a + b) /
            _setResults.length;
    final validRatio = totalReps == 0 ? 0.0 : totalValid / totalReps;
    final tp = ScoreCalculator.throughputScore(
      actualReps: totalReps,
      targetReps: config.sets * config.repsPerSet,
    );
    final score = ScoreCalculator.calculate(
      accuracyAvg: accAvg,
      validRepRatio: validRatio,
      throughputScore: tp,
    );

    _tts.speak('운동 완료. ${score.grade}등급, ${score.score.toInt()}점.',
        interrupt: true);

    _emit(result: WorkoutResult(
      config: config,
      setResults: List.unmodifiable(_setResults),
      score: score,
      totalDuration: totalDuration,
    ));
  }

  void _emit({WorkoutResult? result}) {
    if (_states.isClosed) return;
    _states.add(SessionState(
      phase: _phase,
      currentSet: _currentSet,
      repsInSet: _lastValidReps - _setStartValidReps,
      targetReps: config.repsPerSet,
      restRemaining: Duration(seconds: _restRemainingSec),
      result: result,
    ));
  }

  Future<void> dispose() async {
    _restTicker?.cancel();
    await _states.close();
  }
}

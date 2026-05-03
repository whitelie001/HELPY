/// 동작 단계: 서있음(top) → 내려가는 중 → 최저점(bottom) → 올라오는 중 → 서있음.
enum RepPhase { top, descending, bottom, ascending }

/// 횟수 카운트 결과 + 동작 품질.
class RepEvent {
  const RepEvent({
    required this.count,
    required this.totalAttempts,
    required this.phase,
    required this.angle,
    required this.valid,
    this.message,
  });

  /// 유효 반복 누적 (최저점 도달한 것만).
  final int count;

  /// 시도 총합 (top→top 사이클 전부, 부분 동작 포함).
  final int totalAttempts;

  final RepPhase phase;
  final double angle;

  /// 기준 각도 ±tolerance 안에 들어왔는지 여부.
  /// false면 "부분 동작" — count는 증가하지 않지만 totalAttempts는 증가.
  final bool valid;

  /// 음성 피드백용 안내 문구. (예: "더 깊이 앉으세요")
  final String? message;
}

/// 단일 관절 각도(예: 무릎)의 흐름을 보고 1회 반복(rep)을 계수한다.
///
/// 상태 머신:
///   top(angle ≥ topAngle)
///     → descending (각도 감소)
///       → bottom 진입 (angle ≤ bottomAngle ± tolerance)
///         → ascending (각도 증가)
///           → top 복귀 시 1 rep 카운트
///
/// 히스테리시스를 위해 [topAngle], [bottomAngle] 사이의 데드존을 둔다.
/// [bottomAngle]에 도달 못 하고 되돌아오면 invalid rep으로 처리한다.
class RepCounter {
  RepCounter({
    required this.topAngle,
    required this.bottomAngle,
    this.tolerancePercent = 15,
  })  : assert(topAngle > bottomAngle,
            'topAngle은 bottomAngle보다 커야 합니다 (펴진 각도 > 굽힌 각도)');

  /// 동작 시작/종료 기준 — 거의 다 편 상태의 각도. (예: 스쿼트 무릎 ≈ 170°)
  final double topAngle;

  /// 최저점 기준 각도. (예: 스쿼트 무릎 ≈ 90°)
  final double bottomAngle;

  /// 각도 허용 오차 (%). 기본 15%.
  final double tolerancePercent;

  int _count = 0;
  int _totalAttempts = 0;
  RepPhase _phase = RepPhase.top;
  bool _reachedBottom = false;
  double _lastAngle = double.nan;

  int get count => _count;
  int get totalAttempts => _totalAttempts;
  RepPhase get phase => _phase;

  /// 새 각도 측정값 1개를 흘려넣는다. 카운트 변화/단계 전환은 [RepEvent]로 반환.
  RepEvent update(double angle) {
    final prev = _lastAngle.isNaN ? angle : _lastAngle;
    _lastAngle = angle;

    final bottomTolerance = bottomAngle * tolerancePercent / 100;
    final topTolerance = topAngle * tolerancePercent / 100;

    final isAtTop = angle >= (topAngle - topTolerance);
    final isAtBottom = angle <= (bottomAngle + bottomTolerance);
    final goingDown = angle < prev - 1.0;
    final goingUp = angle > prev + 1.0;

    String? message;
    var validRep = true;

    switch (_phase) {
      case RepPhase.top:
        if (goingDown && !isAtTop) {
          _phase = RepPhase.descending;
          _reachedBottom = false;
        }
        break;

      case RepPhase.descending:
        if (isAtBottom) {
          _phase = RepPhase.bottom;
          _reachedBottom = true;
        } else if (goingUp) {
          // 최저점 도달 못 하고 되돌아옴 → 부분 동작
          _phase = RepPhase.ascending;
          validRep = false;
          message = '더 깊이 내려가세요';
        }
        break;

      case RepPhase.bottom:
        if (goingUp) {
          _phase = RepPhase.ascending;
        }
        break;

      case RepPhase.ascending:
        if (isAtTop) {
          _phase = RepPhase.top;
          _totalAttempts++;
          if (_reachedBottom) {
            _count++;
          } else {
            validRep = false;
            message ??= '동작이 완전하지 않아요';
          }
          _reachedBottom = false;
        }
        break;
    }

    return RepEvent(
      count: _count,
      totalAttempts: _totalAttempts,
      phase: _phase,
      angle: angle,
      valid: validRep,
      message: message,
    );
  }

  void reset() {
    _count = 0;
    _totalAttempts = 0;
    _phase = RepPhase.top;
    _reachedBottom = false;
    _lastAngle = double.nan;
  }
}

/// 종목별 권장 기본 설정값.
class RepCounterPresets {
  const RepCounterPresets._();

  /// 스쿼트: 무릎 굴곡 90° (최저점), 170° (서있음).
  static RepCounter squat() =>
      RepCounter(topAngle: 170, bottomAngle: 90);

  /// 푸시업: 팔꿈치 굴곡 90° (최저점), 160° (펴진 상태).
  static RepCounter pushUp() =>
      RepCounter(topAngle: 160, bottomAngle: 90);

  /// 데드리프트: 고관절 각도 90° (힙힌지 최저), 170° (직립).
  static RepCounter deadlift() =>
      RepCounter(topAngle: 170, bottomAngle: 90);
}

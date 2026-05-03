import 'dart:math' as math;

import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// 관절 각도 계산 유틸리티.
///
/// BlazePose 좌표는 픽셀 단위 2D + 상대 깊이(z)지만, 헬스 동작은
/// 카메라 정면을 기준으로 분석하므로 z는 무시하고 2D 평면에서 계산한다.
class AngleCalculator {
  AngleCalculator._();

  /// 세 점이 이루는 각도(점 [b]를 꼭짓점으로 하는 ∠ABC)를 도(°) 단위로 반환.
  ///
  /// `atan2` 기반이라 acos보다 수치적으로 안정적이며, 항상 [0, 180] 범위.
  static double angleBetween(
    PoseLandmark a,
    PoseLandmark b,
    PoseLandmark c,
  ) {
    final radians = math.atan2(c.y - b.y, c.x - b.x) -
        math.atan2(a.y - b.y, a.x - b.x);
    var degrees = radians * 180.0 / math.pi;
    degrees = degrees.abs();
    if (degrees > 180.0) degrees = 360.0 - degrees;
    return degrees;
  }

  /// 두 점 사이의 유클리드 거리 (픽셀 단위).
  static double distance(PoseLandmark a, PoseLandmark b) {
    final dx = a.x - b.x;
    final dy = a.y - b.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// 측정 각도가 기준 각도 대비 얼마나 정확한지 0~100 점수로 반환.
  ///
  /// 공식: (1 - │기준 - 측정│ / 기준) × 100
  /// 음수가 나오면 0으로 보정.
  static double accuracyScore({
    required double targetAngle,
    required double measuredAngle,
  }) {
    if (targetAngle <= 0) return 0;
    final diff = (targetAngle - measuredAngle).abs();
    final score = (1 - diff / targetAngle) * 100;
    return score.clamp(0.0, 100.0);
  }

  /// 측정 각도가 기준 각도의 ±[tolerancePercent]% 허용 범위 안에 있는지 판정.
  /// 기본 허용 오차 15%.
  static bool isWithinTolerance({
    required double targetAngle,
    required double measuredAngle,
    double tolerancePercent = 15,
  }) {
    final tolerance = targetAngle * tolerancePercent / 100;
    return (measuredAngle - targetAngle).abs() <= tolerance;
  }

  // ---------------------------------------------------------------------------
  // 종목별 관절 각도 헬퍼
  // ---------------------------------------------------------------------------

  /// 무릎 굴곡 각도 — 스쿼트, 런지 등에 사용.
  /// hip-knee-ankle 세 점으로 계산.
  static double? kneeAngle(Map<PoseLandmarkType, PoseLandmark> landmarks,
      {bool left = true}) {
    final hip = landmarks[left ? PoseLandmarkType.leftHip : PoseLandmarkType.rightHip];
    final knee = landmarks[left ? PoseLandmarkType.leftKnee : PoseLandmarkType.rightKnee];
    final ankle = landmarks[left ? PoseLandmarkType.leftAnkle : PoseLandmarkType.rightAnkle];
    if (hip == null || knee == null || ankle == null) return null;
    return angleBetween(hip, knee, ankle);
  }

  /// 팔꿈치 굴곡 각도 — 푸시업, 벤치프레스 등에 사용.
  static double? elbowAngle(Map<PoseLandmarkType, PoseLandmark> landmarks,
      {bool left = true}) {
    final shoulder = landmarks[left ? PoseLandmarkType.leftShoulder : PoseLandmarkType.rightShoulder];
    final elbow = landmarks[left ? PoseLandmarkType.leftElbow : PoseLandmarkType.rightElbow];
    final wrist = landmarks[left ? PoseLandmarkType.leftWrist : PoseLandmarkType.rightWrist];
    if (shoulder == null || elbow == null || wrist == null) return null;
    return angleBetween(shoulder, elbow, wrist);
  }

  /// 고관절 각도 — 데드리프트, 힙힌지 등에 사용.
  /// shoulder-hip-knee 세 점으로 계산.
  static double? hipAngle(Map<PoseLandmarkType, PoseLandmark> landmarks,
      {bool left = true}) {
    final shoulder = landmarks[left ? PoseLandmarkType.leftShoulder : PoseLandmarkType.rightShoulder];
    final hip = landmarks[left ? PoseLandmarkType.leftHip : PoseLandmarkType.rightHip];
    final knee = landmarks[left ? PoseLandmarkType.leftKnee : PoseLandmarkType.rightKnee];
    if (shoulder == null || hip == null || knee == null) return null;
    return angleBetween(shoulder, hip, knee);
  }
}

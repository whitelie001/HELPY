/// HELPY SCORE 산출 + S/A/B/C/D 등급 매핑.
///
/// 공식 (기획서 §5-4):
///   HELPY SCORE = 정확도 × 50% + 올바른 반복 비율 × 30% + 단위시간 수행량 × 20%
class HelpyScore {
  const HelpyScore({
    required this.score,
    required this.grade,
    required this.percentile,
  });

  final double score; // 0~100
  final String grade; // S / A / B / C / D
  final int percentile; // 상위 %

  @override
  String toString() => '$grade ($score점, 상위 $percentile%)';
}

class ScoreCalculator {
  ScoreCalculator._();

  /// HELPY SCORE 계산.
  ///
  /// - [accuracyAvg]: 동작별 정확도 평균 (0~100)
  /// - [validRepRatio]: 유효 반복 / 전체 시도 (0.0~1.0)
  /// - [throughputScore]: 단위시간당 수행량 점수 (0~100). 기준치 대비 환산해 넣는다.
  static HelpyScore calculate({
    required double accuracyAvg,
    required double validRepRatio,
    required double throughputScore,
  }) {
    final acc = accuracyAvg.clamp(0.0, 100.0);
    final ratio = (validRepRatio * 100).clamp(0.0, 100.0);
    final tp = throughputScore.clamp(0.0, 100.0);

    final score = acc * 0.5 + ratio * 0.3 + tp * 0.2;
    return HelpyScore(
      score: double.parse(score.toStringAsFixed(1)),
      grade: _grade(score),
      percentile: _percentile(score),
    );
  }

  /// 단위시간 수행량 → 0~100 환산.
  /// [actualReps]: 실제 수행 횟수, [targetReps]: 같은 시간 내 기준 횟수.
  static double throughputScore({
    required int actualReps,
    required int targetReps,
  }) {
    if (targetReps <= 0) return 0;
    return (actualReps / targetReps * 100).clamp(0.0, 100.0);
  }

  static String _grade(double s) {
    if (s >= 95) return 'S';
    if (s >= 85) return 'A';
    if (s >= 75) return 'B';
    if (s >= 65) return 'C';
    return 'D';
  }

  // 기획서 §5-4 등급별 퍼센타일.
  static int _percentile(double s) {
    if (s >= 95) return 30;
    if (s >= 85) return 50;
    if (s >= 75) return 70;
    if (s >= 65) return 80;
    return 100; // 하위 20%(=상위 100% 부근)
  }
}

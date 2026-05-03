import 'package:flutter/material.dart';

import '../data/workout_model.dart';

/// 운동 종료 후 결과 리포트.
class WorkoutReportScreen extends StatelessWidget {
  const WorkoutReportScreen({super.key, required this.result});

  final WorkoutResult result;

  @override
  Widget build(BuildContext context) {
    final score = result.score;
    return Scaffold(
      appBar: AppBar(
        title: const Text('운동 완료'),
        automaticallyImplyLeading: false,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            Center(
              child: Column(
                children: [
                  Text(
                    score.grade,
                    style: TextStyle(
                      fontSize: 88,
                      fontWeight: FontWeight.bold,
                      color: _gradeColor(score.grade),
                    ),
                  ),
                  Text(
                    'HELPY SCORE  ${score.score.toStringAsFixed(1)}',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text('상위 ${score.percentile}%',
                      style: TextStyle(color: Colors.grey.shade600)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Divider(),
            _StatRow(
              label: '총 횟수',
              value: '${result.totalReps}회',
            ),
            _StatRow(
              label: '유효 횟수',
              value: '${result.totalValidReps}회',
            ),
            _StatRow(
              label: '소요 시간',
              value: _fmtDuration(result.totalDuration),
            ),
            const Divider(),
            const SizedBox(height: 8),
            const Text('세트별 결과',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: result.setResults.length,
                itemBuilder: (_, i) {
                  final s = result.setResults[i];
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(child: Text('${s.setNumber}')),
                      title: Text('${s.reps}회 · 유효 ${s.validReps}회'),
                      subtitle: Text(
                          '정확도 ${s.avgAccuracy.toStringAsFixed(0)}점 · ${_fmtDuration(s.duration)}'),
                    ),
                  );
                },
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16)),
              onPressed: () {
                Navigator.of(context).popUntil((r) => r.isFirst);
              },
              child: const Text('홈으로', style: TextStyle(fontSize: 18)),
            ),
          ],
        ),
      ),
    );
  }

  Color _gradeColor(String g) {
    switch (g) {
      case 'S':
        return Colors.amber.shade700;
      case 'A':
        return Colors.green.shade600;
      case 'B':
        return Colors.blue.shade600;
      case 'C':
        return Colors.orange.shade600;
      default:
        return Colors.grey.shade600;
    }
  }

  String _fmtDuration(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds.remainder(60);
    return m > 0 ? '${m}분 ${s}초' : '${s}초';
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 16)),
          Text(value,
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

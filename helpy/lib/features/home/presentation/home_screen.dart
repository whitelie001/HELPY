import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../workout/domain/pose_analyzer.dart';
import '../../workout/presentation/workout_setup_screen.dart';

/// 프로토타입 홈 — 종목 선택 후 운동 설정 → 카메라 세팅 → 실시간 분석.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.cameras});

  final List<CameraDescription> cameras;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('HELPY')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 24),
            const Text(
              '오늘의 운동',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _ExerciseTile(
              label: '스쿼트',
              icon: Icons.fitness_center,
              onTap: () => _start(context, ExerciseType.squat),
            ),
            _ExerciseTile(
              label: '푸시업',
              icon: Icons.accessibility_new,
              onTap: () => _start(context, ExerciseType.pushUp),
            ),
            _ExerciseTile(
              label: '데드리프트',
              icon: Icons.sports_gymnastics,
              onTap: () => _start(context, ExerciseType.deadlift),
            ),
          ],
        ),
      ),
    );
  }

  void _start(BuildContext context, ExerciseType e) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            WorkoutSetupScreen(cameras: cameras, exercise: e),
      ),
    );
  }
}

class _ExerciseTile extends StatelessWidget {
  const _ExerciseTile({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: ListTile(
        leading: Icon(icon, size: 32),
        title: Text(label, style: const TextStyle(fontSize: 18)),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../data/workout_model.dart';
import '../domain/pose_analyzer.dart';
import 'camera_setup_screen.dart';

/// 종목 선택 후 세트 / 횟수 / 휴식을 설정하는 화면.
class WorkoutSetupScreen extends StatefulWidget {
  const WorkoutSetupScreen({
    super.key,
    required this.cameras,
    required this.exercise,
  });

  final List<CameraDescription> cameras;
  final ExerciseType exercise;

  @override
  State<WorkoutSetupScreen> createState() => _WorkoutSetupScreenState();
}

class _WorkoutSetupScreenState extends State<WorkoutSetupScreen> {
  int _sets = 3;
  int _reps = 10;
  int _rest = 60;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_titleFor(widget.exercise))),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Stepper(
              label: '세트 수',
              value: _sets,
              min: 1,
              max: 10,
              onChanged: (v) => setState(() => _sets = v),
            ),
            _Stepper(
              label: '세트당 횟수',
              value: _reps,
              min: 1,
              max: 50,
              onChanged: (v) => setState(() => _reps = v),
            ),
            _Stepper(
              label: '휴식 시간(초)',
              value: _rest,
              min: 10,
              max: 300,
              step: 10,
              onChanged: (v) => setState(() => _rest = v),
            ),
            const Spacer(),
            FilledButton(
              style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 18)),
              onPressed: _start,
              child: const Text('카메라 세팅 시작',
                  style: TextStyle(fontSize: 18)),
            ),
          ],
        ),
      ),
    );
  }

  void _start() {
    final config = WorkoutConfig(
      exercise: widget.exercise,
      sets: _sets,
      repsPerSet: _reps,
      restSeconds: _rest,
    );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CameraSetupScreen(
          cameras: widget.cameras,
          config: config,
        ),
      ),
    );
  }

  String _titleFor(ExerciseType e) {
    switch (e) {
      case ExerciseType.squat:
        return '스쿼트';
      case ExerciseType.pushUp:
        return '푸시업';
      case ExerciseType.deadlift:
        return '데드리프트';
    }
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.step = 1,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final int step;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
          IconButton.outlined(
            onPressed: value > min ? () => onChanged(value - step) : null,
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
            width: 56,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 22, fontWeight: FontWeight.bold),
            ),
          ),
          IconButton.outlined(
            onPressed: value < max ? () => onChanged(value + step) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}

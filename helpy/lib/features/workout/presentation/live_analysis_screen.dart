import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../../../services/pose_service.dart';
import '../../../services/tts_service.dart';
import '../data/workout_model.dart';
import '../domain/pose_analyzer.dart';
import '../domain/workout_session.dart';
import 'skeleton_painter.dart';
import 'workout_report_screen.dart';

/// 카메라 + 포즈 + 세션 통합 분석 화면.
///
/// 흐름: WorkoutConfig를 받아 PoseAnalyzer + WorkoutSession을 동시에 가동.
/// 세트 완료 → 자동 휴식 → 다음 세트, 마지막 세트 종료 → ReportScreen 이동.
class LiveAnalysisScreen extends StatefulWidget {
  const LiveAnalysisScreen({
    super.key,
    required this.cameras,
    required this.config,
  });

  final List<CameraDescription> cameras;
  final WorkoutConfig config;

  @override
  State<LiveAnalysisScreen> createState() => _LiveAnalysisScreenState();
}

class _LiveAnalysisScreenState extends State<LiveAnalysisScreen> {
  CameraController? _camera;
  late final PoseService _poseService;
  late final TtsService _tts;
  late final PoseAnalyzer _analyzer;
  late final WorkoutSession _session;

  AnalysisFrame? _latest;
  SessionState? _sessionState;
  String? _error;
  bool _navigatedToReport = false;

  @override
  void initState() {
    super.initState();
    _poseService = PoseService();
    _tts = TtsService();
    _analyzer = PoseAnalyzer(
      poseService: _poseService,
      tts: _tts,
      exercise: widget.config.exercise,
    );
    _session = WorkoutSession(config: widget.config, tts: _tts);

    _analyzer.frames.listen((f) {
      if (!mounted) return;
      setState(() => _latest = f);
      _session.recordFrame(
        reps: f.totalAttempts,
        validReps: f.reps,
        accuracy: f.accuracyAvg,
      );
    });
    _session.states.listen(_onSessionState);

    _analyzer.start();
    _initCamera();
  }

  Future<void> _initCamera() async {
    if (widget.cameras.isEmpty) {
      setState(() => _error = '사용 가능한 카메라가 없습니다.');
      return;
    }
    final back = widget.cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => widget.cameras.first,
    );
    final controller = CameraController(
      back,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: PoseService.preferredImageFormatGroup,
    );
    try {
      await controller.initialize();
      await _tts.init();
      await controller.startImageStream(_onCameraImage);
      if (!mounted) return;
      setState(() => _camera = controller);
      _session.start();
    } catch (e) {
      setState(() => _error = '카메라 초기화 실패: $e');
    }
  }

  void _onCameraImage(CameraImage image) {
    final cam = _camera;
    if (cam == null) return;
    final rotation = _rotationFor(cam.description.sensorOrientation);
    _poseService.processFrame(image, rotation: rotation);
  }

  void _onSessionState(SessionState s) {
    if (!mounted) return;
    setState(() => _sessionState = s);
    if (s.isCompleted && s.result != null && !_navigatedToReport) {
      _navigatedToReport = true;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => WorkoutReportScreen(result: s.result!),
        ),
      );
    }
  }

  InputImageRotation _rotationFor(int sensorOrientation) {
    switch (sensorOrientation) {
      case 90:
        return InputImageRotation.rotation90deg;
      case 180:
        return InputImageRotation.rotation180deg;
      case 270:
        return InputImageRotation.rotation270deg;
      default:
        return InputImageRotation.rotation0deg;
    }
  }

  @override
  void dispose() {
    _camera?.stopImageStream();
    _camera?.dispose();
    _session.dispose();
    _analyzer.dispose();
    _poseService.dispose();
    _tts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(_titleFor(widget.config.exercise),
            style: const TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      extendBodyBehindAppBar: true,
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!,
              style: const TextStyle(color: Colors.white),
              textAlign: TextAlign.center),
        ),
      );
    }
    final cam = _camera;
    if (cam == null || !cam.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }

    final imgSize = Size(
      cam.value.previewSize?.height ?? 720,
      cam.value.previewSize?.width ?? 1280,
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        CameraPreview(cam),
        CustomPaint(
          painter: SkeletonPainter(
            pose: _latest?.pose,
            imageSize: imgSize,
            mirror:
                cam.description.lensDirection == CameraLensDirection.front,
          ),
        ),
        Positioned(
          top: kToolbarHeight + 24,
          left: 16,
          right: 16,
          child: _SessionBanner(state: _sessionState, config: widget.config),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 32,
          child: _StatsCard(frame: _latest, sessionState: _sessionState),
        ),
      ],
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

class _SessionBanner extends StatelessWidget {
  const _SessionBanner({required this.state, required this.config});
  final SessionState? state;
  final WorkoutConfig config;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final text = switch (s?.phase) {
      SessionPhase.resting =>
        '휴식 ${s!.restRemaining.inSeconds}초 — 다음 ${s.currentSet + 1}세트 준비',
      SessionPhase.completed => '운동 완료',
      _ => '${s?.currentSet ?? 1} / ${config.sets} 세트',
    };
    final isResting = s?.isResting == true;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: (isResting ? Colors.orange : Colors.green).withOpacity(0.85),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
            color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({this.frame, this.sessionState});
  final AnalysisFrame? frame;
  final SessionState? sessionState;

  @override
  Widget build(BuildContext context) {
    final repsInSet = sessionState?.repsInSet ?? 0;
    final target = sessionState?.targetReps ?? 0;
    final angle = frame?.angle;
    final phase = frame?.repEvent?.phase.name ?? '-';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.55),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _Stat(label: '횟수', value: '$repsInSet / $target'),
          _Stat(
            label: '각도',
            value: angle == null ? '-' : '${angle.toStringAsFixed(0)}°',
          ),
          _Stat(label: '단계', value: phase),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold)),
      ],
    );
  }
}

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../../../services/pose_service.dart';
import '../../../services/tts_service.dart';
import '../domain/pose_analyzer.dart';
import 'skeleton_painter.dart';

/// 실시간 자세 분석 화면 — 프로토타입 메인 무대.
///
/// 카메라 스트림 → PoseService → PoseAnalyzer → 화면(스켈레톤+카운트) + TTS
class LiveAnalysisScreen extends StatefulWidget {
  const LiveAnalysisScreen({
    super.key,
    required this.cameras,
    this.exercise = ExerciseType.squat,
  });

  final List<CameraDescription> cameras;
  final ExerciseType exercise;

  @override
  State<LiveAnalysisScreen> createState() => _LiveAnalysisScreenState();
}

class _LiveAnalysisScreenState extends State<LiveAnalysisScreen> {
  CameraController? _camera;
  late final PoseService _poseService;
  late final TtsService _tts;
  late final PoseAnalyzer _analyzer;

  AnalysisFrame? _latest;
  String? _error;

  @override
  void initState() {
    super.initState();
    _poseService = PoseService();
    _tts = TtsService();
    _analyzer = PoseAnalyzer(
      poseService: _poseService,
      tts: _tts,
      exercise: widget.exercise,
    );
    _analyzer.frames.listen((f) {
      if (mounted) setState(() => _latest = f);
    });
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
      imageFormatGroup: ImageFormatGroup.nv21,
    );
    try {
      await controller.initialize();
      await _tts.init();
      await controller.startImageStream(_onCameraImage);
      if (!mounted) return;
      setState(() => _camera = controller);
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
        title: Text(_titleFor(widget.exercise),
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
          left: 16,
          right: 16,
          bottom: 32,
          child: _StatsCard(frame: _latest),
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

class _StatsCard extends StatelessWidget {
  const _StatsCard({this.frame});
  final AnalysisFrame? frame;

  @override
  Widget build(BuildContext context) {
    final reps = frame?.reps ?? 0;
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
          _Stat(label: '횟수', value: '$reps'),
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
                fontSize: 24,
                fontWeight: FontWeight.bold)),
      ],
    );
  }
}

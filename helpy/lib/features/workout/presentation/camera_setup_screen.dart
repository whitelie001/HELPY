import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../../../services/pose_service.dart';
import '../../../services/tts_service.dart';
import '../data/workout_model.dart';
import 'live_analysis_screen.dart';
import 'skeleton_painter.dart';

/// 분석 시작 전 — 전신 감지 가이드 + 거리 안내 + 자동 카운트다운.
///
/// 구체적으로:
/// - 어깨/엉덩이/무릎/발목이 모두 likelihood 임계 이상으로 감지되면 "전신 OK"
/// - 추가로 신체 박스가 화면 세로의 60% 이상을 차지하는지 거리 가이드
/// - 조건이 [_holdFrames]프레임 연속 만족하면 3·2·1 카운트다운 후
///   LiveAnalysisScreen으로 자동 이동
class CameraSetupScreen extends StatefulWidget {
  const CameraSetupScreen({
    super.key,
    required this.cameras,
    required this.config,
  });

  final List<CameraDescription> cameras;
  final WorkoutConfig config;

  @override
  State<CameraSetupScreen> createState() => _CameraSetupScreenState();
}

class _CameraSetupScreenState extends State<CameraSetupScreen> {
  static const _holdFrames = 8; // 약 0.5~1초 (프레임 속도에 따라)
  static const _minLikelihood = 0.5;
  static const _minBodyHeightRatio = 0.55;

  CameraController? _camera;
  late final PoseService _poseService;
  late final TtsService _tts;

  Pose? _latestPose;
  String _guide = '카메라를 켜는 중…';
  int _stableCount = 0;
  int? _countdown;
  Timer? _countdownTimer;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _poseService = PoseService();
    _tts = TtsService();
    _poseService.poseStream.listen(_onPoses);
    _initCamera();
  }

  Future<void> _initCamera() async {
    if (widget.cameras.isEmpty) {
      setState(() => _guide = '사용 가능한 카메라가 없습니다.');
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
      await controller.startImageStream((img) {
        _poseService.processFrame(
          img,
          rotation: _rotationFor(controller.description.sensorOrientation),
        );
      });
      if (!mounted) return;
      setState(() {
        _camera = controller;
        _guide = '전신이 화면 안에 들어오게 서주세요';
      });
    } catch (e) {
      setState(() => _guide = '카메라 초기화 실패: $e');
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

  void _onPoses(List<Pose> poses) {
    if (!mounted || _countdown != null) return;
    if (poses.isEmpty) {
      _resetGuide('사람을 감지할 수 없어요');
      return;
    }
    final pose = poses.first;
    setState(() => _latestPose = pose);

    final lm = pose.landmarks;
    final required = const [
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.leftHip,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.leftKnee,
      PoseLandmarkType.rightKnee,
      PoseLandmarkType.leftAnkle,
      PoseLandmarkType.rightAnkle,
    ];
    for (final t in required) {
      final p = lm[t];
      if (p == null || p.likelihood < _minLikelihood) {
        _resetGuide('전신이 보이게 뒤로 물러서세요');
        return;
      }
    }

    // 거리 — 머리~발목 박스 높이가 이미지 높이 대비 충분한가
    final cam = _camera;
    if (cam == null) return;
    final imgHeight = cam.value.previewSize?.width ?? 1280; // 가로/세로 swap
    final ys = lm.values.map((e) => e.y).toList();
    final bodyHeight = ys.reduce((a, b) => a > b ? a : b) -
        ys.reduce((a, b) => a < b ? a : b);
    final ratio = bodyHeight / imgHeight;
    if (ratio < _minBodyHeightRatio) {
      _resetGuide('카메라에 더 가까이 다가오세요');
      return;
    }
    if (ratio > 0.95) {
      _resetGuide('너무 가까워요. 한 발짝 뒤로');
      return;
    }

    _stableCount++;
    if (_stableCount >= _holdFrames) {
      _startCountdown();
    } else {
      setState(() => _guide = '좋아요! 자세를 유지하세요');
    }
  }

  void _resetGuide(String msg) {
    _stableCount = 0;
    if (_guide != msg) setState(() => _guide = msg);
  }

  void _startCountdown() {
    if (_countdown != null) return;
    setState(() => _countdown = 3);
    _tts.speak('3', interrupt: true);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      final next = (_countdown ?? 1) - 1;
      if (next <= 0) {
        t.cancel();
        _navigateToAnalysis();
      } else {
        setState(() => _countdown = next);
        _tts.speak('$next');
      }
    });
  }

  void _navigateToAnalysis() {
    if (_navigated) return;
    _navigated = true;
    final cam = _camera;
    cam?.stopImageStream();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => LiveAnalysisScreen(
          cameras: widget.cameras,
          config: widget.config,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _camera?.stopImageStream();
    _camera?.dispose();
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
        title: const Text('카메라 세팅',
            style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      extendBodyBehindAppBar: true,
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final cam = _camera;
    if (cam == null || !cam.value.isInitialized) {
      return Center(
        child: Text(_guide,
            style: const TextStyle(color: Colors.white, fontSize: 16)),
      );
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
            pose: _latestPose,
            imageSize: imgSize,
            mirror:
                cam.description.lensDirection == CameraLensDirection.front,
          ),
        ),
        if (_countdown != null)
          Center(
            child: Text(
              '$_countdown',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 160,
                fontWeight: FontWeight.bold,
                shadows: [Shadow(blurRadius: 16, color: Colors.black)],
              ),
            ),
          )
        else
          Positioned(
            left: 16,
            right: 16,
            bottom: 48,
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _guide,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600),
              ),
            ),
          ),
      ],
    );
  }
}

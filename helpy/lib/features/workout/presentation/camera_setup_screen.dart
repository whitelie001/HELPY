import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../../../services/mock_pose_service.dart';
import '../../../services/permission_service.dart';
import '../../../services/pose_service.dart';
import '../../../services/pose_source.dart';
import '../../../services/tts_service.dart';
import '../data/workout_model.dart';
import 'live_analysis_screen.dart';
import 'skeleton_painter.dart';

/// 분석 시작 전 — 권한 → 전신 감지 가이드 → 거리 안내 → 자동 카운트다운.
///
/// 웹(kIsWeb)에서는 카메라/권한 단계를 모두 건너뛰고
/// MockPoseService가 즉시 안정 자세를 emit해 가이드를 통과한다.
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
  static const _holdFrames = 8;
  static const _minLikelihood = 0.5;
  static const _minBodyHeightRatio = 0.55;

  CameraController? _camera;
  CameraLensDirection _lens = CameraLensDirection.back;
  late final PoseSource _poseSource;
  late final TtsService _tts;

  Pose? _latestPose;
  String _guide = '카메라를 준비하는 중…';
  int _stableCount = 0;
  int? _countdown;
  Timer? _countdownTimer;
  bool _navigated = false;
  PermissionOutcome? _permissionOutcome;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      SystemChrome.setPreferredOrientations(
          const [DeviceOrientation.portraitUp]);
    }
    _poseSource = createPoseSource(mockMode: MockMode.stable);
    _tts = TtsService();
    _poseSource.poseStream.listen(_onPoses);
    if (kIsWeb) {
      _bootstrapWeb();
    } else {
      _bootstrapNative();
    }
  }

  Future<void> _bootstrapWeb() async {
    await _tts.init();
    if (!mounted) return;
    setState(() => _guide = '웹 데모 모드 — 자동으로 시작합니다');
  }

  Future<void> _bootstrapNative() async {
    final outcome = await PermissionService.requestCamera();
    setState(() => _permissionOutcome = outcome);
    if (outcome != PermissionOutcome.granted) return;
    await _initCamera(_lens);
  }

  Future<void> _initCamera(CameraLensDirection lens) async {
    if (widget.cameras.isEmpty) {
      setState(() => _guide = '사용 가능한 카메라가 없습니다.');
      return;
    }
    final desc = widget.cameras.firstWhere(
      (c) => c.lensDirection == lens,
      orElse: () => widget.cameras.first,
    );
    final controller = CameraController(
      desc,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: PoseService.preferredImageFormatGroup,
    );
    try {
      await controller.initialize();
      await _tts.init();
      await controller.startImageStream((img) {
        _poseSource.processFrame(
          img,
          rotation: _rotationFor(controller.description.sensorOrientation),
        );
      });
      if (!mounted) return;
      setState(() {
        _camera = controller;
        _lens = lens;
        _guide = '전신이 화면 안에 들어오게 서주세요';
      });
    } catch (e) {
      setState(() => _guide = '카메라 초기화 실패: $e');
    }
  }

  Future<void> _toggleCamera() async {
    final next = _lens == CameraLensDirection.back
        ? CameraLensDirection.front
        : CameraLensDirection.back;
    final old = _camera;
    setState(() {
      _camera = null;
      _stableCount = 0;
    });
    await old?.stopImageStream();
    await old?.dispose();
    await _initCamera(next);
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
    const required = [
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

    final imgHeight = kIsWeb
        ? MockPoseService.imageSize.height
        : (_camera?.value.previewSize?.width ?? 1280);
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

  Future<void> _navigateToAnalysis() async {
    if (_navigated) return;
    _navigated = true;
    await _camera?.stopImageStream();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => LiveAnalysisScreen(
          cameras: widget.cameras,
          config: widget.config,
          initialLens: _lens,
        ),
      ),
    );
  }

  @override
  void dispose() {
    if (!kIsWeb) {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    }
    _countdownTimer?.cancel();
    _camera?.stopImageStream();
    _camera?.dispose();
    _poseSource.dispose();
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
        actions: [
          if (!kIsWeb && _camera != null)
            IconButton(
              icon: const Icon(Icons.cameraswitch),
              tooltip: '카메라 전환',
              onPressed: _toggleCamera,
            ),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (!kIsWeb &&
        _permissionOutcome != null &&
        _permissionOutcome != PermissionOutcome.granted) {
      return _PermissionDeniedView(
        outcome: _permissionOutcome!,
        onRetry: _bootstrapNative,
      );
    }

    final imgSize = kIsWeb
        ? MockPoseService.imageSize
        : Size(
            _camera?.value.previewSize?.height ?? 720,
            _camera?.value.previewSize?.width ?? 1280,
          );

    final preview = kIsWeb
        ? const _MockBackground()
        : (_camera == null || !_camera!.value.isInitialized
            ? Center(
                child: Text(_guide,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 16)),
              )
            : CameraPreview(_camera!));

    return Stack(
      fit: StackFit.expand,
      children: [
        preview,
        CustomPaint(
          painter: SkeletonPainter(
            pose: _latestPose,
            imageSize: imgSize,
            mirror: !kIsWeb && _lens == CameraLensDirection.front,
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
        else ...[
          Positioned(
            left: 16,
            right: 16,
            bottom: 100,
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
          Positioned(
            left: 16,
            right: 16,
            bottom: 32,
            child: TextButton(
              style: TextButton.styleFrom(
                backgroundColor: Colors.white24,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _startCountdown,
              child: const Text(
                '바로 시작 (가이드 건너뛰기)',
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _MockBackground extends StatelessWidget {
  const _MockBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF1A1A1A),
      child: const Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.only(top: 100),
          child: Column(
            children: [
              Icon(Icons.web_stories, size: 56, color: Colors.white24),
              SizedBox(height: 8),
              Text('웹 데모 모드',
                  style:
                      TextStyle(color: Colors.white54, fontSize: 16)),
              Text('가짜 포즈 데이터로 흐름 검증',
                  style:
                      TextStyle(color: Colors.white38, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionDeniedView extends StatelessWidget {
  const _PermissionDeniedView({
    required this.outcome,
    required this.onRetry,
  });
  final PermissionOutcome outcome;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final permanently = outcome == PermissionOutcome.permanentlyDenied;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.videocam_off,
                size: 80, color: Colors.white70),
            const SizedBox(height: 16),
            const Text(
              '카메라 권한이 필요해요',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              permanently
                  ? '설정에서 카메라 권한을 허용해주세요.'
                  : '자세 분석을 위해 카메라 사용을 허용해주세요.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: permanently
                  ? PermissionService.openSettings
                  : onRetry,
              child: Text(permanently ? '설정 열기' : '권한 다시 요청'),
            ),
          ],
        ),
      ),
    );
  }
}

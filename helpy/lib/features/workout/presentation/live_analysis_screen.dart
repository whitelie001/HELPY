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
import '../domain/pose_analyzer.dart';
import '../domain/workout_session.dart';
import 'skeleton_painter.dart';
import 'workout_report_screen.dart';

/// 카메라 + 포즈 + 세션 통합 분석 화면.
///
/// 웹(kIsWeb)에서는 카메라 단계를 모두 건너뛰고 MockPoseService에서
/// 무릎 각도가 진동하는 가짜 시계열을 흘려서 카운트/세션을 그대로 동작시킨다.
class LiveAnalysisScreen extends StatefulWidget {
  const LiveAnalysisScreen({
    super.key,
    required this.cameras,
    required this.config,
    this.initialLens = CameraLensDirection.back,
  });

  final List<CameraDescription> cameras;
  final WorkoutConfig config;
  final CameraLensDirection initialLens;

  @override
  State<LiveAnalysisScreen> createState() => _LiveAnalysisScreenState();
}

class _LiveAnalysisScreenState extends State<LiveAnalysisScreen> {
  CameraController? _camera;
  late CameraLensDirection _lens;
  late final PoseSource _poseSource;
  late final TtsService _tts;
  late final PoseAnalyzer _analyzer;
  late final WorkoutSession _session;

  AnalysisFrame? _latest;
  SessionState? _sessionState;
  String? _error;
  bool _navigatedToReport = false;
  PermissionOutcome? _permissionOutcome;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      SystemChrome.setPreferredOrientations(
          const [DeviceOrientation.portraitUp]);
    }
    _lens = widget.initialLens;
    _poseSource = createPoseSource(mockMode: MockMode.squat);
    _tts = TtsService();
    _analyzer = PoseAnalyzer(
      poseSource: _poseSource,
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
    if (kIsWeb) {
      _bootstrapWeb();
    } else {
      _bootstrapNative();
    }
  }

  Future<void> _bootstrapWeb() async {
    await _tts.init();
    _session.start();
  }

  Future<void> _bootstrapNative() async {
    final outcome = await PermissionService.requestCamera();
    setState(() => _permissionOutcome = outcome);
    if (outcome != PermissionOutcome.granted) return;
    await _initCamera(_lens);
    if (_camera != null) _session.start();
  }

  Future<void> _initCamera(CameraLensDirection lens) async {
    if (widget.cameras.isEmpty) {
      setState(() => _error = '사용 가능한 카메라가 없습니다.');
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
      await controller.startImageStream(_onCameraImage);
      if (!mounted) return;
      setState(() {
        _camera = controller;
        _lens = lens;
      });
    } catch (e) {
      setState(() => _error = '카메라 초기화 실패: $e');
    }
  }

  Future<void> _toggleCamera() async {
    final next = _lens == CameraLensDirection.back
        ? CameraLensDirection.front
        : CameraLensDirection.back;
    final old = _camera;
    setState(() => _camera = null);
    await old?.stopImageStream();
    await old?.dispose();
    await _initCamera(next);
  }

  void _onCameraImage(CameraImage image) {
    final cam = _camera;
    if (cam == null) return;
    final rotation = _rotationFor(cam.description.sensorOrientation);
    _poseSource.processFrame(image, rotation: rotation);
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
    if (!kIsWeb) {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    }
    _camera?.stopImageStream();
    _camera?.dispose();
    _session.dispose();
    _analyzer.dispose();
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
        title: Text(_titleFor(widget.config.exercise),
            style: const TextStyle(color: Colors.white)),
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
    if (!kIsWeb &&
        (_camera == null || !_camera!.value.isInitialized)) {
      return const Center(child: CircularProgressIndicator());
    }

    final imgSize = kIsWeb
        ? MockPoseService.imageSize
        : Size(
            _camera!.value.previewSize?.height ?? 720,
            _camera!.value.previewSize?.width ?? 1280,
          );

    final preview = kIsWeb
        ? const _MockBackground()
        : CameraPreview(_camera!);

    return Stack(
      fit: StackFit.expand,
      children: [
        preview,
        CustomPaint(
          painter: SkeletonPainter(
            pose: _latest?.pose,
            imageSize: imgSize,
            mirror: !kIsWeb && _lens == CameraLensDirection.front,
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
                  style: TextStyle(color: Colors.white54, fontSize: 16)),
              Text('가짜 포즈 데이터로 흐름 검증',
                  style: TextStyle(color: Colors.white38, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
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

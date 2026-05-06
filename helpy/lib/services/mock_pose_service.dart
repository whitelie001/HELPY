import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import 'pose_source.dart';

/// 웹 데모용 가짜 [PoseSource].
///
/// 카메라/ML 없이 100ms마다 포즈를 emit한다.
/// - [MockMode.stable] : 무릎 170° (서있는 자세) 고정 — 전신 감지 가이드 통과용
/// - [MockMode.squat]  : 170° ↔ 80° 사이 삼각파 진동 — 약 3초/회 페이스
///
/// 좌표는 [imageSize] 좌표계 안에서 생성되므로 SkeletonPainter에 같은 [imageSize]를 넘기면 된다.
class MockPoseService implements PoseSource {
  MockPoseService({this.mode = MockMode.stable}) {
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      _t += 0.1;
      if (_controller.isClosed) return;
      _controller.add([_buildPose(_currentAngle())]);
    });
  }

  final MockMode mode;

  /// SkeletonPainter에 전달해야 할 가상 이미지 크기.
  static const Size imageSize = Size(640, 720);

  Timer? _timer;
  double _t = 0;
  final StreamController<List<Pose>> _controller =
      StreamController<List<Pose>>.broadcast();

  @override
  Stream<List<Pose>> get poseStream => _controller.stream;

  /// 카메라가 없는 환경이라 [processFrame]은 무시한다.
  @override
  void processFrame(CameraImage image,
      {required InputImageRotation rotation}) {}

  @override
  Future<void> dispose() async {
    _timer?.cancel();
    _timer = null;
    if (!_controller.isClosed) await _controller.close();
  }

  double _currentAngle() {
    if (mode == MockMode.stable) return 170;
    // 4초 주기 삼각파: 170° → 80° → 170°
    const period = 4.0;
    final phase = (_t % period) / period; // 0..1
    final v = phase < 0.5 ? 1 - phase * 2 : (phase - 0.5) * 2;
    return 80 + v * 90; // 80..170
  }

  Pose _buildPose(double kneeAngleDeg) {
    // 사람 형상을 imageSize(640x720) 안에 배치.
    // 무릎을 꼭짓점으로, hip-knee-ankle이 kneeAngleDeg를 이루도록 ankle을 회전시킨다.
    const shoulderY = 200.0;
    const hipY = 380.0;
    const kneeY = 530.0;
    const cx = 320.0;
    const limbHalf = 30.0;
    const ankleLen = 170.0;

    // hip-knee-ankle 각도 = kneeAngleDeg가 되도록:
    //   atan2(ankle.y-knee.y, ankle.x-knee.x) - atan2(hip.y-knee.y, hip.x-knee.x)
    // 의 절댓값이 kneeAngleDeg.
    // hip은 knee 바로 위(0,-150)이므로 atan2 = -π/2.
    // → atan2(ankleDy, ankleDx) = (kneeAngleDeg - 90)°
    final theta = (kneeAngleDeg - 90) * math.pi / 180;
    final ankleDx = math.cos(theta) * ankleLen;
    final ankleDy = math.sin(theta) * ankleLen;

    PoseLandmark lm(PoseLandmarkType type, double x, double y) =>
        PoseLandmark(type: type, x: x, y: y, z: 0, likelihood: 0.95);

    return Pose(landmarks: {
      PoseLandmarkType.nose: lm(PoseLandmarkType.nose, cx, shoulderY - 60),
      PoseLandmarkType.leftShoulder:
          lm(PoseLandmarkType.leftShoulder, cx - 40, shoulderY),
      PoseLandmarkType.rightShoulder:
          lm(PoseLandmarkType.rightShoulder, cx + 40, shoulderY),
      PoseLandmarkType.leftElbow:
          lm(PoseLandmarkType.leftElbow, cx - 60, shoulderY + 100),
      PoseLandmarkType.rightElbow:
          lm(PoseLandmarkType.rightElbow, cx + 60, shoulderY + 100),
      PoseLandmarkType.leftWrist:
          lm(PoseLandmarkType.leftWrist, cx - 70, shoulderY + 200),
      PoseLandmarkType.rightWrist:
          lm(PoseLandmarkType.rightWrist, cx + 70, shoulderY + 200),
      PoseLandmarkType.leftHip:
          lm(PoseLandmarkType.leftHip, cx - limbHalf, hipY),
      PoseLandmarkType.rightHip:
          lm(PoseLandmarkType.rightHip, cx + limbHalf, hipY),
      PoseLandmarkType.leftKnee:
          lm(PoseLandmarkType.leftKnee, cx - limbHalf, kneeY),
      PoseLandmarkType.rightKnee:
          lm(PoseLandmarkType.rightKnee, cx + limbHalf, kneeY),
      PoseLandmarkType.leftAnkle: lm(
          PoseLandmarkType.leftAnkle, cx - limbHalf + ankleDx, kneeY + ankleDy),
      PoseLandmarkType.rightAnkle: lm(PoseLandmarkType.rightAnkle,
          cx + limbHalf + ankleDx, kneeY + ankleDy),
    });
  }
}

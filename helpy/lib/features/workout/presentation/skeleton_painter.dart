import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// 카메라 프리뷰 위에 BlazePose 33개 관절 + 뼈대 라인을 그린다.
///
/// MLKit이 반환하는 좌표는 원본 이미지(픽셀) 기준이라 화면 사이즈에 맞춰
/// 스케일링이 필요하다. 전면 카메라일 경우 좌우 반전 처리도 해준다.
class SkeletonPainter extends CustomPainter {
  SkeletonPainter({
    required this.pose,
    required this.imageSize,
    this.mirror = false,
  });

  final Pose? pose;
  final Size imageSize;
  final bool mirror;

  static const _bones = <List<PoseLandmarkType>>[
    // 몸통
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder],
    [PoseLandmarkType.leftHip, PoseLandmarkType.rightHip],
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip],
    [PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip],
    // 좌측 팔
    [PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow],
    [PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist],
    // 우측 팔
    [PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow],
    [PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist],
    // 좌측 다리
    [PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee],
    [PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle],
    // 우측 다리
    [PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee],
    [PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final pose = this.pose;
    if (pose == null) return;

    final scaleX = size.width / imageSize.width;
    final scaleY = size.height / imageSize.height;

    final dotPaint = Paint()
      ..color = Colors.greenAccent
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    final bonePaint = Paint()
      ..color = Colors.greenAccent.withOpacity(0.8)
      ..strokeWidth = 3;

    Offset toCanvas(PoseLandmark lm) {
      final x = mirror
          ? size.width - lm.x * scaleX
          : lm.x * scaleX;
      return Offset(x, lm.y * scaleY);
    }

    for (final bone in _bones) {
      final a = pose.landmarks[bone[0]];
      final b = pose.landmarks[bone[1]];
      if (a == null || b == null) continue;
      canvas.drawLine(toCanvas(a), toCanvas(b), bonePaint);
    }
    for (final lm in pose.landmarks.values) {
      canvas.drawCircle(toCanvas(lm), 4, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant SkeletonPainter old) =>
      old.pose != pose ||
      old.imageSize != imageSize ||
      old.mirror != mirror;
}

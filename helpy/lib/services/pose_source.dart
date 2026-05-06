import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import 'mock_pose_service.dart';
import 'pose_service.dart';

/// 포즈 소스 동작 모드.
/// - [stable]: 정적 자세 (CameraSetup 전신 감지 통과용)
/// - [squat]: 무릎 각도가 170°↔80° 사이를 진동 (LiveAnalysis 카운트 데모용)
enum MockMode { stable, squat }

/// 포즈 데이터 공급원 추상화.
///
/// - 네이티브: [PoseService] (ML Kit BlazePose)
/// - 웹: [MockPoseService] (가짜 시계열)
abstract class PoseSource {
  Stream<List<Pose>> get poseStream;

  /// 카메라 프레임 1장을 처리. Mock 구현은 무시.
  void processFrame(CameraImage image, {required InputImageRotation rotation});

  Future<void> dispose();
}

/// 환경에 맞는 [PoseSource]를 반환.
/// 웹이면 [MockPoseService], 아니면 실제 [PoseService].
PoseSource createPoseSource({MockMode mockMode = MockMode.squat}) {
  if (kIsWeb) return MockPoseService(mode: mockMode);
  return PoseService();
}

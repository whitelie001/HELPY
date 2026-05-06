import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import 'pose_source.dart';

/// MediaPipe BlazePose 기반 관절 인식 서비스.
///
/// 카메라 프레임(`CameraImage`)을 받아 33개 관절 좌표를 추출한다.
/// 결과는 [poseStream]으로 브로드캐스트되며, 화면/분석 레이어가 구독한다.
///
/// 실시간 분석은 기기 내(on-device)에서 수행한다 — 서버 왕복 없음.
///
/// ## 플랫폼별 이미지 포맷
/// - **Android**: NV21 (YUV) — 카메라 컨트롤러를 [ImageFormatGroup.nv21]로 연다.
///   세 plane(Y, U, V)을 순차 결합해서 ML Kit에 전달.
/// - **iOS**: BGRA8888 — [ImageFormatGroup.bgra8888]로 연다.
///   단일 plane이라 그대로 ML Kit에 전달.
class PoseService implements PoseSource {
  PoseService({PoseDetectorOptions? options})
      : _detector = PoseDetector(
          options: options ??
              PoseDetectorOptions(
                mode: PoseDetectionMode.stream,
                model: PoseDetectionModel.base,
              ),
        );

  /// 호출자가 `CameraController`를 만들 때 사용해야 하는 권장 포맷.
  /// 안드로이드는 NV21, iOS는 BGRA8888.
  static ImageFormatGroup get preferredImageFormatGroup {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return ImageFormatGroup.bgra8888;
    }
    return ImageFormatGroup.nv21;
  }

  final PoseDetector _detector;
  final StreamController<List<Pose>> _controller =
      StreamController<List<Pose>>.broadcast();

  bool _busy = false;
  bool _disposed = false;

  /// 감지된 관절 결과 스트림.
  @override
  Stream<List<Pose>> get poseStream => _controller.stream;

  /// 카메라 프레임 1장을 분석한다.
  ///
  /// 직전 프레임 처리가 끝나지 않았다면 드랍한다 (백프레셔).
  /// 카메라 컨트롤러의 회전값을 [rotation]으로 전달해야 좌표가 정렬된다.
  @override
  Future<void> processFrame(
    CameraImage image, {
    required InputImageRotation rotation,
  }) async {
    if (_disposed || _busy) return;
    _busy = true;
    try {
      final input = _toInputImage(image, rotation);
      if (input == null) return;
      final poses = await _detector.processImage(input);
      if (!_controller.isClosed) _controller.add(poses);
    } catch (e, st) {
      debugPrint('PoseService.processFrame error: $e\n$st');
    } finally {
      _busy = false;
    }
  }

  InputImage? _toInputImage(CameraImage image, InputImageRotation rotation) {
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (format == null) return null;

    // iOS BGRA는 single-plane, Android NV21은 multi-plane → 결합.
    final Uint8List bytes;
    final int bytesPerRow;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      bytes = image.planes.first.bytes;
      bytesPerRow = image.planes.first.bytesPerRow;
    } else {
      bytes = _concatPlanes(image.planes);
      bytesPerRow = image.planes.first.bytesPerRow;
    }

    final metadata = InputImageMetadata(
      size: Size(image.width.toDouble(), image.height.toDouble()),
      rotation: rotation,
      format: format,
      bytesPerRow: bytesPerRow,
    );
    return InputImage.fromBytes(bytes: bytes, metadata: metadata);
  }

  Uint8List _concatPlanes(List<Plane> planes) {
    final totalBytes = planes.fold<int>(0, (sum, p) => sum + p.bytes.length);
    final out = Uint8List(totalBytes);
    var offset = 0;
    for (final p in planes) {
      out.setRange(offset, offset + p.bytes.length, p.bytes);
      offset += p.bytes.length;
    }
    return out;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _detector.close();
    await _controller.close();
  }
}

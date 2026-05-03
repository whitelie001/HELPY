import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// MediaPipe BlazePose 기반 관절 인식 서비스.
///
/// 카메라 프레임(`CameraImage`)을 받아 33개 관절 좌표를 추출한다.
/// 결과는 [poseStream]으로 브로드캐스트되며, 화면/분석 레이어가 구독한다.
///
/// 실시간 분석은 기기 내(on-device)에서 수행한다 — 서버 왕복 없음.
class PoseService {
  PoseService({PoseDetectorOptions? options})
      : _detector = PoseDetector(
          options: options ??
              PoseDetectorOptions(
                mode: PoseDetectionMode.stream,
                model: PoseDetectionModel.base,
              ),
        );

  final PoseDetector _detector;
  final StreamController<List<Pose>> _controller =
      StreamController<List<Pose>>.broadcast();

  bool _busy = false;
  bool _disposed = false;

  /// 감지된 관절 결과 스트림.
  Stream<List<Pose>> get poseStream => _controller.stream;

  /// 카메라 프레임 1장을 분석한다.
  ///
  /// 직전 프레임 처리가 끝나지 않았다면 드랍한다 (백프레셔).
  /// 카메라 컨트롤러의 회전값을 [rotation]으로 전달해야 좌표가 정렬된다.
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

    final bytes = _concatPlanes(image.planes);
    final metadata = InputImageMetadata(
      size: Size(image.width.toDouble(), image.height.toDouble()),
      rotation: rotation,
      format: format,
      bytesPerRow: image.planes.first.bytesPerRow,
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

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _detector.close();
    await _controller.close();
  }
}

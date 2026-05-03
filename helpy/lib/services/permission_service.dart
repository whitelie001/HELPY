import 'package:permission_handler/permission_handler.dart';

/// 권한 요청 결과.
enum PermissionOutcome {
  granted,
  denied, // 다시 요청 가능
  permanentlyDenied, // 설정으로 보내야 함
}

/// 카메라/마이크 등 런타임 권한 요청을 한 곳에서 관리.
class PermissionService {
  PermissionService._();

  /// 카메라 권한 요청. 이미 허용돼있으면 즉시 granted 반환.
  static Future<PermissionOutcome> requestCamera() =>
      _request(Permission.camera);

  static Future<PermissionOutcome> _request(Permission p) async {
    final status = await p.status;
    if (status.isGranted) return PermissionOutcome.granted;
    if (status.isPermanentlyDenied) {
      return PermissionOutcome.permanentlyDenied;
    }

    final result = await p.request();
    if (result.isGranted) return PermissionOutcome.granted;
    if (result.isPermanentlyDenied) {
      return PermissionOutcome.permanentlyDenied;
    }
    return PermissionOutcome.denied;
  }

  /// 권한이 영구 거부됐을 때 사용자를 OS 설정 화면으로 보낸다.
  static Future<bool> openSettings() => openAppSettings();
}

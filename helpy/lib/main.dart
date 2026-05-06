import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'features/home/presentation/home_screen.dart';

late List<CameraDescription> _cameras;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    // 웹은 Mock 모드라 카메라 enumerate 불필요.
    _cameras = const [];
  } else {
    try {
      _cameras = await availableCameras();
    } catch (_) {
      _cameras = const [];
    }
  }
  runApp(const HelpyApp());
}

class HelpyApp extends StatelessWidget {
  const HelpyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HELPY',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.green,
      ),
      home: HomeScreen(cameras: _cameras),
    );
  }
}

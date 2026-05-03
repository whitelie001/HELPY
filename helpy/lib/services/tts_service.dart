import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// 한국어 TTS 음성 피드백 서비스.
///
/// 실시간 자세 분석 중 짧은 안내 문구를 출력하는 데 쓴다.
/// 같은 메시지가 연달아 들어오면 중복 발화를 막기 위해 [_throttleDuration] 동안 무시한다.
class TtsService {
  TtsService({Duration throttle = const Duration(seconds: 2)})
      : _throttleDuration = throttle;

  final FlutterTts _tts = FlutterTts();
  final Duration _throttleDuration;

  bool _initialized = false;
  String? _lastMessage;
  DateTime? _lastSpokenAt;

  Future<void> init({
    String language = 'ko-KR',
    double rate = 0.5,
    double pitch = 1.0,
    double volume = 1.0,
  }) async {
    if (_initialized) return;
    try {
      await _tts.setLanguage(language);
      await _tts.setSpeechRate(rate);
      await _tts.setPitch(pitch);
      await _tts.setVolume(volume);
      // 새 발화가 오면 직전 발화를 끊고 즉시 출력 — 실시간 피드백에 적합.
      await _tts.awaitSpeakCompletion(false);
      _initialized = true;
    } catch (e, st) {
      debugPrint('TtsService.init error: $e\n$st');
    }
  }

  /// 안내 문구 발화. 동일 메시지를 짧은 간격으로 반복하면 무시한다.
  /// [interrupt]가 true면 직전 발화를 중단하고 바로 발화.
  Future<void> speak(String message, {bool interrupt = false}) async {
    if (!_initialized) await init();
    if (message.trim().isEmpty) return;

    final now = DateTime.now();
    final isDuplicate = message == _lastMessage &&
        _lastSpokenAt != null &&
        now.difference(_lastSpokenAt!) < _throttleDuration;
    if (isDuplicate) return;

    _lastMessage = message;
    _lastSpokenAt = now;

    if (interrupt) await _tts.stop();
    await _tts.speak(message);
  }

  Future<void> stop() async {
    await _tts.stop();
  }

  Future<void> dispose() async {
    await _tts.stop();
  }
}

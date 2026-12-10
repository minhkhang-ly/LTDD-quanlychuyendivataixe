import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:vibration/vibration.dart';

class AlertService {
  AlertService({this.enableHardware = true, this.enableVoiceAlert = true});

  final bool enableHardware;
  bool enableVoiceAlert;
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;

  Future<void> init() async {
    if (!enableHardware || _initialized) return;
    _initialized = true;
    try {
      await _tts.setLanguage('vi-VN');
      await _tts.setSpeechRate(0.5);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(false);
    } catch (e) {
      debugPrint('AlertService init error: $e');
    }
  }

  Future<void> alertHarshBrake() async {
    await _vibrate(duration: 450);
    await _speak('Cảnh báo phanh gấp');
  }

  Future<void> alertSharpTurn() async {
    await _vibrate(duration: 250);
    await _speak('Cảnh báo cua gắt');
  }

  Future<void> alertSosCountdownTick(int secondsRemaining) async {
    await _vibrate(duration: 600);
    if (secondsRemaining == 10 ||
        secondsRemaining == 7 ||
        secondsRemaining == 4 ||
        secondsRemaining == 2) {
      await _speak('Cảnh báo va chạm mạnh! Hủy trong $secondsRemaining giây');
    }
  }

  Future<void> alertSosDispatched() async {
    await _vibratePattern(const [0, 500, 200, 500, 200, 500]);
    await _speak('Đã gửi tín hiệu cứu hộ khẩn cấp');
  }

  Future<void> stopAll() async {
    if (!enableHardware) return;
    try {
      await _tts.stop();
    } catch (e) {
      debugPrint('TTS stop error: $e');
    }
    try {
      await Vibration.cancel();
    } catch (e) {
      debugPrint('Vibration cancel error: $e');
    }
  }

  Future<void> _speak(String message) async {
    if (!enableHardware || !enableVoiceAlert) return;
    try {
      await init();
      await _tts.stop();
      await _tts.speak(message);
    } catch (e) {
      debugPrint('TTS speak error: $e');
    }
  }

  Future<void> _vibrate({required int duration}) async {
    if (!enableHardware) return;
    try {
      final hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        await Vibration.vibrate(duration: duration);
      }
    } catch (e) {
      debugPrint('Vibration error: $e');
    }
  }

  Future<void> _vibratePattern(List<int> pattern) async {
    if (!enableHardware) return;
    try {
      final hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        await Vibration.vibrate(pattern: pattern);
      }
    } catch (e) {
      debugPrint('Vibration pattern error: $e');
    }
  }
}

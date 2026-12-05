import 'package:speech_to_text/speech_to_text.dart';
import 'package:flutter_tts/flutter_tts.dart';

class VoiceService {
  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _ready = false;
  String _last = '';

  Future<void> init() async {
    _ready = await _stt.initialize(onResult: (r) => _last = r.recognizedWords);
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.5);
  }

  Future<bool> start() async {
    if (!_ready) _ready = await _stt.initialize(onResult: (r) => _last = r.recognizedWords);
    if (!_ready) return false;
    _last = '';
    await _stt.listen(partialResults: true);
    return true;
  }

  Future<String> stop() async {
    await _stt.stop();
    return _last.trim();
  }

  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    await _tts.stop();
    await _tts.speak(text);
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

class TtsService {
  static final TtsService _instance = TtsService._internal();
  factory TtsService() => _instance;

  final FlutterTts _tts = FlutterTts();
  String _currentLang = 'en-US';
  Function()? _onCompletionHandler;
  bool _isInitialized = false;
  bool _isSpeaking = false;

  TtsService._internal() {
    _initTts();
  }

  void _initTts() async {
    if (_isInitialized) return;
    try {
      if (!kIsWeb) {
        await _tts.setSharedInstance(true);
        await _tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.ambient,
          [
            IosTextToSpeechAudioCategoryOptions.allowBluetooth,
            IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
            IosTextToSpeechAudioCategoryOptions.mixWithOthers,
          ],
          IosTextToSpeechAudioMode.spokenAudio,
        );
      }
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.9); // More natural speed (0.9 instead of 0.5)
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);

      _tts.setCompletionHandler(() {
        _isSpeaking = false;
        if (_onCompletionHandler != null) {
          _onCompletionHandler!();
        }
      });
      _tts.setCancelHandler(() {
        _isSpeaking = false;
        if (_onCompletionHandler != null) {
          _onCompletionHandler!();
        }
      });
      _tts.setErrorHandler((_) {
        _isSpeaking = false;
        if (_onCompletionHandler != null) {
          _onCompletionHandler!();
        }
      });
      _tts.setPauseHandler(() {
        _isSpeaking = false;
      });
      _tts.setContinueHandler(() {
        _isSpeaking = true;
      });
      _isInitialized = true;
    } catch (e) {
      if (kDebugMode) debugPrint('TTS init error: $e');
    }
  }

  void setCompletionCallback(Function()? callback) {
    _onCompletionHandler = callback;
  }

  bool get isSpeaking => _isSpeaking;

  Future<void> speakNow(String text, {double pitch = 1.0, double rate = 0.9, String language = 'English'}) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) {
      if (_onCompletionHandler != null) _onCompletionHandler!();
      return;
    }

    try {
      final targetLang = (language == 'Hindi' || language == 'Hinglish') ? 'hi-IN' : 'en-US';
      if (_currentLang != targetLang) {
        _currentLang = targetLang;
        await _tts.setLanguage(targetLang);
      }

      await _tts.setPitch(pitch);
      await _tts.setSpeechRate(rate);
      await _tts.setVolume(1.0);

      _isSpeaking = true;
      await _tts.speak(cleanText);
    } catch (e) {
      _isSpeaking = false;
      if (kDebugMode) debugPrint('TTS speak error: $e');
      if (_onCompletionHandler != null) _onCompletionHandler!();
    }
  }

  Future<void> speak(String text, {double pitch = 1.0, double rate = 0.9, String language = 'English'}) =>
      speakNow(text, pitch: pitch, rate: rate, language: language);

  // Speak text sentence-by-sentence for lower latency
  Future<void> speakIncremental(String text, {double pitch = 1.0, double rate = 0.9, String language = 'English'}) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) {
      if (_onCompletionHandler != null) _onCompletionHandler!();
      return;
    }

    // Split into sentences (basic sentence boundary detection)
    final sentences = _splitIntoSentences(cleanText);
    
    for (int i = 0; i < sentences.length; i++) {
      final sentence = sentences[i].trim();
      if (sentence.isEmpty) continue;
      
      await speakNow(sentence, pitch: pitch, rate: rate, language: language);
      
      // Small pause between sentences for natural flow
      if (i < sentences.length - 1) {
        await Future.delayed(const Duration(milliseconds: 200));
      }
    }
  }

  List<String> _splitIntoSentences(String text) {
    // Simple sentence splitting by punctuation
    final sentences = <String>[];
    final buffer = StringBuffer();
    
    for (int i = 0; i < text.length; i++) {
      buffer.write(text[i]);
      
      // Check for sentence-ending punctuation
      if (i > 0 && (text[i] == '.' || text[i] == '!' || text[i] == '?')) {
        // Check if it's the end of a sentence (followed by space or end of string)
        if (i == text.length - 1 || text[i + 1] == ' ' || text[i + 1] == '\n') {
          sentences.add(buffer.toString().trim());
          buffer.clear();
        }
      }
    }
    
    // Add any remaining text
    if (buffer.isNotEmpty) {
      sentences.add(buffer.toString().trim());
    }
    
    return sentences.where((s) => s.isNotEmpty).toList();
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
      _isSpeaking = false;
    } catch (e) {
      if (kDebugMode) debugPrint('TTS stop error: $e');
    }
  }

  Future<void> pause() async {
    try {
      await _tts.pause();
      _isSpeaking = false;
    } catch (e) {
      if (kDebugMode) debugPrint('TTS pause error: $e');
    }
  }
}

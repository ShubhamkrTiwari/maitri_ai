import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'sarvam_tts_service.dart';

class TtsService {
  static final TtsService _instance = TtsService._internal();
  factory TtsService() => _instance;

  final FlutterTts _tts = FlutterTts();
  final SarvamTTSService _sarvamTTS = SarvamTTSService();
  String _currentLang = 'en-US';
  Function()? _onCompletionHandler;
  bool _isInitialized = false;
  bool _isSpeaking = false;
  bool _useSarvamForHinglish = true; 
  bool _hasHindiVoice = false;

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
      await _tts.setLanguage('en-IN');
      
      // Try to select a female voice automatically if available
      try {
        final voices = await _tts.getVoices;
        if (voices != null) {
          if (kDebugMode) debugPrint('Available voices: ${voices.length}');
          bool hindiVoiceFound = false;
          for (var voice in voices) {
            final name = (voice['name'] ?? '').toString().toLowerCase();
            final locale = (voice['locale'] ?? '').toString().toLowerCase();
            if (kDebugMode) debugPrint('Voice: $name ($locale)');
            
            // Check for Hindi voice
            if (locale.contains('hi')) {
              hindiVoiceFound = true;
              if (kDebugMode) debugPrint('Hindi voice found: $name');
            }
            
            if ((locale.contains('hi') || locale.contains('en')) &&
                (name.contains('female') || name.contains('woman') || name.contains('zira') || name.contains('heera') || name.contains('kalpana') || name.contains('sara') || name.contains('natural'))) {
              await _tts.setVoice({"name": voice['name'], "locale": voice['locale']});
              if (kDebugMode) debugPrint('Selected voice: ${voice['name']} (${voice['locale']})');
              break;
            }
          }
          _hasHindiVoice = hindiVoiceFound;
          if (kDebugMode) debugPrint('Hindi voice available: $_hasHindiVoice');
        }
      } catch (e) {
        if (kDebugMode) debugPrint('Voice selection error: $e');
      }

      final double webOrMobileRate = 1.0;
      await _tts.setSpeechRate(webOrMobileRate); // Standard 1.0 speech rate
      await _tts.setPitch(1.15); // Warmer feminine pitch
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

  Future<void> speakNow(String text, {double pitch = 1.0, double rate = 1.0, String language = 'English'}) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) {
      if (_onCompletionHandler != null) _onCompletionHandler!();
      return;
    }

    try {
      // Use Sarvam AI for Hindi/Hinglish for natural pronunciation
      if (_useSarvamForHinglish && (language == 'Hindi' || language == 'Hinglish')) {
        if (kDebugMode) debugPrint('Using Sarvam AI for Hinglish TTS');
        _sarvamTTS.setCompletionCallback(_onCompletionHandler);
        final sarvamSuccess = await _sarvamTTS.speak(cleanText, language: 'hi-IN', speed: rate);
        if (sarvamSuccess) return;
        
        // If Sarvam fails, fall back to Flutter TTS
        if (kDebugMode) debugPrint('Sarvam TTS failed, falling back to Flutter TTS');
      }

      // Fallback to Flutter TTS for English or if Sarvam is disabled/failed
      final targetLang = (language == 'Hindi' || language == 'Hinglish') ? 'hi-IN' : 'en-IN';
      
      // Warn if Hindi voice is not available
      if ((language == 'Hindi' || language == 'Hinglish') && !_hasHindiVoice) {
        if (kDebugMode) debugPrint('WARNING: Hindi TTS voice not available on this device. Hindi text will be spoken in English accent.');
      }
      
      if (_currentLang != targetLang) {
        _currentLang = targetLang;
        await _tts.setLanguage(targetLang);
        
        // Try to select Hindi-specific voice when switching to Hindi
        if (language == 'Hindi' || language == 'Hinglish') {
          try {
            final voices = await _tts.getVoices;
            if (voices != null) {
              for (var voice in voices) {
                final name = (voice['name'] ?? '').toString().toLowerCase();
                final locale = (voice['locale'] ?? '').toString().toLowerCase();
                // Prioritize Hindi voices
                if (locale.contains('hi') && 
                    (name.contains('female') || name.contains('woman') || name.contains('kalpana') || name.contains('heera'))) {
                  await _tts.setVoice({"name": voice['name'], "locale": voice['locale']});
                  if (kDebugMode) debugPrint('Selected Hindi voice: ${voice['name']}');
                  break;
                }
              }
            }
          } catch (e) {
            if (kDebugMode) debugPrint('Voice selection error: $e');
          }
        }
      }

      await _tts.setPitch(pitch);
      
      // Slower speech rate for Hindi for better pronunciation
      final adjustedRate = (language == 'Hindi' || language == 'Hinglish') ? 0.85 : 1.0;
      await _tts.setSpeechRate(adjustedRate);
      
      await _tts.setVolume(1.0);
 
      _isSpeaking = true;
      await _tts.speak(cleanText);
    } catch (e) {
      _isSpeaking = false;
      if (kDebugMode) debugPrint('TTS speak error: $e');
      if (_onCompletionHandler != null) _onCompletionHandler!();
    }
  }

  Future<void> speak(String text, {double pitch = 1.0, double rate = 1.0, String language = 'English'}) =>
      speakNow(text, pitch: pitch, rate: rate, language: language);

  // Speak text sentence-by-sentence for lower latency
  Future<void> speakIncremental(String text, {double pitch = 1.0, double rate = 1.0, String language = 'English'}) async {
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
      await _sarvamTTS.stop();
      _isSpeaking = false;
    } catch (e) {
      if (kDebugMode) debugPrint('TTS stop error: $e');
    }
  }

  Future<void> pause() async {
    try {
      await _tts.pause();
      await _sarvamTTS.pause();
      _isSpeaking = false;
    } catch (e) {
      if (kDebugMode) debugPrint('TTS pause error: $e');
    }
  }

  /// Toggle Sarvam AI usage for Hinglish
  void setUseSarvamForHinglish(bool use) {
    _useSarvamForHinglish = use;
    if (kDebugMode) debugPrint('Sarvam AI for Hinglish: ${use ? "enabled" : "disabled"}');
  }
}

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';
import '../../../core/constants/app_constants.dart';

class OpenAITTSService {
  static final OpenAITTSService _instance = OpenAITTSService._internal();
  factory OpenAITTSService() => _instance;

  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isSpeaking = false;
  Function()? _onCompletionHandler;

  // OpenAI TTS voices
  static const String _defaultVoice = 'alloy'; // alloy, echo, fable, onyx, nova, shimmer
  static const String _model = 'tts-1'; // tts-1 (fast) or tts-1-hd (high quality)

  OpenAITTSService._internal() {
    _initAudioPlayer();
  }

  void _initAudioPlayer() {
    _audioPlayer.onPlayerComplete.listen((_) {
      _isSpeaking = false;
      if (_onCompletionHandler != null) {
        _onCompletionHandler!();
      }
    });
  }

  void setCompletionCallback(Function()? callback) {
    _onCompletionHandler = callback;
  }

  bool get isSpeaking => _isSpeaking;

  Future<void> speak(String text, {
    String? voice,
    double speed = 1.0,
    String language = 'English',
    bool isFemale = true,
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) {
      if (_onCompletionHandler != null) _onCompletionHandler!();
      return;
    }

    final chosenVoice = voice ?? (isFemale ? 'nova' : 'echo');

    try {
      _isSpeaking = true;
      if (kDebugMode) debugPrint('OpenAI TTS: Starting speech generation for: "$cleanText" with voice: $chosenVoice');

      // Call OpenAI TTS API with natural conversational speed
      final audioBytes = await _generateSpeech(
        text: cleanText,
        voice: chosenVoice,
        speed: 0.98,
      );

      if (audioBytes != null) {
        if (kDebugMode) debugPrint('OpenAI TTS: Audio bytes received (${audioBytes.length} bytes)');
        
        // Play directly from bytes (fully compatible on Web, Android, iOS, Desktop)
        await _audioPlayer.play(BytesSource(audioBytes));
        
        if (kDebugMode) debugPrint('OpenAI TTS: Audio playback started from bytes');
      } else {
        if (kDebugMode) debugPrint('OpenAI TTS: Failed to generate audio bytes');
        _isSpeaking = false;
        if (_onCompletionHandler != null) _onCompletionHandler!();
      }
    } catch (e) {
      _isSpeaking = false;
      if (kDebugMode) debugPrint('OpenAI TTS error: $e');
      if (_onCompletionHandler != null) _onCompletionHandler!();
    }
  }

  Future<Uint8List?> _generateSpeech({
    required String text,
    String voice = _defaultVoice,
    double speed = 1.0,
  }) async {
    try {
      const envOpenAIKey = String.fromEnvironment('OPENAI_API_KEY', defaultValue: '');
      final openAiKey = envOpenAIKey.isNotEmpty ? envOpenAIKey : AppConstants.openAiApiKey;

      if (openAiKey.isEmpty) {
        if (kDebugMode) debugPrint('OpenAI API key not found');
        return null;
      }

      final url = Uri.parse('https://api.openai.com/v1/audio/speech');
      final response = await http.post(
        url,
        headers: {
          'Authorization': 'Bearer $openAiKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'model': _model,
          'input': text,
          'voice': voice,
          'speed': speed,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return response.bodyBytes;
      } else {
        if (kDebugMode) debugPrint('OpenAI TTS API error: ${response.statusCode} - ${response.body}');
        return null;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('OpenAI TTS request error: $e');
      return null;
    }
  }

  Future<void> stop() async {
    try {
      await _audioPlayer.stop();
      _isSpeaking = false;
    } catch (e) {
      if (kDebugMode) debugPrint('Audio player stop error: $e');
    }
  }

  Future<void> pause() async {
    try {
      await _audioPlayer.pause();
      _isSpeaking = false;
    } catch (e) {
      if (kDebugMode) debugPrint('Audio player pause error: $e');
    }
  }

  Future<void> resume() async {
    try {
      await _audioPlayer.resume();
      _isSpeaking = true;
    } catch (e) {
      if (kDebugMode) debugPrint('Audio player resume error: $e');
    }
  }
}

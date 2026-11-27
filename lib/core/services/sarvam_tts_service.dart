import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';
import '../../../core/constants/app_constants.dart';

class SarvamTTSService {
  static final SarvamTTSService _instance = SarvamTTSService._internal();
  factory SarvamTTSService() => _instance;

  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isSpeaking = false;
  Function()? _onCompletionHandler;

  // Sarvam AI settings for Hinglish
  static const String _defaultVoice = 'hindi_female'; // Default Hindi voice
  static const String _apiBaseUrl = 'https://api.sarvam.ai/speech_synthesis';

  SarvamTTSService._internal() {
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

  Future<bool> speak(String text, {
    String? voice,
    String language = 'hi-IN', // Hindi-India
    double speed = 1.0,
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) {
      if (_onCompletionHandler != null) _onCompletionHandler!();
      return false;
    }

    try {
      _isSpeaking = true;
      if (kDebugMode) debugPrint('Sarvam TTS: Starting speech for: "$cleanText"');

      // Generate speech with Hinglish-optimized settings
      final audioBytes = await _generateSpeech(
        text: cleanText,
        voice: voice ?? _defaultVoice,
        language: language,
        speed: speed,
      );

      if (audioBytes != null) {
        if (kDebugMode) debugPrint('Sarvam TTS: Audio received (${audioBytes.length} bytes)');
        await _audioPlayer.play(BytesSource(audioBytes));
        if (kDebugMode) debugPrint('Sarvam TTS: Playback started');
        return true;
      } else {
        if (kDebugMode) debugPrint('Sarvam TTS: Failed to generate audio');
        _isSpeaking = false;
        if (_onCompletionHandler != null) _onCompletionHandler!();
        return false;
      }
    } catch (e) {
      _isSpeaking = false;
      if (kDebugMode) debugPrint('Sarvam TTS error: $e');
      if (_onCompletionHandler != null) _onCompletionHandler!();
      return false;
    }
  }

  Future<Uint8List?> _generateSpeech({
    required String text,
    required String voice,
    required String language,
    double speed = 1.0,
  }) async {
    try {
      const envSarvamKey = String.fromEnvironment('SARVAM_API_KEY', defaultValue: '');
      final apiKey = envSarvamKey.isNotEmpty ? envSarvamKey : AppConstants.sarvamApiKey;

      if (apiKey.isEmpty) {
        if (kDebugMode) debugPrint('Sarvam API key not found');
        return null;
      }

      // Sarvam AI TTS API endpoint
      final url = Uri.parse('$_apiBaseUrl');
      
      final response = await http.post(
        url,
        headers: {
          'X-API-KEY': apiKey,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'text': text,
          'target_language_code': language,
          'speaker_id': 'hindi_female',
          'model': 'bulbul',
          'pitch': 1.0,
          'pace': speed,
        }),
      ).timeout(const Duration(seconds: 30));

      if (kDebugMode) debugPrint('Sarvam API response: ${response.statusCode} - ${response.body}');

      if (response.statusCode == 200) {
        final jsonResponse = jsonDecode(response.body);
        // Sarvam returns base64 encoded audio
        if (jsonResponse['audio'] != null) {
          final audioBase64 = jsonResponse['audio'] as String;
          return base64Decode(audioBase64);
        }
        return response.bodyBytes;
      } else {
        if (kDebugMode) debugPrint('Sarvam API error: ${response.statusCode} - ${response.body}');
        return null;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Sarvam request error: $e');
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

import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';
import '../../../core/constants/app_constants.dart';

class ElevenLabsTTSService {
  static final ElevenLabsTTSService _instance = ElevenLabsTTSService._internal();
  factory ElevenLabsTTSService() => _instance;

  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isSpeaking = false;
  Function()? _onCompletionHandler;

  // ElevenLabs settings for Hinglish
  static const String _defaultVoice = '21m00Tcm4TlvDq8ikWAM'; // Rachel (multilingual)
  static const String _model = 'eleven_multilingual_v2'; // Best for Hinglish
  static const String _flashModel = 'eleven_flash_v2_5'; // Low latency option

  ElevenLabsTTSService._internal() {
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
    bool useFlashModel = false,
    double stability = 0.5,
    double similarityBoost = 0.75,
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) {
      if (_onCompletionHandler != null) _onCompletionHandler!();
      return;
    }

    try {
      _isSpeaking = true;
      if (kDebugMode) debugPrint('ElevenLabs TTS: Starting speech for: "$cleanText"');

      // Generate speech with Hinglish-optimized settings
      final audioBytes = await _generateSpeech(
        text: cleanText,
        voice: voice ?? _defaultVoice,
        model: useFlashModel ? _flashModel : _model,
        stability: stability,
        similarityBoost: similarityBoost,
      );

      if (audioBytes != null) {
        if (kDebugMode) debugPrint('ElevenLabs TTS: Audio received (${audioBytes.length} bytes)');
        await _audioPlayer.play(BytesSource(audioBytes));
        if (kDebugMode) debugPrint('ElevenLabs TTS: Playback started');
      } else {
        if (kDebugMode) debugPrint('ElevenLabs TTS: Failed to generate audio');
        _isSpeaking = false;
        if (_onCompletionHandler != null) _onCompletionHandler!();
      }
    } catch (e) {
      _isSpeaking = false;
      if (kDebugMode) debugPrint('ElevenLabs TTS error: $e');
      if (_onCompletionHandler != null) _onCompletionHandler!();
    }
  }

  Future<Uint8List?> _generateSpeech({
    required String text,
    required String voice,
    required String model,
    double stability = 0.5,
    double similarityBoost = 0.75,
  }) async {
    try {
      const envElevenLabsKey = String.fromEnvironment('ELEVENLABS_API_KEY', defaultValue: '');
      final apiKey = envElevenLabsKey.isNotEmpty ? envElevenLabsKey : AppConstants.elevenLabsApiKey;

      if (apiKey.isEmpty) {
        if (kDebugMode) debugPrint('ElevenLabs API key not found');
        return null;
      }

      final url = Uri.parse('https://api.elevenlabs.io/v1/text-to-speech/$voice');
      final response = await http.post(
        url,
        headers: {
          'Authorization': 'Bearer $apiKey',
          'Content-Type': 'application/json',
          'xi-api-key': apiKey,
        },
        body: jsonEncode({
          'text': text,
          'model_id': model,
          'voice_settings': {
            'stability': stability,
            'similarity_boost': similarityBoost,
            'style': 0.0,
            'use_speaker_boost': true,
          },
        }),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        return response.bodyBytes;
      } else {
        if (kDebugMode) debugPrint('ElevenLabs API error: ${response.statusCode} - ${response.body}');
        return null;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('ElevenLabs request error: $e');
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

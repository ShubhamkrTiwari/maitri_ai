import 'package:flutter/foundation.dart';
import 'package:openai_dart/openai_dart.dart';
import 'package:openai_dart/openai_dart_realtime.dart' as realtime;

class OpenAIRealtimeService {
  static final OpenAIRealtimeService _instance = OpenAIRealtimeService._internal();
  factory OpenAIRealtimeService() => _instance;

  realtime.RealtimeClient? _client;
  bool _isConnected = false;
  bool _isSpeaking = false;
  Function(String)? _onTranscript;
  Function()? _onSpeakingStarted;
  Function()? _onSpeakingStopped;
  Function()? _onUserSpeechStarted;

  OpenAIRealtimeService._internal();

  bool get isConnected => _isConnected;
  bool get isSpeaking => _isSpeaking;

  void setTranscriptCallback(Function(String)? callback) {
    _onTranscript = callback;
  }

  void setSpeakingCallbacks({
    Function()? onStarted,
    Function()? onStopped,
    Function()? onUserSpeechStarted,
  }) {
    _onSpeakingStarted = onStarted;
    _onSpeakingStopped = onStopped;
    _onUserSpeechStarted = onUserSpeechStarted;
  }

  Future<bool> connect(String apiKey, String systemPrompt) async {
    try {
      if (kDebugMode) debugPrint('OpenAI Realtime: Connecting via WebSocket...');

      final openai = OpenAIClient(apiKey: apiKey);

      // Connect to Realtime API via WebSocket with server_vad configuration
      _client = await openai.realtime.connect(
        model: 'gpt-4o-realtime-preview',
        config: const realtime.RealtimeSessionCreateRequest(
          instructions: 'You are Maitri, an empathetic voice companion. Speak naturally like a real human friend would - warm, expressive, and genuinely caring. Use contractions, casual language, and natural flow.',
          voice: 'alloy',
          turnDetection: realtime.RealtimeTurnDetection(
            type: realtime.RealtimeTurnDetectionType.serverVAD,
            threshold: 0.6,
            prefixPaddingMs: 300,
            silenceDurationMs: 600,
          ),
        ),
      );

      // Set up event handlers
      _setupEventHandlers();

      _isConnected = true;

      if (kDebugMode) debugPrint('OpenAI Realtime: Connected successfully');
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('OpenAI Realtime connection error: $e');
      _isConnected = false;
      return false;
    }
  }

  void _setupEventHandlers() {
    if (_client == null) return;

    // Listen to events stream
    _client!.events.listen((event) {
      if (kDebugMode) debugPrint('Realtime event: ${event.type}');

      switch (event) {
        case realtime.SessionCreatedEvent():
          if (kDebugMode) debugPrint('Session created');
        case realtime.ResponseTextDeltaEvent(:final delta):
          // Text streaming
          if (kDebugMode) debugPrint('Text delta: $delta');
        case realtime.ResponseDoneEvent():
          if (_isSpeaking) {
            _isSpeaking = false;
            _onSpeakingStopped?.call();
          }
        case realtime.InputAudioBufferSpeechStartedEvent():
          // User started speaking - clear audio playback immediately
          if (kDebugMode) debugPrint('User speech started - clearing audio playback');
          _onUserSpeechStarted?.call();
        case realtime.ErrorEvent(:final error):
          if (kDebugMode) debugPrint('Realtime error: $error');
        default:
          break;
      }
    });
  }

  Future<void> sendTextMessage(String text) async {
    if (_client == null || !_isConnected) {
      if (kDebugMode) debugPrint('OpenAI Realtime: Not connected');
      return;
    }

    try {
      await _client!.sendUserMessage(text);
      if (kDebugMode) debugPrint('OpenAI Realtime: Sent text message');
    } catch (e) {
      if (kDebugMode) debugPrint('OpenAI Realtime send error: $e');
    }
  }

  Future<void> disconnect() async {
    try {
      await _client?.close();
      _client = null;
      _isConnected = false;
      _isSpeaking = false;
      if (kDebugMode) debugPrint('OpenAI Realtime: Disconnected');
    } catch (e) {
      if (kDebugMode) debugPrint('OpenAI Realtime disconnect error: $e');
    }
  }
}

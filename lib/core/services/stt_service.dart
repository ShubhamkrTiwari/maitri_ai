import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

class SttService {
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isAvailable = false;
  bool _isInitialized = false;
  bool _isStarting = false; // Prevent concurrent start calls
  String? _lastError;
  Function(String status)? _externalStatusCallback;

  bool get isAvailable => _isAvailable;
  bool get isListening => _speech.isListening;
  bool get isInitialized => _isInitialized;
  String? get lastError => _lastError;

  Future<bool> initialize({
    Function(String status)? onStatus,
    Function(dynamic error)? onError,
  }) async {
    if (_isInitialized) {
      if (kDebugMode) debugPrint('STT already initialized');
      return _isAvailable;
    }

    try {
      _externalStatusCallback = onStatus;
      if (kDebugMode) debugPrint('STT: Requesting microphone permission...');
      _isAvailable = await _speech.initialize(
        onError: (val) {
          _lastError = val.toString();
          if (kDebugMode) debugPrint('STT Error: $val');
          onError?.call(val);
        },
        onStatus: (val) {
          if (kDebugMode) debugPrint('STT Status: $val');
          _externalStatusCallback?.call(val);
        },
        debugLogging: true,
      );
      _isInitialized = true;
      if (kDebugMode) debugPrint('STT Initialize result: $_isAvailable');
      if (!_isAvailable) {
        if (kDebugMode) debugPrint('STT: Microphone permission denied or not available');
      }
      return _isAvailable;
    } catch (e) {
      _lastError = e.toString();
      if (kDebugMode) debugPrint('STT Initialize exception: $e');
      _isInitialized = false;
      return false;
    }
  }

  Future<bool> startListening({
    required Function(String text, bool isFinal) onResult,
    String localeId = 'en_US',
  }) async {
    try {
      if (_isStarting) {
        if (kDebugMode) debugPrint('STT: Already starting, skipping duplicate call');
        return false;
      }

      if (!_isInitialized) {
        if (kDebugMode) debugPrint('STT not initialized, initializing...');
        final initSuccess = await initialize();
        if (!initSuccess) {
          if (kDebugMode) debugPrint('STT initialization failed');
          return false;
        }
      }

      if (!_isAvailable) {
        if (kDebugMode) debugPrint('STT not available on this device');
        return false;
      }

      if (_speech.isListening) {
        if (kDebugMode) debugPrint('STT already listening, stopping first...');
        await _speech.stop();
        await Future.delayed(const Duration(milliseconds: 200));
      }

      _isStarting = true;
      if (kDebugMode) debugPrint('Starting STT listening with locale: $localeId');

      await _speech.listen(
        onResult: (result) {
          if (kDebugMode) debugPrint('STT Result: "${result.recognizedWords}" (final: ${result.finalResult})');
          onResult(result.recognizedWords, result.finalResult);
        },
        localeId: localeId,
        pauseFor: const Duration(milliseconds: 3000), // Increased to 3 seconds for better speech detection
        listenMode: stt.ListenMode.confirmation,
        cancelOnError: false,
        partialResults: true,
      );

      _isStarting = false;
      final isNowListening = _speech.isListening;
      if (kDebugMode) debugPrint('STT isListening after start: $isNowListening');
      return isNowListening;
    } catch (e) {
      _isStarting = false;
      _lastError = e.toString();
      if (kDebugMode) debugPrint('STT listen error: $e');
      return false;
    }
  }

  Future<void> stopListening() async {
    try {
      _isStarting = false; // Reset flag on stop
      if (_speech.isListening) {
        if (kDebugMode) debugPrint('Stopping STT listening...');
        await _speech.stop();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('STT stop error: $e');
    }
  }

  Future<void> cancel() async {
    try {
      await _speech.cancel();
    } catch (e) {
      if (kDebugMode) debugPrint('STT cancel error: $e');
    }
  }
}

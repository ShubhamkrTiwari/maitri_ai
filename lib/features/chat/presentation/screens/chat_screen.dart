import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
// import '../../../../core/services/openai_realtime_service.dart'; // Temporarily disabled due to compilation issues
import '../../../../core/services/stt_service.dart';
import '../../../../core/services/tts_service.dart';
import '../../../../core/services/openai_tts_service.dart';
import '../../../avatar/presentation/controllers/avatar_controller.dart';
import '../../../avatar/presentation/widgets/animated_avatar_widget.dart';
import '../../../avatar/presentation/widgets/model_viewer_3d_widget.dart';
import '../../../topics/presentation/controllers/topics_controller.dart';
import '../../domain/emotional_agent.dart';
import '../controllers/chat_controller.dart';
import '../widgets/chat_bubble.dart';
import 'sessions_drawer.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> with SingleTickerProviderStateMixin {
  final SttService _sttService = SttService();
  final TtsService _ttsService = TtsService();
  final OpenAITTSService _openaiTtsService = OpenAITTSService(); // OpenAI TTS for natural voice
  // final OpenAIRealtimeService _realtimeService = OpenAIRealtimeService(); // Temporarily disabled

  bool _useRealtimeAPI = false; // Temporarily disabled due to compilation issues
  bool _useOpenAITTS = true; // Enabled OpenAI TTS for natural human ChatGPT-like voice

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  bool _isTtsActive = true;
  bool _isListening = false;
  bool _isHandsFreeMode = true; // Always-on continuous voice listening
  bool _isSending = false;
  String _lastSpokenUserText = '';
  Timer? _silenceTimer;
  Timer? _parallelAiTimer;
  bool _showTextChatOverlay = false;
  final TextEditingController _textInputController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.25).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _initVoiceServices();
  }

  void _initVoiceServices() async {
    // Initialize OpenAI Realtime API if enabled (temporarily disabled)
    // if (_useRealtimeAPI) {
    //   final avatar = ref.read(avatarControllerProvider).avatar;
    //   final selectedAgent = ref.read(chatControllerProvider).selectedAgent;
    //   final systemPrompt = _getSystemPrompt(selectedAgent, ref.read(chatControllerProvider).currentLanguage);
    //   final connected = await _realtimeService.connect(AppConstants.openAiApiKey, systemPrompt);
    //   if (connected) {
    //     if (kDebugMode) debugPrint('OpenAI Realtime API connected successfully');
    //   } else {
    //     if (kDebugMode) debugPrint('Failed to connect OpenAI Realtime API, falling back to standard');
    //     _useRealtimeAPI = false;
    //   }
    // }

    // When TTS finishes speaking out loud, automatically restart continuous listening
    _ttsService.setCompletionCallback(() {
      if (kDebugMode) debugPrint('TTS completion callback triggered');
      if (mounted && _isHandsFreeMode && !_isListening && !_isSending) {
        Future.delayed(const Duration(milliseconds: 200), () {
          if (mounted && _isHandsFreeMode && !ref.read(chatControllerProvider).isStreaming && !_isSending) {
            _startContinuousListening();
          }
        });
      }
    });
    
    // Also set completion callback for OpenAI TTS
    _openaiTtsService.setCompletionCallback(() {
      if (kDebugMode) debugPrint('OpenAI TTS completion callback triggered');
      if (mounted && _isHandsFreeMode && !_isListening && !_isSending) {
        Future.delayed(const Duration(milliseconds: 200), () {
          if (mounted && _isHandsFreeMode && !ref.read(chatControllerProvider).isStreaming && !_isSending) {
            _startContinuousListening();
          }
        });
      }
    });

    // Initialize STT with better error handling
    final sttInitialized = await _sttService.initialize(
      onStatus: (status) {
        if (!mounted) return;
        if (status == 'listening') {
          if (!_isListening) {
            setState(() {
              _isListening = true;
            });
            _pulseController.repeat(reverse: true);
          }
        } else if (status == 'notListening' || status == 'done') {
          if (_lastSpokenUserText.trim().isNotEmpty) {
            _stopAndSend();
          } else if (_isListening) {
            setState(() {
              _isListening = false;
            });
            _pulseController.stop();
            _pulseController.reset();
          }
        }
      },
    );

    if (!sttInitialized) {
      if (mounted) {
        setState(() {
          _isHandsFreeMode = false;
        });
      }
      return;
    }
  }


  @override
  void dispose() {
    _silenceTimer?.cancel();
    _parallelAiTimer?.cancel();
    _pulseController.dispose();
    _sttService.stopListening();
    _ttsService.stop();
    _ttsService.setCompletionCallback(null);
    _openaiTtsService.stop();
    _openaiTtsService.setCompletionCallback(null);
    // _realtimeService.disconnect(); // Temporarily disabled
    _textInputController.dispose();
    super.dispose();
  }

  Future<void> _startContinuousListening() async {
    _silenceTimer?.cancel();
    _parallelAiTimer?.cancel();

    // Don't start if already listening
    if (_sttService.isListening) {
      if (kDebugMode) debugPrint('STT: Already listening, skipping start');
      return;
    }

    if (mounted) {
      setState(() {
        _isListening = true;
        _lastSpokenUserText = '';
      });
      _pulseController.repeat(reverse: true);
    }

    final lang = ref.read(chatControllerProvider).currentLanguage;
    String localeId = 'en_US';
    if (lang == 'Hindi') localeId = 'hi_IN';

    final started = await _sttService.startListening(
      localeId: localeId,
      onResult: (text, isFinal, emotion) {
        if (!mounted) return;
        setState(() {
          _lastSpokenUserText = text;
        });

        // Interrupt TTS if user speaks while AI is responding
        if (_ttsService.isSpeaking && text.trim().isNotEmpty) {
          if (kDebugMode) debugPrint('User interrupted TTS, stopping speech');
          _ttsService.stop();
        }

        // Immediate submission when native STT detects sentence completion
        if (isFinal && text.trim().isNotEmpty) {
          _parallelAiTimer?.cancel();
          _stopAndSend(detectedEmotion: emotion);
          return;
        }

        // Auto-submit after speech pauses (wait for user to finish - increased to 5 seconds)
        _silenceTimer?.cancel();
        if (text.trim().isNotEmpty) {
          _silenceTimer = Timer(const Duration(milliseconds: 5000), () {
            if (_isListening && _lastSpokenUserText.trim().isNotEmpty) {
              _parallelAiTimer?.cancel();
              _stopAndSend(detectedEmotion: emotion);
            }
          });
        }
      },
    );

    if (!started && mounted) {
      setState(() {
        _isListening = false;
      });
      _pulseController.stop();
      _pulseController.reset();
    }
  }

  void _stopAndSend({String? overrideText, String detectedEmotion = 'neutral'}) async {
    if (_isSending) return;
    _isSending = true;

    _silenceTimer?.cancel();
    _parallelAiTimer?.cancel();
    await _sttService.stopListening();
    _pulseController.stop();
    _pulseController.reset();
    
    // Stop any ongoing TTS
    await _ttsService.stop();
    await _openaiTtsService.stop();

    String textToSend = (overrideText ?? _lastSpokenUserText).trim();

    // Fallback default prompt if user tapped mic without speaking
    if (textToSend.isEmpty) {
      final selectedAgent = ref.read(chatControllerProvider).selectedAgent;
      switch (selectedAgent) {
        case EmotionalAgentType.breakupRecovery:
          textToSend = "Hello Maitri, I am going through a breakup and need emotional recovery support.";
          detectedEmotion = 'sad';
          break;
        case EmotionalAgentType.relationshipAdvisor:
          textToSend = "Hello Maitri, can you give me advice on building healthy relationships?";
          break;
        case EmotionalAgentType.healing:
          textToSend = "Hello Maitri, I feel overwhelmed and need emotional healing.";
          detectedEmotion = 'anxious';
          break;
        case EmotionalAgentType.therapist:
          textToSend = "Hello Maitri, I want to talk about my emotions today.";
          break;
        default:
          textToSend = "Hello Maitri, talk to me and guide me.";
      }
    }

    if (mounted) {
      setState(() {
        _isListening = false;
        _lastSpokenUserText = '';
      });
    }

    try {
      final avatar = ref.read(avatarControllerProvider).avatar;
      await ref.read(chatControllerProvider.notifier).sendMessage(textToSend, isFemale: avatar.isFemale, userEmotion: detectedEmotion);
    } finally {
      _isSending = false;
    }
  }

  Widget _buildAvatarWidget(dynamic avatar, AvatarAnimState animState) {
    if (avatar.is3dMode && avatar.modelGlbUrl != null) {
      if (!kIsWeb && _ttsService.isSpeaking) {
        // Show simple placeholder during TTS on Android
        return Container(
          width: 190,
          height: 190,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.primaryLight.withValues(alpha: 0.1),
          ),
          child: Center(
            child: Icon(
              Icons.volume_up_rounded,
              size: 60,
              color: AppColors.primaryLight,
            ),
          ),
        );
      } else {
        return ModelViewer3DWidget(
          avatar: avatar,
          state: animState,
          size: 190,
        );
      }
    } else {
      return AnimatedAvatarWidget(
        avatar: avatar,
        state: animState,
        size: 180,
      );
    }
  }

  void _toggleHandsFreeMode() {
    setState(() {
      _isHandsFreeMode = !_isHandsFreeMode;
      if (!_isHandsFreeMode) {
        _silenceTimer?.cancel();
        _sttService.stopListening();
        _isListening = false;
        _pulseController.stop();
        // Also stop TTS
        _ttsService.stop();
        _openaiTtsService.stop();
      } else if (!kIsWeb) {
        _startContinuousListening();
      }
    });
  }

  void _toggleRealtimeAPI() {
    // Temporarily disabled - Realtime API has compilation issues
    if (kDebugMode) debugPrint('Realtime API temporarily disabled due to compilation issues');
    // setState(() {
    //   _useRealtimeAPI = !_useRealtimeAPI;
    //   if (kDebugMode) debugPrint('Realtime API toggled: $_useRealtimeAPI');
    //   _initVoiceServices();
    // });
  }

  void _handleManualSend() {
    final text = _textInputController.text.trim();
    if (text.isNotEmpty) {
      _textInputController.clear();
      _stopAndSend(overrideText: text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final avatarState = ref.watch(avatarControllerProvider);
    final chatState = ref.watch(chatControllerProvider);
    final topicsState = ref.watch(topicsControllerProvider);

    final avatar = avatarState.avatar;

    // Voice response trigger when companion response finishes generating
    ref.listen<ChatState>(chatControllerProvider, (previous, next) async {
      if (next.isStreaming) {
        // Stop listening immediately when AI starts streaming to prevent echo / self-listening
        await _sttService.stopListening();
        if (mounted && _isListening) {
          setState(() {
            _isListening = false;
          });
        }
        _silenceTimer?.cancel();
        return;
      }

      if (!_isTtsActive) return;

      final lastMsg = next.messages.isNotEmpty ? next.messages.last : null;
      if (lastMsg == null || lastMsg.sender != 'assistant' || lastMsg.content.isEmpty) {
        if (kDebugMode) debugPrint('TTS Listener: No valid message to speak');
        return;
      }

      // Speak when streaming completes using ChatGPT OpenAI Neural TTS
      if (previous?.isStreaming == true && next.isStreaming == false) {
        if (kDebugMode) debugPrint('TTS Listener: Triggering TTS for: "${lastMsg.content}" in language: ${next.currentLanguage}');
        
        // Use Flutter TTS for Hindi/Hinglish (OpenAI TTS doesn't support Hindi well)
        if (next.currentLanguage == 'Hindi' || next.currentLanguage == 'Hinglish') {
          if (kDebugMode) debugPrint('Using Flutter TTS for Hindi/Hinglish');
          _ttsService.speak(
            lastMsg.content,
            pitch: avatar.isFemale ? 1.15 : 0.9,
            rate: avatar.voiceSpeed, // Using user's selected speed from avatar settings
            language: next.currentLanguage,
          );
        } else {
          // Use OpenAI TTS for English
          try {
            await _openaiTtsService.speak(
              lastMsg.content,
              isFemale: avatar.isFemale,
              speed: avatar.voiceSpeed, // Using user's selected speed
            );
          } catch (e) {
            if (kDebugMode) debugPrint('OpenAI TTS failed, falling back to flutter_tts: $e');
            _ttsService.speak(
              lastMsg.content,
              pitch: avatar.isFemale ? 1.15 : 0.9,
              rate: avatar.voiceSpeed, // Using user's selected speed
              language: next.currentLanguage,
            );
          }
        }
      }
    });

    // Determine current avatar anim state
    AvatarAnimState animState = AvatarAnimState.idle;
    String statusText = _isHandsFreeMode ? 'Always Listening...' : 'Tap Mic to Speak';

    if (_isListening) {
      animState = AvatarAnimState.happy;
      statusText = 'Listening to your voice...';
    } else if (chatState.isStreaming) {
      animState = AvatarAnimState.talking;
      statusText = '${avatar.name} is speaking...';
    } else if (chatState.isLoading) {
      animState = AvatarAnimState.thinking;
      statusText = '${avatar.name} is reflecting...';
    } else {
      animState = AvatarAnimState.idle;
      statusText = _isHandsFreeMode ? 'Hands-Free Active • Speak anytime' : 'Tap Mic to Talk';
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            Text(
              avatar.name,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const Text(
              'Voice Companion • Auto-Detect 🌐',
              style: TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isHandsFreeMode ? Icons.record_voice_over_rounded : Icons.mic_off_rounded,
              color: _isHandsFreeMode ? Colors.green : Colors.grey,
            ),
            onPressed: _toggleHandsFreeMode,
            tooltip: _isHandsFreeMode ? 'Hands-Free Mode Enabled' : 'Tap-To-Talk Mode',
          ),
          IconButton(
            icon: Icon(
              _isTtsActive ? Icons.volume_up_rounded : Icons.volume_off_rounded,
              color: _isTtsActive ? AppColors.primaryLight : Colors.grey,
            ),
            onPressed: () async {
              setState(() {
                _isTtsActive = !_isTtsActive;
              });
              if (_isTtsActive) {
                await _ttsService.speak(
                  'Voice audio enabled',
                  pitch: avatar.voicePitch,
                  rate: 1.0,
                  language: 'English',
                );
              } else {
                await _ttsService.stop();
              }
            },
            tooltip: 'TTS Audio Toggle',
          ),
          Tooltip(
            message: 'Language is auto-detected from your speech/text',
            child: Chip(
              avatar: const Icon(Icons.translate_rounded, size: 14, color: AppColors.primaryLight),
              label: const Text('Auto', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primaryLight)),
              backgroundColor: AppColors.primaryLight.withValues(alpha: 0.1),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              visualDensity: VisualDensity.compact,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => context.push('/avatar-builder'),
            tooltip: 'Customize Avatar',
          ),
          // IconButton(
          //   icon: Icon(_useRealtimeAPI ? Icons.flash_on : Icons.flash_off),
          //   onPressed: _toggleRealtimeAPI,
          //   tooltip: 'Realtime API (temporarily disabled)',
          // ),
        ],
      ),
      drawer: const SessionsDrawer(),
      body: SafeArea(
        child: Column(
          children: [
            // Active Topics Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primaryLight.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.stars_rounded, size: 14, color: AppColors.primaryLight),
                  const SizedBox(width: 4),
                  Flexible(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 160),
                      child: Text(
                        'Topics: ${topicsState.selectedTopics.join(", ")}',
                        style: const TextStyle(color: AppColors.primaryLight, fontSize: 11, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => context.push('/topic-picker'),
                    child: const Text(
                      'Edit',
                      style: TextStyle(color: AppColors.primaryLight, fontSize: 11, fontWeight: FontWeight.bold, decoration: TextDecoration.underline),
                    ),
                  ),
                ],
              ),
            ),

            // Emotional Agents Quick Selector Bar
            SizedBox(
              height: 40,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: EmotionalAgentType.values.length,
                itemBuilder: (context, index) {
                  final agent = EmotionalAgentType.values[index];
                  final isSelected = chatState.selectedAgent == agent;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      avatar: Icon(
                        agent.icon,
                        size: 14,
                        color: isSelected ? Colors.white : AppColors.primaryLight,
                      ),
                      label: Text(
                        agent.displayName,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          color: isSelected ? Colors.white : AppColors.primaryLight,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                      selected: isSelected,
                      selectedColor: AppColors.primaryLight,
                      backgroundColor: AppColors.primaryLight.withValues(alpha: 0.1),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                      onSelected: (selected) {
                        if (selected) {
                          ref.read(chatControllerProvider.notifier).setSelectedAgent(agent);
                        }
                      },
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 8),

            // Main Interactive Companion View / Chat Overlay
            Expanded(
              child: _showTextChatOverlay
                  ? ListView.builder(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: chatState.messages.length,
                      itemBuilder: (context, index) {
                        return ChatBubble(
                          message: chatState.messages[index],
                          avatarName: avatar.name,
                        );
                      },
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Spacer(),

                        // Avatar with Pulse Rings
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            if (_isListening)
                              AnimatedBuilder(
                                animation: _pulseAnimation,
                                builder: (context, child) {
                                  return Transform.scale(
                                    scale: _pulseAnimation.value,
                                    child: Container(
                                      width: 210,
                                      height: 210,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.green.withValues(alpha: 0.15),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            // Hide 3D avatar on Android during TTS playback to prevent rendering issues
                            _buildAvatarWidget(avatar, animState),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // Pure Audio Voice Reply Indicator (No text displayed on screen)
                        if (_lastSpokenUserText.isNotEmpty && _isListening)
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.green.withValues(alpha: 0.4)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.graphic_eq_rounded, size: 18, color: Colors.green),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '"$_lastSpokenUserText"',
                                    style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: Colors.green, fontWeight: FontWeight.w600),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (chatState.isStreaming)
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.3)),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryLight),
                                ),
                                SizedBox(width: 10),
                                Text('Maitri is thinking...', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primaryLight)),
                              ],
                            ),
                          )
                        else
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.2)),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.volume_up_rounded, size: 18, color: AppColors.primaryLight),
                                SizedBox(width: 8),
                                Text('Audio Voice Companion Active', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primaryLight)),
                              ],
                            ),
                          ),

                        const Spacer(),
                      ],
                    ),
            ),

            // Voice Companion Status Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              constraints: const BoxConstraints(maxWidth: 320),
              decoration: BoxDecoration(
                color: (_isListening ? Colors.green : AppColors.primaryLight).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: (_isListening ? Colors.green : AppColors.primaryLight).withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _isListening ? Icons.graphic_eq_rounded : Icons.sensors_rounded,
                    size: 18,
                    color: _isListening ? Colors.green : AppColors.primaryLight,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: _isListening ? Colors.green : AppColors.primaryLight,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Controls Bar (Always Visible Text Input + Mic + History Toggle)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: IconButton.filledTonal(
                      icon: Icon(_showTextChatOverlay ? Icons.person_pin_rounded : Icons.chat_bubble_outline_rounded, size: 20),
                      onPressed: () {
                        setState(() {
                          _showTextChatOverlay = !_showTextChatOverlay;
                        });
                      },
                      tooltip: _showTextChatOverlay ? 'Show Avatar Voice View' : 'Show Full Chat History',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _textInputController,
                      decoration: InputDecoration(
                        hintText: _isListening ? 'Listening or type...' : 'Talk or type message...',
                        hintStyle: const TextStyle(fontSize: 13),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.send_rounded, size: 20, color: AppColors.primaryLight),
                          onPressed: _handleManualSend,
                        ),
                      ),
                      onSubmitted: (_) => _handleManualSend(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () async {
                      // Barge-In / Interruption: Instantly stop AI voice and streaming when user taps mic
                      if (_openaiTtsService.isSpeaking || _ttsService.isSpeaking || chatState.isStreaming) {
                        await _openaiTtsService.stop();
                        await _ttsService.stop();
                        ref.read(chatControllerProvider.notifier).cancelStreaming();
                      }

                      if (_isListening) {
                        _stopAndSend();
                      } else {
                        _startContinuousListening();
                      }
                    },
                    child: Container(
                      width: 48,
                      height: 48,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _isListening ? Colors.redAccent : AppColors.primaryLight,
                        boxShadow: [
                          BoxShadow(
                            color: (_isListening ? Colors.redAccent : AppColors.primaryLight).withValues(alpha: 0.3),
                            blurRadius: 8,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: Icon(
                        _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

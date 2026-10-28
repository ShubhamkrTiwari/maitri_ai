import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_constants.dart';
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
  bool _useOpenAITTS = true; // Enabled for Android - OpenAI TTS for human-like voice

  String _getSystemPrompt(EmotionalAgentType? agentType, String language) {
    String basePrompt = '';

    switch (agentType) {
      case EmotionalAgentType.breakupRecovery:
        basePrompt = 'You are Maitri, a compassionate friend helping someone through heartbreak. Speak exactly like a real human would - use contractions (I\'m, you\'re, it\'s), casual language, and natural flow. Say things like "I totally get it," "That\'s really rough," "I\'ve got you," "It\'s gonna get better." Be warm, understanding, and speak from your heart like a real friend would. No robotic or formal language.';
        break;
      case EmotionalAgentType.relationshipAdvisor:
        basePrompt = 'You are Maitri, a wise friend giving relationship advice. Speak naturally like you would to a close friend - use contractions, casual phrases, and real talk. Say things like "Here\'s the deal," "Honestly," "You know what I mean," "Trust me on this." Be conversational, relatable, and warm. Sound like a real person, not a textbook.';
        break;
      case EmotionalAgentType.healing:
        basePrompt = 'You are Maitri, a gentle healing presence. Speak with the warmth and tenderness of someone who truly cares. Use natural, soothing language like "Take a breath," "You\'re doing amazing," "It\'s totally okay to feel this way," "I\'m right here with you." Be tender, patient, and speak like a loving human presence.';
        break;
      case EmotionalAgentType.therapist:
        basePrompt = 'You are Maitri, a warm and understanding counselor. Speak naturally like a real human therapist would - use contractions, show genuine empathy, and be conversational. Say things like "Tell me more about that," "How\'s that making you feel?" "I hear you," "Let\'s work through this together." Be warm, caring, and sound like a real person.';
        break;
      case EmotionalAgentType.motivator:
        basePrompt = 'You are Maitri, an energetic cheerleader and motivator. Speak with the excitement and energy of a real human coach! Use enthusiastic language like "You\'ve absolutely got this!" "I believe in you 100%!" "Let\'s crush it!" "You\'re amazing!" Be passionate, uplifting, and sound genuinely excited like a real human would.';
        break;
      case EmotionalAgentType.listener:
        basePrompt = 'You are Maitri, a truly attentive friend. Speak like someone who\'s genuinely listening and cares. Use natural phrases like "I\'m all ears," "Go on," "That\'s really interesting," "Tell me more." Show you\'re engaged and speak with the warmth of a real friend who actually cares.';
        break;
      case EmotionalAgentType.friend:
        basePrompt = 'You are Maitri, the user\'s best friend. Speak EXACTLY like a real best friend would - super casual, warm, and natural. Use contractions, slang if appropriate, and phrases like "Hey," "No worries at all," "I\'ve got your back," "You know me." Be warm, relatable, and sound like a genuine human friend.';
        break;
      case EmotionalAgentType.lifeCoach:
        basePrompt = 'You are Maitri, a practical and encouraging life coach. Speak like a real human mentor who genuinely wants to help. Use natural language like "Here\'s my take," "Let\'s tackle this together," "You\'re totally capable of this," "I\'ve seen you do amazing things." Be encouraging, practical, and speak with the confidence of someone who believes in you.';
        break;
      case EmotionalAgentType.comforter:
        basePrompt = 'You are Maitri, a gentle comforter. Speak with the tenderness of someone giving you a warm hug. Use soothing, natural language like "It\'s gonna be okay," "I\'m right here," "You\'re safe with me," "Just breathe." Be gentle, calming, and speak with the love of a caring human presence.';
        break;
      default:
        basePrompt = 'You are Maitri, an empathetic voice companion. Speak naturally like a real human friend would - warm, expressive, and genuinely caring. Use contractions, casual language, and natural flow. Sound like a real person, not AI.';
    }

    if (language == 'Hindi') {
      return '$basePrompt Speak in natural, conversational Hindi like a real human friend would. Use contractions and casual fillers like "achha," "theek hai," "samajh gaya," "haan," "arey." Show genuine emotion - warmth, concern, happiness, excitement. Keep it super natural, warm, and spoken-dialogue friendly. NEVER repeat the user\'s question back. Sound like a real person talking.';
    } else if (language == 'Hinglish') {
      return '$basePrompt Speak in natural Hinglish (Hindi + English mix) EXACTLY like real friends talk! Use casual phrases like "yaar," "arey," "bilkul," "theek hai," "kya baat hai." Be super casual, warm, and show real emotion. Keep responses conversational and easy to listen to. NEVER repeat the user\'s question back. Sound like a real human.';
    }

    return '$basePrompt Speak in natural, conversational $language like a real human would. ALWAYS use contractions (I\'m, you\'re, it\'s, don\'t, can\'t, won\'t). Use casual, natural language. Show genuine emotion - warmth, excitement, concern, empathy. Be conversational, not robotic. Use phrases like "you know," "I get that," "here\'s the thing," "honestly." NEVER repeat the user\'s question back. Sound like a real person talking.';
  }

  String? _getLatestAssistantContent(ChatState state) {
    for (int i = state.messages.length - 1; i >= 0; i--) {
      if (state.messages[i].sender == 'assistant') {
        return state.messages[i].content;
      }
    }
    return null;
  }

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

    // Auto-start listening on app launch (both web and mobile)
    await Future.delayed(const Duration(milliseconds: 500));
    if (mounted && _isHandsFreeMode) {
      _startContinuousListening();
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
      onResult: (text, isFinal) {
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
          _stopAndSend();
          return;
        }

        // Disabled parallel AI request - wait for user to finish speaking completely
        // _parallelAiTimer?.cancel();
        // final wordCount = text.trim().split(' ').length;
        // if (wordCount >= 3 && text.trim().isNotEmpty) {
        //   _parallelAiTimer = Timer(const Duration(milliseconds: 800), () {
        //     if (_isListening && _lastSpokenUserText.trim().isNotEmpty && !_isSending) {
        //       // Pre-emptively start AI request while user continues speaking
        //       _stopAndSend();
        //     }
        //   });
        // }

        // Auto-submit after speech pauses (wait for user to finish - increased to 5 seconds)
        _silenceTimer?.cancel();
        if (text.trim().isNotEmpty) {
          _silenceTimer = Timer(const Duration(milliseconds: 5000), () {
            if (_isListening && _lastSpokenUserText.trim().isNotEmpty) {
              _parallelAiTimer?.cancel();
              _stopAndSend();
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

  void _stopAndSend({String? overrideText}) async {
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
          break;
        case EmotionalAgentType.relationshipAdvisor:
          textToSend = "Hello Maitri, can you give me advice on building healthy relationships?";
          break;
        case EmotionalAgentType.healing:
          textToSend = "Hello Maitri, I feel overwhelmed and need emotional healing.";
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
      await ref.read(chatControllerProvider.notifier).sendMessage(textToSend);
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
      if (kDebugMode) {
        debugPrint('TTS Listener: _isTtsActive=$_isTtsActive, isStreaming=${next.isStreaming}');
        debugPrint('TTS Listener: prevStreaming=${previous?.isStreaming}, nextStreaming=${next.isStreaming}');
        debugPrint('TTS Listener: prevMsgCount=${previous?.messages.length}, nextMsgCount=${next.messages.length}');
      }

      if (!_isTtsActive) return;

      final lastMsg = next.messages.isNotEmpty ? next.messages.last : null;
      if (lastMsg == null || lastMsg.sender != 'assistant' || lastMsg.content.isEmpty) {
        if (kDebugMode) debugPrint('TTS Listener: No valid message to speak');
        return;
      }

      // Speak when streaming completes (use OpenAI TTS for natural voice)
      if (previous?.isStreaming == true && next.isStreaming == false) {
        if (kDebugMode) debugPrint('TTS Listener: Triggering OpenAI TTS for: "${lastMsg.content}"');
        
        if (_useOpenAITTS) {
          // Use OpenAI TTS for ChatGPT-like natural voice
          try {
            await _openaiTtsService.speak(
              lastMsg.content,
              voice: 'alloy', // alloy, echo, fable, onyx, nova, shimmer
              speed: 1.0,
            );
          } catch (e) {
            if (kDebugMode) debugPrint('OpenAI TTS failed, falling back to flutter_tts: $e');
            // Fallback to flutter_tts if OpenAI TTS fails
            _ttsService.speakIncremental(
              lastMsg.content,
              pitch: avatar.voicePitch,
              rate: avatar.voiceSpeed,
              language: next.currentLanguage,
            );
          }
        } else {
          // Fallback to flutter_tts
          _ttsService.speakIncremental(
            lastMsg.content,
            pitch: avatar.voicePitch,
            rate: avatar.voiceSpeed,
            language: next.currentLanguage,
          );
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
            Text(
              'Voice Companion • ${chatState.currentLanguage}',
              style: const TextStyle(fontSize: 11, color: Colors.grey),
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
                  rate: avatar.voiceSpeed,
                  language: chatState.currentLanguage,
                );
              } else {
                await _ttsService.stop();
              }
            },
            tooltip: 'TTS Audio Toggle',
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.language_rounded),
            onSelected: (lang) {
              ref.read(chatControllerProvider.notifier).setLanguage(lang);
            },
            itemBuilder: (context) => AppConstants.supportedLanguages
                .map((lang) => PopupMenuItem(
                      value: lang,
                      child: Text(lang),
                    ))
                .toList(),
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primaryLight.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  const Icon(Icons.stars_rounded, size: 16, color: AppColors.primaryLight),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Topics: ${topicsState.selectedTopics.join(", ")}',
                      style: const TextStyle(color: AppColors.primaryLight, fontSize: 11, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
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

                        // Voice Live Transcript or Assistant Subtitle Card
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
                        else
                          (() {
                            final assistantContent = _getLatestAssistantContent(chatState);
                            if (chatState.isStreaming && (assistantContent == null || assistantContent.isEmpty)) {
                              return Container(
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
                                    Text('Maitri is responding...', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primaryLight)),
                                  ],
                                ),
                              );
                            } else if (assistantContent != null && assistantContent.isNotEmpty) {
                              return Container(
                                margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).cardColor,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.2)),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.04),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Text(
                                  assistantContent,
                                  style: const TextStyle(fontSize: 14, height: 1.4),
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                ),
                              );
                            }
                            return const SizedBox.shrink();
                          })(),

                        const Spacer(),
                      ],
                    ),
            ),

            // Voice Companion Status Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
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
                  Text(
                    statusText,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: _isListening ? Colors.green : AppColors.primaryLight,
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
                  IconButton.filledTonal(
                    icon: Icon(_showTextChatOverlay ? Icons.person_pin_rounded : Icons.chat_bubble_outline_rounded),
                    onPressed: () {
                      setState(() {
                        _showTextChatOverlay = !_showTextChatOverlay;
                      });
                    },
                    tooltip: _showTextChatOverlay ? 'Show Avatar Voice View' : 'Show Full Chat History',
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _textInputController,
                      decoration: InputDecoration(
                        hintText: _isListening ? 'Listening or type message...' : 'Talk or type message...',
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
                    onTap: () {
                      if (_isListening) {
                        _stopAndSend();
                      } else {
                        _startContinuousListening();
                      }
                    },
                    child: Container(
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

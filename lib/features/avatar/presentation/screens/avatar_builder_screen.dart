import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/image_picker_helper.dart';
import '../../data/selfie_3d_avatar_provider_impl.dart';
import '../controllers/avatar_controller.dart';
import '../widgets/animated_avatar_widget.dart';
import '../widgets/model_viewer_3d_widget.dart';
import '../widgets/selfie_consent_dialog.dart';

class AvatarBuilderScreen extends ConsumerStatefulWidget {
  const AvatarBuilderScreen({super.key});

  @override
  ConsumerState<AvatarBuilderScreen> createState() => _AvatarBuilderScreenState();
}

class _AvatarBuilderScreenState extends ConsumerState<AvatarBuilderScreen> {
  late TextEditingController _nameController;
  late TextEditingController _imageUrlController;

  final Selfie3dAvatarProviderImpl _avatar3dProvider = Selfie3dAvatarProviderImpl();

  final List<String> _personalities = ['friendly', 'funny', 'calm', 'motivating', 'professional'];
  final List<String> _styles = ['friendly', 'bot', 'cute', 'minimal'];
  final List<String> _hairStyles = ['short', 'long', 'curly', 'bald'];
  final List<String> _outfits = ['casual', 'formal', 'sporty'];

  final List<Map<String, String>> _sampleImagePresets = [
    {'name': 'Nala', 'url': 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=500&q=80'},
    {'name': 'Maya', 'url': 'https://images.unsplash.com/photo-1517841905240-472988babdf9?w=500&q=80'},
    {'name': 'Marcus', 'url': 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=500&q=80'},
    {'name': 'Liam', 'url': 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=500&q=80'},
    {'name': 'Sophia', 'url': 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=500&q=80'},
    {'name': 'Kai', 'url': 'https://images.unsplash.com/photo-1485827404703-89b55fcc595e?w=500&q=80'},
  ];

  int _selectedPresetIndex = 0;
  bool _isGenerating3D = false;

  @override
  void initState() {
    super.initState();
    final avatar = ref.read(avatarControllerProvider).avatar;
    _nameController = TextEditingController(text: avatar.name);
    _imageUrlController = TextEditingController(text: avatar.customImageUrl ?? '');

    if (avatar.customImageUrl == null || avatar.customImageUrl!.isEmpty) {
      _imageUrlController.text = _sampleImagePresets[0]['url']!;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _imageUrlController.dispose();
    super.dispose();
  }

  void _updateCustomImage(String? url, {String? presetName}) {
    _imageUrlController.text = url ?? '';
    final currentAvatar = ref.read(avatarControllerProvider).avatar;
    final newName = (presetName != null && presetName.isNotEmpty) ? presetName : currentAvatar.name;
    if (presetName != null) {
      _nameController.text = newName;
    }
    ref.read(avatarControllerProvider.notifier).updateAvatar(
          currentAvatar.copyWith(customImageUrl: url, name: newName, is3dMode: false),
        );
  }

  void _selectPreset(int index) {
    setState(() {
      _selectedPresetIndex = index;
    });
    final preset = _sampleImagePresets[index];
    _updateCustomImage(preset['url'], presetName: preset['name']);
  }

  void _previousPreset() {
    int nextIdx = _selectedPresetIndex - 1;
    if (nextIdx < 0) nextIdx = _sampleImagePresets.length - 1;
    _selectPreset(nextIdx);
  }

  void _nextPreset() {
    int nextIdx = _selectedPresetIndex + 1;
    if (nextIdx >= _sampleImagePresets.length) nextIdx = 0;
    _selectPreset(nextIdx);
  }

  Future<void> _create3dAvatarFromSelfie() async {
    // 1. Consent dialog check
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => const SelfieConsentDialog(),
    );

    if (agreed != true) return;

    // 2. Pick selfie PHOTO - show source picker
    final XFile? photo = await showModalBottomSheet<XFile>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt, color: AppColors.primaryLight),
              title: const Text('Take Selfie (Camera)'),
              onTap: () async {
                final picker = ImagePicker();
                final photo = await picker.pickImage(
                  source: ImageSource.camera,
                  preferredCameraDevice: CameraDevice.front,
                  maxWidth: 1024,
                  maxHeight: 1024,
                );
                if (context.mounted) Navigator.pop(context, photo);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: AppColors.primaryLight),
              title: const Text('Select Photo from Gallery'),
              onTap: () async {
                final picker = ImagePicker();
                final photo = await picker.pickImage(
                  source: ImageSource.gallery,
                  maxWidth: 1024,
                  maxHeight: 1024,
                );
                if (context.mounted) Navigator.pop(context, photo);
              },
            ),
            ListTile(
              leading: const Icon(Icons.skip_next, color: Colors.grey),
              title: const Text('Use Sample 3D Model (No Photo)'),
              onTap: () {
                if (context.mounted) Navigator.pop(context, null);
              },
            ),
          ],
        ),
      ),
    );

    if (photo == null) {
      // User chose to skip photo - use sample model directly
      setState(() {
        _isGenerating3D = true;
      });
      try {
        final avatar = ref.read(avatarControllerProvider).avatar;
        final glbUrl = await _avatar3dProvider.generate3dAvatarFromSelfie(
          userId: avatar.userId,
          selfieBytes: [],
          fileName: 'sample.mp4',
        );
        if (glbUrl != null && glbUrl.isNotEmpty) {
          ref.read(avatarControllerProvider.notifier).updateAvatar(
                avatar.copyWith(
                  modelGlbUrl: glbUrl,
                  is3dMode: true,
                ),
              );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Sample 3D Avatar loaded! Rotate 360° to view.')),
            );
          }
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: $e'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isGenerating3D = false;
          });
        }
      }
      return;
    }

    setState(() {
      _isGenerating3D = true;
    });

    try {
      final bytes = await photo.readAsBytes();
      final avatar = ref.read(avatarControllerProvider).avatar;

      final glbUrl = await _avatar3dProvider.generate3dAvatarFromSelfie(
        userId: avatar.userId,
        selfieBytes: bytes,
        fileName: '${DateTime.now().millisecondsSinceEpoch}.jpg',
      );

      if (glbUrl != null && glbUrl.isNotEmpty) {
        ref.read(avatarControllerProvider.notifier).updateAvatar(
              avatar.copyWith(
                modelGlbUrl: glbUrl,
                is3dMode: true,
              ),
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Selfie photo captured & 3D Face Avatar created! Rotate 360° to view.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isGenerating3D = false;
        });
      }
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final imagePath = await ImagePickerHelper.pickImage(source);
      if (imagePath != null && imagePath.isNotEmpty) {
        _updateCustomImage(imagePath);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Companion image selected!')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load image: $e')),
        );
      }
    }
  }

  void _showImageSourcePicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: AppColors.primaryLight),
              title: const Text('Choose from Gallery / Photos'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded, color: AppColors.primaryLight),
              title: const Text('Take a Photo with Camera'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final avatarState = ref.watch(avatarControllerProvider);
    final avatar = avatarState.avatar;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Design Your Companion'),
        actions: [
          TextButton(
            onPressed: avatarState.isLoading || _isGenerating3D
                ? null
                : () async {
                    final controller = ref.read(avatarControllerProvider.notifier);
                    controller.updateAvatar(
                      avatar.copyWith(
                        name: _nameController.text.trim(),
                        customImageUrl: _imageUrlController.text.trim().isEmpty ? null : _imageUrlController.text.trim(),
                      ),
                    );
                    final success = await controller.saveAvatar();
                    if (success && mounted) {
                      context.go('/topic-picker');
                    }
                  },
            child: const Text('Next', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Mode Selector Tabs (2D/Photo vs REAL 3D AVATAR 360°)
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      avatar: const Icon(Icons.face_rounded, size: 18),
                      label: const Text('Photo / 2D Avatar'),
                      selected: !avatar.is3dMode,
                      selectedColor: AppColors.primaryLight,
                      labelStyle: TextStyle(color: !avatar.is3dMode ? Colors.white : Colors.black87),
                      onSelected: (_) {
                        ref.read(avatarControllerProvider.notifier).updateAvatar(
                              avatar.copyWith(is3dMode: false),
                            );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      avatar: const Icon(Icons.view_in_ar_rounded, size: 18),
                      label: const Text('3D Avatar (360°)'),
                      selected: avatar.is3dMode,
                      selectedColor: AppColors.primaryLight,
                      labelStyle: TextStyle(color: avatar.is3dMode ? Colors.white : Colors.black87),
                      onSelected: (_) {
                        if (avatar.modelGlbUrl == null || avatar.modelGlbUrl!.isEmpty) {
                          _create3dAvatarFromSelfie();
                        } else {
                          ref.read(avatarControllerProvider.notifier).updateAvatar(
                                avatar.copyWith(is3dMode: true),
                              );
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Ambient Glowing Radial 3D / Hero Card
              Container(
                padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  gradient: const RadialGradient(
                    center: Alignment.center,
                    radius: 0.9,
                    colors: [
                      Color(0xFF8C7AE6),
                      Color(0xFF2E273A),
                      Color(0xFF181524),
                    ],
                    stops: [0.0, 0.6, 1.0],
                  ),
                  boxShadow: const [
                    BoxShadow(color: Colors.black45, blurRadius: 16, offset: Offset(0, 6)),
                  ],
                ),
                child: Column(
                  children: [
                    if (_isGenerating3D) ...[
                      const SizedBox(height: 40),
                      const CircularProgressIndicator(color: Colors.white),
                      const SizedBox(height: 16),
                      const Text(
                        'Generating 3D Face Avatar from Selfie Video...',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 40),
                    ] else ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.chevron_left_rounded, color: Colors.white70, size: 36),
                            onPressed: _previousPreset,
                          ),
                          avatar.is3dMode && avatar.modelGlbUrl != null
                              ? ModelViewer3DWidget(
                                  avatar: avatar,
                                  state: AvatarAnimState.happy,
                                  size: 160,
                                )
                              : AnimatedAvatarWidget(
                                  avatar: avatar,
                                  state: AvatarAnimState.happy,
                                  size: 160,
                                ),
                          IconButton(
                            icon: const Icon(Icons.chevron_right_rounded, color: Colors.white70, size: 36),
                            onPressed: _nextPreset,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        avatar.name.isEmpty ? 'Maitri' : avatar.name,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        avatar.is3dMode ? 'MODE: 3D INTERACTIVE (360°)' : 'PERSONALITY: ${avatar.personality.toUpperCase()}',
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 11,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),

                    // Avatar Face Selection Strip / Carousel
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: List.generate(_sampleImagePresets.length, (index) {
                            final preset = _sampleImagePresets[index];
                            final isSelected = avatar.customImageUrl == preset['url'];

                            return GestureDetector(
                              onTap: () => _selectPreset(index),
                              child: Container(
                                margin: const EdgeInsets.symmetric(horizontal: 6),
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSelected ? AppColors.primaryLight : Colors.transparent,
                                    width: 2.5,
                                  ),
                                ),
                                child: CircleAvatar(
                                  radius: 22,
                                  backgroundImage: NetworkImage(preset['url']!),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // "Create from my face" Selfie Video 3D Button
              ElevatedButton.icon(
                onPressed: _isGenerating3D ? null : _create3dAvatarFromSelfie,
                icon: const Icon(Icons.camera_front_rounded, color: Colors.amberAccent),
                label: const Text(
                  'Create 3D Avatar from My Face (Selfie Photo)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryLight,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 2,
                ),
              ),
              const SizedBox(height: 24),

              // Name Input
              TextField(
                controller: _nameController,
                style: TextStyle(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppColors.textPrimaryDark
                      : AppColors.textPrimaryLight,
                ),
                decoration: InputDecoration(
                  labelText: 'Companion Name',
                  prefixIcon: const Icon(Icons.badge_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onChanged: (val) {
                  ref.read(avatarControllerProvider.notifier).updateAvatar(
                        avatar.copyWith(name: val),
                      );
                },
              ),
              const SizedBox(height: 24),

              // Image Upload / Photo Mode Option
              const Text('Custom Companion Image', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 4),
              const Text(
                'Upload your own photo from device gallery/camera, or paste an image URL.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 12),

              OutlinedButton.icon(
                onPressed: _showImageSourcePicker,
                icon: const Icon(Icons.upload_file_rounded),
                label: const Text('Upload Photo from Gallery / Camera'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  side: const BorderSide(color: AppColors.primaryLight),
                ),
              ),
              const SizedBox(height: 12),

              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    SizedBox(
                      width: 200,
                      child: TextField(
                        controller: _imageUrlController,
                        style: TextStyle(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? AppColors.textPrimaryDark
                              : AppColors.textPrimaryLight,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Or Paste Image URL...',
                          prefixIcon: const Icon(Icons.link_rounded),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        ),
                        onChanged: (val) {
                          _updateCustomImage(val.trim().isEmpty ? null : val.trim());
                        },
                      ),
                    ),
                    if (avatar.customImageUrl != null && avatar.customImageUrl!.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.clear_rounded, color: Colors.redAccent),
                        onPressed: () => _updateCustomImage(null),
                        tooltip: 'Remove Custom Image',
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Personality Selector
              const Text('Personality Traits', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: _personalities.map((p) {
                  final isSelected = avatar.personality == p;
                  return ChoiceChip(
                    label: Text(p[0].toUpperCase() + p.substring(1)),
                    selected: isSelected,
                    selectedColor: AppColors.primaryLight,
                    labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.black87),
                    onSelected: (selected) {
                      if (selected) {
                        ref.read(avatarControllerProvider.notifier).updateAvatar(
                              avatar.copyWith(personality: p),
                            );
                      }
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),

              // Voice Pitch & Speed
              const Text('Voice Pitch & Speed', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('Pitch', style: TextStyle(fontSize: 12)),
                  Expanded(
                    child: Slider(
                      value: avatar.voicePitch,
                      min: 0.5,
                      max: 1.5,
                      divisions: 10,
                      label: avatar.voicePitch.toStringAsFixed(1),
                      onChanged: (val) {
                        ref.read(avatarControllerProvider.notifier).updateAvatar(
                              avatar.copyWith(voicePitch: val),
                            );
                      },
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  const Text('Speed', style: TextStyle(fontSize: 12)),
                  Expanded(
                    child: Slider(
                      value: avatar.voiceSpeed.clamp(0.1, 2.0),
                      min: 0.1,
                      max: 2.0,
                      divisions: 19,
                      label: avatar.voiceSpeed.toStringAsFixed(2),
                      onChanged: (val) {
                        ref.read(avatarControllerProvider.notifier).updateAvatar(
                              avatar.copyWith(voiceSpeed: val),
                            );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Current: ${avatar.voiceSpeed.toStringAsFixed(1)}x (1.0 = normal, higher = faster)',
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
              const SizedBox(height: 32),

              ElevatedButton(
                onPressed: avatarState.isLoading || _isGenerating3D
                    ? null
                    : () async {
                        final controller = ref.read(avatarControllerProvider.notifier);
                        controller.updateAvatar(
                          avatar.copyWith(
                            name: _nameController.text.trim(),
                            customImageUrl: _imageUrlController.text.trim().isEmpty ? null : _imageUrlController.text.trim(),
                          ),
                        );
                        final success = await controller.saveAvatar();
                        if (success && mounted) {
                          context.go('/topic-picker');
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryLight,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: avatarState.isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Save & Select Topics', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

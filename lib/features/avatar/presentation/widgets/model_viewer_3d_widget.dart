import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import '../../domain/avatar_model.dart';
import 'animated_avatar_widget.dart';

class ModelViewer3DWidget extends StatefulWidget {
  final AvatarModel avatar;
  final AvatarAnimState state;
  final double size;

  const ModelViewer3DWidget({
    super.key,
    required this.avatar,
    this.state = AvatarAnimState.idle,
    this.size = 200,
  });

  @override
  State<ModelViewer3DWidget> createState() => _ModelViewer3DWidgetState();
}

class _ModelViewer3DWidgetState extends State<ModelViewer3DWidget> {
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _resetLoadingState();
  }

  @override
  void didUpdateWidget(ModelViewer3DWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.avatar.modelGlbUrl != widget.avatar.modelGlbUrl) {
      _resetLoadingState();
    }
  }

  void _resetLoadingState() {
    setState(() {
      _isLoading = true;
    });
    // Hide loading indicator after a delay to allow model to load
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final glbUrl = widget.avatar.modelGlbUrl;

    if (glbUrl == null || glbUrl.isEmpty) {
      return AnimatedAvatarWidget(avatar: widget.avatar, state: widget.state, size: widget.size);
    }

    // Determine 3D animation clip based on current conversation state
    String? animationName = 'Idle';
    if (widget.state == AvatarAnimState.talking) {
      animationName = 'Wave'; 
    } else if (widget.state == AvatarAnimState.happy) {
      animationName = 'Dance'; 
    }

    if (glbUrl.contains('Astronaut') || glbUrl.contains('readyplayer.me')) {
      // These models don't have Wave/Dance animations baked in.
      animationName = null;
    }

    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white24, width: 2),
      ),
      child: ClipOval(
        child: Stack(
          children: [
            ModelViewer(
              src: glbUrl,
              alt: "3D Avatar Model of ${widget.avatar.name}",
              autoRotate: widget.state == AvatarAnimState.idle,
              cameraControls: true,
              animationName: animationName,
              autoPlay: true,
              disableZoom: false,
              shadowIntensity: 1,
              ar: false,
            ),
            if (_isLoading)
              Container(
                color: Colors.black26,
                child: const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

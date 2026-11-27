import 'dart:io';
import 'package:flutter/foundation.dart';

class Model3DValidator {
  // Recommended polygon count for mobile performance
  static const int minPolygons = 10000;
  static const int maxPolygons = 50000;
  static const int recommendedPolygons = 30000;

  // Supported formats
  static const List<String> supportedFormats = ['.glb', '.gltf'];

  // ARKit Blendshapes (52 standard blendshapes for facial expressions)
  static const List<String> arkitBlendshapes = [
    'eyeBlinkLeft', 'eyeBlinkRight', 'eyeSquintLeft', 'eyeSquintRight',
    'eyeWideLeft', 'eyeWideRight', 'eyeLookDownLeft', 'eyeLookDownRight',
    'eyeLookUpLeft', 'eyeLookUpRight', 'eyeLookInLeft', 'eyeLookInRight',
    'eyeLookOutLeft', 'eyeLookOutRight', 'browDownLeft', 'browDownRight',
    'browInnerUp', 'browOuterUpLeft', 'browOuterUpRight', 'cheekPuff',
    'cheekSquintLeft', 'cheekSquintRight', 'jawOpen', 'jawForward',
    'jawLeft', 'jawRight', 'mouthClose', 'mouthFunnel',
    'mouthDimpleLeft', 'mouthDimpleRight', 'mouthFrownLeft', 'mouthFrownRight',
    'mouthLeft', 'mouthRight', 'mouthPressLeft', 'mouthPressRight',
    'mouthLowerDownLeft', 'mouthLowerDownRight', 'mouthRollLower',
    'mouthRollUpper', 'mouthShrugLower', 'mouthShrugUpper', 'mouthPucker',
    'mouthStretchLeft', 'mouthStretchRight', 'mouthSmileLeft', 'mouthSmileRight',
    'tongueOut', 'noseSneerLeft', 'noseSneerRight', 'headPitch',
    'headYaw', 'headRoll',
  ];

  /// Validate 3D model URL format
  static ModelValidationResult validateUrl(String url) {
    if (url.isEmpty) {
      return ModelValidationResult(
        isValid: false,
        error: 'Model URL is empty',
      );
    }

    final lowerUrl = url.toLowerCase();
    final hasValidExtension = supportedFormats.any((ext) => lowerUrl.endsWith(ext));

    if (!hasValidExtension) {
      return ModelValidationResult(
        isValid: false,
        error: 'Model must be in .glb or .gltf format',
      );
    }

    return ModelValidationResult(isValid: true);
  }

  /// Validate local 3D model file
  static Future<ModelValidationResult> validateFile(String filePath) async {
    try {
      final file = File(filePath);
      
      if (!await file.exists()) {
        return ModelValidationResult(
          isValid: false,
          error: 'File does not exist',
        );
      }

      // Check file extension
      final validation = validateUrl(filePath);
      if (!validation.isValid) {
        return validation;
      }

      // Check file size (GLB files should be reasonable)
      final fileSize = await file.length();
      final fileSizeMB = fileSize / (1024 * 1024);

      if (fileSizeMB > 50) {
        return ModelValidationResult(
          isValid: false,
          error: 'Model file too large (max 50MB, current: ${fileSizeMB.toStringAsFixed(1)}MB)',
        );
      }

      // Note: Actual polygon count validation requires parsing GLB binary format
      // This is a simplified check. For production, use a proper GLB parser library
      // or validate on the backend before serving to clients
      
      return ModelValidationResult(
        isValid: true,
        warning: 'Polygon count validation requires backend parsing. Ensure model has $recommendedPolygons polygons or fewer for optimal mobile performance.',
      );
    } catch (e) {
      return ModelValidationResult(
        isValid: false,
        error: 'File validation error: $e',
      );
    }
  }

  /// Get optimization recommendations
  static String getOptimizationRecommendations() {
    return '''
3D Model Optimization Guidelines:
• Format: Use .glb (binary) for better performance than .gltf
• Polygons: Keep between 10,000 - 50,000 (recommended: 30,000)
• Textures: Use compressed textures (JPEG/PNG, max 1024x1024)
• Blendshapes: Include ARKit-compatible blendshapes for expressions
• File Size: Keep under 50MB for mobile
• Rigging: Ensure proper bone hierarchy for animations
• LOD: Consider Level of Detail for complex models
''';
  }

  /// Check if model URL is from a trusted source
  static bool isTrustedSource(String url) {
    final trustedDomains = [
      'modelviewer.dev',
      'raw.githubusercontent.com',
      'sketchfab.com',
      'poly.google.com',
    ];
    
    return trustedDomains.any((domain) => url.toLowerCase().contains(domain));
  }

  /// Validate ARKit Blendshapes compatibility
  /// Note: This is a basic check. Full validation requires parsing the GLB file
  /// and checking mesh morph targets. This should be done on the backend.
  static ModelValidationResult validateBlendshapesCompatibility() {
    return ModelValidationResult(
      isValid: true,
      warning: 'Blendshapes validation requires GLB file parsing. Ensure your 3D model includes ARKit-compatible blendshapes (52 standard shapes) for proper facial expressions. Key blendshapes: mouthSmileLeft, mouthSmileRight, jawOpen, eyeBlinkLeft, eyeBlinkRight, browInnerUp, etc.',
    );
  }

  /// Get required blendshapes for basic expressions
  static List<String> getRequiredBlendshapesForExpressions() {
    return [
      'mouthSmileLeft',
      'mouthSmileRight',
      'jawOpen',
      'eyeBlinkLeft',
      'eyeBlinkRight',
      'browInnerUp',
      'browOuterUpLeft',
      'browOuterUpRight',
    ];
  }
}

class ModelValidationResult {
  final bool isValid;
  final String? error;
  final String? warning;

  ModelValidationResult({
    required this.isValid,
    this.error,
    this.warning,
  });
}

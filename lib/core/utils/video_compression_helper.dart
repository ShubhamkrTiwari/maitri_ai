import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_compress/video_compress.dart';

class VideoCompressionHelper {
  static const int maxResolution = 720; // 720p
  static const int maxFileSizeMB = 10;
  static const int maxDurationSeconds = 30; // Increased to 30 seconds - duration check disabled on web
  static const int minDurationSeconds = 1; // Reduced to 1 second

  /// Compress video to 720p and ensure it's under 10MB
  static Future<XFile?> compressVideo(XFile videoFile) async {
    try {
      if (kDebugMode) debugPrint('Starting video compression...');

      // Get video info first
      final info = await VideoCompress.compressVideo(
        videoFile.path,
        quality: VideoQuality.DefaultQuality,
        deleteOrigin: false,
        includeAudio: true,
      );

      if (info == null) {
        if (kDebugMode) debugPrint('Video compression failed: null result');
        return null;
      }

      // Check file size
      final fileSize = await File(info.file!.path).length();
      final fileSizeMB = fileSize / (1024 * 1024);

      if (kDebugMode) {
        final originalSize = await videoFile.length();
        debugPrint('Original size: ${originalSize / (1024 * 1024)} MB');
        debugPrint('Compressed size: $fileSizeMB MB');
      }

      // If still too large, try lower quality
      if (fileSizeMB > maxFileSizeMB) {
        if (kDebugMode) debugPrint('File still too large, trying lower quality...');
        final lowQualityInfo = await VideoCompress.compressVideo(
          videoFile.path,
          quality: VideoQuality.LowQuality,
          deleteOrigin: false,
          includeAudio: true,
        );

        if (lowQualityInfo?.file != null) {
          final lowQualitySize = await File(lowQualityInfo!.file!.path).length();
          if (lowQualitySize / (1024 * 1024) <= maxFileSizeMB) {
            return XFile(lowQualityInfo.file!.path);
          }
        }
      }

      // Return compressed file if it meets requirements
      if (fileSizeMB <= maxFileSizeMB) {
        return XFile(info.file!.path);
      } else {
        if (kDebugMode) debugPrint('Compressed video exceeds $maxFileSizeMB MB limit');
        return null;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Video compression error: $e');
      return null;
    }
  }

  /// Validate video meets requirements
  static Future<VideoValidationResult> validateVideo(XFile videoFile) async {
    try {
      // Check file size
      final fileSize = await videoFile.length();
      final fileSizeMB = fileSize / (1024 * 1024);

      if (fileSizeMB > maxFileSizeMB) {
        return VideoValidationResult(
          isValid: false,
          error: 'Video size exceeds $maxFileSizeMB MB limit (current: ${fileSizeMB.toStringAsFixed(1)} MB)',
        );
      }

      // Get video metadata
      final metadata = await VideoCompress.getMediaInfo(videoFile.path);

      // Check duration (skip on web as video_compress may not work properly)
      final duration = metadata.duration ?? 0;
      if (kDebugMode) debugPrint('Video duration: ${duration.toStringAsFixed(1)}s (max: $maxDurationSeconds, min: $minDurationSeconds)');
      
      // Only check duration if not on web and duration is available
      if (!kIsWeb && duration > 0) {
        if (duration > maxDurationSeconds) {
          return VideoValidationResult(
            isValid: false,
            error: 'Video too long (max $maxDurationSeconds seconds, current: ${duration.toStringAsFixed(1)}s)',
          );
        }

        if (duration < minDurationSeconds) {
          return VideoValidationResult(
            isValid: false,
            error: 'Video too short (min $minDurationSeconds seconds, current: ${duration.toStringAsFixed(1)}s)',
          );
        }
      }

      // Check resolution
      final width = metadata.width ?? 0;
      final height = metadata.height ?? 0;

      if (width > maxResolution || height > maxResolution) {
        return VideoValidationResult(
          isValid: false,
          error: 'Resolution too high (max ${maxResolution}p, current: ${width}x$height)',
        );
      }

      // Check format (should be MP4)
      if (!videoFile.path.toLowerCase().endsWith('.mp4')) {
        return VideoValidationResult(
          isValid: false,
          error: 'Video must be in MP4 format',
        );
      }

      return VideoValidationResult(isValid: true);
    } catch (e) {
      return VideoValidationResult(
        isValid: false,
        error: 'Validation failed: $e',
      );
    }
  }

  /// Get validation instructions for user
  static String getValidationInstructions() {
    return '''
Video Requirements:
• Duration: 1-30 seconds
• Resolution: Maximum 720p
• Format: MP4 (H.264 codec)
• File size: Under 10MB
• Lighting: Good lighting, face clearly visible
• Position: Face directly facing camera
• Background: Clean, uncluttered background
''';
  }
}

class VideoValidationResult {
  final bool isValid;
  final String? error;

  VideoValidationResult({required this.isValid, this.error});
}

abstract class AvatarProvider {
  /// Generate a 3D .glb avatar model from a selfie image file/bytes
  Future<String?> generate3dAvatarFromSelfie({
    required String userId,
    required List<int> selfieBytes,
    required String fileName,
  });

  /// Delete selfie photo & 3D model
  Future<void> delete3dAvatarModel(String userId);
}

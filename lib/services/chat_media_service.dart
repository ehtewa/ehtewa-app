import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';

import 'image_tools.dart';
import 'media_service.dart';
import 'storage_service.dart';
import 'tus_uploader.dart';

/// رفع صور وفيديوهات الشات: ضغط معقول وبعدها رفع على باكِت الشات.
class ChatMediaService {
  static const String bucket = 'chat_media';

  static String _id() {
    final String uid = FirebaseAuth.instance.currentUser?.uid ?? 'u';
    return '${DateTime.now().millisecondsSinceEpoch}_${uid.hashCode.abs()}';
  }

  static Future<String> uploadImage(File file) async {
    final File small = await ImageTools.resized(file, maxWidth: 1080, quality: 82) ?? file;
    final String name = '${_id()}.jpg';
    await StorageService.uploadFile(
      file: small,
      path: name,
      bucket: bucket,
      contentType: 'image/jpeg',
    );
    return StorageService.publicUrl(bucket, name);
  }

  static Future<String> uploadVideo(
    File file, {
    void Function(int sent, int total, double speed, int attempt)? onProgress,
  }) async {
    final String compressedPath = await MediaService.compress720(file.path);
    final String name = '${_id()}.mp4';
    final TusUploader uploader = TusUploader(
      file: File(compressedPath),
      bucket: bucket,
      objectPath: name,
      onProgress: onProgress,
    );
    await uploader.upload();
    return StorageService.publicUrl(bucket, name);
  }
}

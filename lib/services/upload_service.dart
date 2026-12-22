import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'media_service.dart';
import 'storage_service.dart';

/// رفع فيديو من الموبايل: ضغط 720 ← صورة مصغرة ← رفع ← حفظ في Firestore ← إشعار.
class UploadService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static Future<String> uploadVideo({
    required File video,
    required String title,
    required String description,
    required bool isFree,
    required String category,
    required String adminEmail,
    void Function(String stage)? onStage,
  }) async {
    final docId = _db.collection('videos').doc().id;

    onStage?.call('compress');
    final compressedPath = await MediaService.compress720(video.path);
    final compressed = File(compressedPath);

    onStage?.call('thumb');
    final thumbPath = await MediaService.thumbnail(compressedPath, atMs: 1000);
    final durationSec = await _durationSeconds(compressedPath);

    onStage?.call('upload_video');
    final videoPath = '$docId.mp4';
    await StorageService.uploadFile(
      file: compressed,
      path: videoPath,
      bucket: 'videos',
      contentType: 'video/mp4',
    );

    onStage?.call('upload_thumb');
    var thumbUrl = '';
    if (thumbPath != null) {
      thumbUrl = await StorageService.uploadThumb(File(thumbPath), '$docId.jpg');
    }

    onStage?.call('save');
    await _db.collection('videos').doc(docId).set({
      'title': title.trim(),
      'description': description.trim(),
      'durationSec': durationSec,
      'isFree': isFree,
      'thumb': thumbUrl,
      'views': 0,
      'likes': 0,
      'comments': 0,
      'category': category,
      'isNew': true,
      'storagePath': videoPath,
      'createdBy': adminEmail,
      'createdAt': FieldValue.serverTimestamp(),
    });
    // بنسيب اللينك القديم متوافق مع أي نسخة قديمة.
    await _db.collection('videoLinks').doc(docId).set({
      'storagePath': videoPath,
      'bucket': 'videos',
    });

    onStage?.call('notify');
    try {
      await StorageService.notifyNewVideo(title: title.trim(), videoId: docId);
    } catch (_) {
      // الإشعار مش هيوقف الرفع.
    }

    try {
      if (compressed.path != video.path && await compressed.exists()) await compressed.delete();
      if (thumbPath != null) {
        final t = File(thumbPath);
        if (await t.exists()) await t.delete();
      }
    } catch (_) {}

    onStage?.call('done');
    return docId;
  }

  /// رفع صورة: الملف في باكِت الصور الخاص، وبيتسجّل في Firestore مع علامة مجاني/مقفول.
  static Future<String> uploadPhoto({
    required File image,
    required bool isFree,
    required String adminEmail,
    void Function(String stage)? onStage,
  }) async {
    final docId = _db.collection('photos').doc().id;
    final path = '$docId.jpg';
    onStage?.call('upload_photo');
    await StorageService.uploadFile(
      file: image,
      path: path,
      bucket: 'photos',
      contentType: 'image/jpeg',
    );
    onStage?.call('save');
    await _db.collection('photos').doc(docId).set({
      'isFree': isFree,
      'thumb': '',
      'storagePath': path,
      'createdBy': adminEmail,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _db.collection('photoLinks').doc(docId).set({
      'storagePath': path,
      'bucket': 'photos',
    });
    onStage?.call('done');
    return docId;
  }

  static Future<int> _durationSeconds(String path) async {
    try {
      final ms = await MediaService.durationMs(path);
      return (ms / 1000).round();
    } catch (_) {
      return 0;
    }
  }
}

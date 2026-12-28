import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'image_tools.dart';
import 'media_service.dart';
import 'storage_service.dart';
import 'tus_uploader.dart';

/// رفع فيديو من الموبايل: ضغط 720 ← صورة مصغرة ← رفع مُستكمَل ← حفظ في Firestore ← إشعار.
class UploadService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;
  static const String _pendingKey = 'pending_video_upload';

  static Future<String> uploadVideo({
    required File video,
    required String title,
    required String description,
    required bool isFree,
    required String category,
    bool isStory = false,
    required String adminEmail,
    void Function(String stage)? onStage,
    void Function(int sent, int total, double bytesPerSecond, int attempt)? onProgress,
    void Function(String message)? onLog,
  }) async {
    final String docId = _db.collection('videos').doc().id;
    final String videoPath = '$docId.mp4';

    onStage?.call('compress');
    final String compressedPath = await MediaService.compress720(video.path);
    final File compressed = File(compressedPath);

    onStage?.call('thumb');
    final String? thumbPath = await MediaService.thumbnail(compressedPath, atMs: 1000);
    final int durationSec = await _durationSeconds(compressedPath);

    onStage?.call('upload_video');
    final TusUploader uploader = TusUploader(
      file: compressed,
      bucket: 'videos',
      objectPath: videoPath,
      onProgress: onProgress,
      onLog: onLog,
    );
    final String sessionUrl = await uploader.create();

    // بنحفظ حالة الرفع عشان لو التطبيق اتقفل نقدر نكمّل من نفس المكان.
    await _savePending(<String, dynamic>{
      'docId': docId,
      'videoPath': videoPath,
      'sessionUrl': sessionUrl,
      'compressedPath': compressedPath,
      'thumbPath': thumbPath ?? '',
      'title': title.trim(),
      'description': description.trim(),
      'isFree': isFree,
      'category': category,
      'isStory': isStory,
      'adminEmail': adminEmail,
      'durationSec': durationSec,
    });

    await uploader.upload(resumeUrl: sessionUrl);
    return _finish(docId: docId, videoPath: videoPath, thumbPath: thumbPath, isFree: isFree,
        title: title, description: description, category: category,
        adminEmail: adminEmail, durationSec: durationSec, isStory: isStory, onStage: onStage,
        compressed: compressed);
  }

  /// هل في رفع اتقطع ومحتاج نكمّله؟
  static Future<Map<String, dynamic>?> pendingUpload() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_pendingKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Future<void> cancelPending() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pendingKey);
  }

  /// بيكمّل الرفع اللي اتقطع من نفس الجلسة (بدون ما يبدأ من الأول).
  static Future<String> resumePending({
    void Function(String stage)? onStage,
    void Function(int sent, int total, double bytesPerSecond, int attempt)? onProgress,
    void Function(String message)? onLog,
  }) async {
    final Map<String, dynamic>? pending = await pendingUpload();
    if (pending == null) {
      throw TusException('no_pending', 'مفيش رفع محفوظ نكمّله');
    }
    final File compressed = File(pending['compressedPath'] as String);
    if (!await compressed.exists()) {
      await cancelPending();
      throw TusException('file_gone', 'ملف الفيديو المؤقت اتمسح من الجهاز — لازم تختار الفيديو تاني');
    }
    onStage?.call('upload_video');
    final TusUploader uploader = TusUploader(
      file: compressed,
      bucket: 'videos',
      objectPath: pending['videoPath'] as String,
      onProgress: onProgress,
      onLog: onLog,
    );
    await uploader.upload(resumeUrl: pending["sessionUrl"] as String?);
    final String? thumbPath = (pending['thumbPath'] as String?)?.isEmpty == true
        ? null
        : pending['thumbPath'] as String?;
    return _finish(
      docId: pending['docId'] as String,
      videoPath: pending['videoPath'] as String,
      thumbPath: thumbPath,
      isFree: pending['isFree'] as bool? ?? false,
      title: pending['title'] as String? ?? '',
      description: pending['description'] as String? ?? '',
      category: pending['category'] as String? ?? 'dance',
      adminEmail: pending['adminEmail'] as String? ?? '',
      durationSec: (pending['durationSec'] as num?)?.toInt() ?? 0,
      isStory: pending['isStory'] as bool? ?? false,
      onStage: onStage,
      compressed: compressed,
    );
  }

  static Future<String> _finish({
    required String docId,
    required String videoPath,
    required String? thumbPath,
    required bool isFree,
    required String title,
    required String description,
    required String category,
    required String adminEmail,
    required int durationSec,
    bool isStory = false,
    void Function(String stage)? onStage,
    required File compressed,
  }) async {
    onStage?.call('upload_thumb');
    String thumbUrl = '';
    String clearThumbPath = '';
    if (thumbPath != null && thumbPath.isNotEmpty) {
      final File frame = File(thumbPath);
      if (await frame.exists()) {
        final File? clear = await ImageTools.clearThumb(frame);
        if (isFree) {
          if (clear != null) thumbUrl = await StorageService.uploadThumb(clear, '$docId.jpg');
        } else {
          final File? blurred = await ImageTools.blurredThumb(frame);
          if (blurred != null) thumbUrl = await StorageService.uploadThumb(blurred, '$docId.jpg');
          if (clear != null) {
            clearThumbPath = '$docId.jpg';
            await StorageService.uploadFile(
              file: clear,
              path: clearThumbPath,
              bucket: 'thumbs_clear',
              contentType: 'image/jpeg',
            );
          }
        }
      }
    }

    // معاينة ٥ ثواني للمقفول: مقطع صغير من غير صوت في باكِت عام،
    // عشان غير المشترك يشوف بداية الفيديو قبل ما يتقفل.
    String previewUrl = '';
    if (!isFree) {
      onStage?.call('preview');
      try {
        final String? clip = await MediaService.clip5s(compressed.path);
        if (clip != null) {
          final String previewPath = 'pv_$docId.mp4';
          await StorageService.uploadFile(
            file: File(clip),
            path: previewPath,
            bucket: 'thumbs',
            contentType: 'video/mp4',
          );
          previewUrl = '${StorageService.supabaseUrl}/storage/v1/object/public/thumbs/$previewPath';
        }
      } catch (_) {
        previewUrl = '';
      }
    }

    onStage?.call('save');
    await _db.collection('videos').doc(docId).set(<String, dynamic>{
      'title': title.trim(),
      'description': description.trim(),
      'durationSec': durationSec,
      'isFree': isFree,
      'thumb': thumbUrl,
      'thumbPath': clearThumbPath,
      'views': 0,
      'likes': 0,
      'comments': 0,
      'category': category,
      'isStory': isStory,
      'previewUrl': previewUrl,
      'isNew': true,
      'storagePath': videoPath,
      'createdBy': adminEmail,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _db.collection('videoLinks').doc(docId).set(<String, dynamic>{
      'storagePath': videoPath,
      'bucket': 'videos',
    });

    // كارت المعاينة اللي صفحات الشير بتتولد منه (og:title / og:image).
    await _shareCard(
      docId,
      type: 'video',
      title: title.trim(),
      description: description.trim(),
      thumb: thumbUrl,
      isFree: isFree,
    );

    onStage?.call('notify');
    try {
      await StorageService.notifyNewVideo(title: title.trim(), videoId: docId);
    } catch (_) {}
    // بنطلب توليد صفحة المعاينة فورًا (نفس مسار الصور) بدل ما نستنى الـcron.
    try {
      await StorageService.refreshPhotoPage(docId);
    } catch (_) {}

    await cancelPending();
    try {
      if (await compressed.exists()) await compressed.delete();
      if (thumbPath != null && thumbPath.isNotEmpty) {
        final File t = File(thumbPath);
        if (await t.exists()) await t.delete();
      }
    } catch (_) {}

    onStage?.call('done');
    return docId;
  }

  static Future<void> _savePending(Map<String, dynamic> data) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pendingKey, jsonEncode(data));
  }

  /// رفع صورة: الملف في باكِت الصور الخاص، وبيتسجّل في Firestore مع علامة مجاني/مقفول.
  static Future<String> uploadPhoto({
    required File image,
    String title = '',
    required bool isFree,
    required String adminEmail,
    void Function(String stage)? onStage,
    void Function(int sent, int total, double bytesPerSecond, int attempt)? onProgress,
  }) async {
    final String docId = _db.collection('photos').doc().id;
    final String path = '$docId.jpg';
    onStage?.call('upload_photo');
    final File full = await ImageTools.resized(image) ?? image;
    final TusUploader uploader = TusUploader(
      file: full,
      bucket: 'photos',
      objectPath: path,
      contentType: 'image/jpeg',
      onProgress: onProgress,
    );
    await uploader.upload();
    onStage?.call('thumb');
    String thumbUrl = '';
    String clearThumbPath = '';
    final File? clear = await ImageTools.clearThumb(image);
    if (isFree) {
      if (clear != null) thumbUrl = await StorageService.uploadThumb(clear, 'p_$docId.jpg');
    } else {
      final File? blurred = await ImageTools.blurredThumb(image);
      if (blurred != null) thumbUrl = await StorageService.uploadThumb(blurred, 'p_$docId.jpg');
      if (clear != null) {
        clearThumbPath = 'p_$docId.jpg';
        await StorageService.uploadFile(
          file: clear,
          path: clearThumbPath,
          bucket: 'photos_clear',
          contentType: 'image/jpeg',
        );
      }
    }
    onStage?.call('save');
    await _db.collection('photos').doc(docId).set(<String, dynamic>{
      'title': title.trim(),
      'isFree': isFree,
      'thumb': thumbUrl,
      'thumbPath': clearThumbPath,
      'storagePath': path,
      'createdBy': adminEmail,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _db.collection('photoLinks').doc(docId).set(<String, dynamic>{
      'storagePath': path,
      'bucket': 'photos',
    });

    await _shareCard(docId, type: 'photo', title: title.trim(), thumb: thumbUrl, isFree: isFree);
    try {
      await StorageService.refreshPhotoPage(docId);
    } catch (_) {}
    onStage?.call('done');
    return docId;
  }

  static Future<int> _durationSeconds(String path) async {
    try {
      final int ms = await MediaService.durationMs(path);
      return (ms / 1000).round();
    } catch (_) {
      return 0;
    }
  }

  /// بيكتب كارت المعاينة اللي tool/share_pages.py بيبني منه صفحة الشير.
  /// من غيره اللينك بيرجع صفحة 404 العامة (عنوان وصورة الأيقونة).
  static Future<void> _shareCard(
    String id, {
    required String type,
    required String title,
    String description = '',
    required String thumb,
    required bool isFree,
  }) async {
    try {
      await _db.collection('shareCards').doc(id).set(<String, dynamic>{
        'type': type,
        'title': title,
        'description': description,
        'thumb': thumb,
        'isFree': isFree,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }
}

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'chat_service.dart';
import 'net.dart';

import '../models.dart';

class ContentService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  /// بيانات معاينة للمعاينة ولقطات الشاشة فقط — null في الإنتاج.
  static List<VideoItem>? demoVideos;
  static List<PhotoItem>? demoPhotos;

  static Stream<List<VideoItem>> videos({String? category}) {
    final List<VideoItem>? demo = demoVideos;
    if (demo != null) return Stream<List<VideoItem>>.value(demo);
    Query<Map<String, dynamic>> q = _db.collection('videos');
    if (category != null) {
      q = q.where('category', isEqualTo: category);
    }
    return q.snapshots().map((QuerySnapshot<Map<String, dynamic>> s) {
      final list = s.docs.map(VideoItem.fromDoc).toList();
      list.sort((a, b) {
        final ad = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bd = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bd.compareTo(ad);
      });
      return list;
    });
  }

  static Stream<List<PhotoItem>> photos() {
    final List<PhotoItem>? demo = demoPhotos;
    if (demo != null) return Stream<List<PhotoItem>>.value(demo);
    return _db.collection('photos').snapshots().map((QuerySnapshot<Map<String, dynamic>> s) {
      final list = s.docs.map(PhotoItem.fromDoc).toList();
      list.sort((a, b) {
        final ad = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bd = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bd.compareTo(ad);
      });
      return list;
    });
  }

  static Future<VideoItem?> videoById(String id) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> d =
          await _db.collection('videos').doc(id).get();
      if (!d.exists) return null;
      return VideoItem.fromDoc(d);
    } catch (_) {
      return null;
    }
  }

  static Future<PhotoItem?> photoById(String id) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> d =
          await _db.collection('photos').doc(id).get();
      if (!d.exists) return null;
      return PhotoItem.fromDoc(d);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> videoUrl(String id) async {
    try {
      final doc = await netCall(() => _db.collection('videoLinks').doc(id).get());
      final url = doc.data()?['url'] as String?;
      return (url == null || url.isEmpty) ? null : url;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> photoUrl(String id) async {
    try {
      final doc = await netCall(() => _db.collection('photoLinks').doc(id).get());
      final url = doc.data()?['url'] as String?;
      return (url == null || url.isEmpty) ? null : url;
    } catch (_) {
      return null;
    }
  }

  static Stream<bool> liked(String videoId, String uid) {
    try {
      return _db
          .collection('likes')
          .doc('${uid}_$videoId')
          .snapshots()
          .map((DocumentSnapshot<Map<String, dynamic>> d) => d.exists);
    } catch (_) {
      return Stream<bool>.value(false);
    }
  }

  static Future<void> setLike(String videoId, String uid, bool like) async {
    final likeRef = _db.collection('likes').doc('${uid}_$videoId');
    final videoRef = _db.collection('videos').doc(videoId);
    if (like) {
      await likeRef.set(<String, dynamic>{
        'uid': uid,
        'videoId': videoId,
        'createdAt': FieldValue.serverTimestamp(),
      });
      await videoRef.update(<String, dynamic>{'likes': FieldValue.increment(1)});
      if (uid != kAdminUid) {
        unawaited(ChatService.notifyUser(kAdminUid, 'عمل لايك على فيديو', 'like'));
      }
    } else {
      await likeRef.delete();
      await videoRef.update(<String, dynamic>{'likes': FieldValue.increment(-1)});
    }
  }

  static Future<void> bumpViews(String videoId) async {
    try {
      await _db.collection('videos').doc(videoId).update(<String, dynamic>{
        'views': FieldValue.increment(1),
      });
    } catch (_) {}
  }
}

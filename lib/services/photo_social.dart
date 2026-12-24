import 'package:cloud_firestore/cloud_firestore.dart';

import '../models.dart';
import 'chat_service.dart';

/// لايكات الصور — بتتخزن في نفس مجموعة likes اللي الفيديوهات بتستخدمها.
class PhotoSocial {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static Stream<bool> liked(String photoId, String uid) {
    if (uid.isEmpty) return Stream<bool>.value(false);
    return _db
        .collection('likes')
        .doc('${uid}_$photoId')
        .snapshots()
        .map((DocumentSnapshot<Map<String, dynamic>> d) => d.exists);
  }

  static Stream<int> likeCount(String photoId) {
    return _db
        .collection('likes')
        .where('videoId', isEqualTo: photoId)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> s) => s.docs.length);
  }

  static Future<void> setLike(String photoId, String uid, bool like) async {
    final DocumentReference<Map<String, dynamic>> ref =
        _db.collection('likes').doc('${uid}_$photoId');
    if (like) {
      await ref.set(<String, dynamic>{
        'uid': uid,
        'videoId': photoId,
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (uid != kAdminUid) {
        ChatService.notifyUser(kAdminUid, 'عمل لايك على صورة', 'like');
      }
    } else {
      await ref.delete();
    }
  }
}

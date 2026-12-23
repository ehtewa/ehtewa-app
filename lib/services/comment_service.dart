import 'package:cloud_firestore/cloud_firestore.dart';

class CommentItem {
  final String id;
  final String uid;
  final String email;
  final String text;
  final DateTime? createdAt;

  CommentItem({
    required this.id,
    required this.uid,
    required this.email,
    required this.text,
    required this.createdAt,
  });

  factory CommentItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return CommentItem(
      id: doc.id,
      uid: (d['uid'] ?? '') as String,
      email: (d['email'] ?? '') as String,
      text: (d['text'] ?? '') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  String get name {
    final at = email.indexOf('@');
    return at > 0 ? email.substring(0, at) : email;
  }
}

class CommentService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static Stream<List<CommentItem>> comments(String videoId) {
    return _db
        .collection('videos')
        .doc(videoId)
        .collection('comments')
        .orderBy('createdAt', descending: true)
        .limit(200)
        .snapshots()
        .map((s) => s.docs.map(CommentItem.fromDoc).toList());
  }

  static Future<void> add(String videoId, String uid, String email, String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    await _db.collection('videos').doc(videoId).collection('comments').add({
      'uid': uid,
      'email': email,
      'text': trimmed,
      'createdAt': FieldValue.serverTimestamp(),
    });
    try {
      await _db.collection('videos').doc(videoId).update({'commentCount': FieldValue.increment(1)});
    } catch (_) {}
  }

  static Future<void> delete(String videoId, String commentId) async {
    await _db.collection('videos').doc(videoId).collection('comments').doc(commentId).delete();
    try {
      await _db.collection('videos').doc(videoId).update({'commentCount': FieldValue.increment(-1)});
    } catch (_) {}
  }
}

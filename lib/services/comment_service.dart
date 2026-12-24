import 'package:cloud_firestore/cloud_firestore.dart';

import '../models.dart';

class CommentItem {
  final String id;
  final String uid;
  final String email;
  final String displayNameRaw;
  final String text;
  final DateTime? createdAt;

  CommentItem({
    required this.id,
    required this.uid,
    required this.email,
    this.displayNameRaw = '',
    required this.text,
    required this.createdAt,
  });

  factory CommentItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return CommentItem(
      id: doc.id,
      uid: (d['uid'] ?? '') as String,
      email: (d['email'] ?? '') as String,
      displayNameRaw: (d['name'] ?? '').toString(),
      text: (d['text'] ?? '') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  /// الاسم اللي بيتعرض — مش الإيميل أبدًا.
  String get name {
    if (displayNameRaw.trim().isNotEmpty) return displayNameRaw.trim();
    if (uid == kAdminUid) return kAdminDisplayName;
    if (uid.isEmpty) return 'مستخدم';
    int h = 0;
    for (final int c in uid.codeUnits) {
      h = (h * 31 + c) % 9000;
    }
    return 'مستخدم ${h + 1000}';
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

  static Future<void> add(String videoId, String uid, String email, String text, {String name = ''}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    await _db.collection('videos').doc(videoId).collection('comments').add({
      'uid': uid,
      'email': email,
      'name': name,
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

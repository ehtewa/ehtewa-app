import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models.dart';
import 'chat_service.dart';
import 'notification_service.dart';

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

  static Set<String> _blocked = <String>{};
  static DateTime _blockedAt = DateTime.fromMillisecondsSinceEpoch(0);

  static Future<Set<String>> _blockedOnce() async {
    if (DateTime.now().difference(_blockedAt).inSeconds < 30) return _blocked;
    final String uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) return _blocked;
    try {
      final QuerySnapshot<Map<String, dynamic>> b =
          await _db.collection('users').doc(uid).collection('blocks').get();
      _blocked = b.docs.map((QueryDocumentSnapshot<Map<String, dynamic>> d) => d.id).toSet();
      _blockedAt = DateTime.now();
    } catch (_) {}
    return _blocked;
  }

  static Stream<List<CommentItem>> comments(String videoId) {
    return _db
        .collection('videos')
        .doc(videoId)
        .collection('comments')
        .orderBy('createdAt', descending: true)
        .limit(200)
        .snapshots()
        .asyncMap((QuerySnapshot<Map<String, dynamic>> s) async {
      final Set<String> blocked = await _blockedOnce();
      return s.docs
          .map(CommentItem.fromDoc)
          .where((CommentItem c) => c.uid.isEmpty || !blocked.contains(c.uid))
          .toList();
    });
  }

  static Future<void> add(String videoId, String uid, String email, String text,
      {String name = '', String videoTitle = ''}) async {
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
    if (uid != kAdminUid) {
      unawaited(ChatService.notifyUser(kAdminUid, 'علّق على فيديو: $trimmed', 'comment'));
      unawaited(NotificationService.push(
        toUid: kAdminUid,
        type: 'comment',
        text: 'علّق على فيديو: $trimmed',
        targetType: 'video',
        targetId: videoId,
        targetTitle: videoTitle,
        fromName: name,
      ));
    }
  }

  static Future<void> delete(String videoId, String commentId) async {
    await _db.collection('videos').doc(videoId).collection('comments').doc(commentId).delete();
    try {
      await _db.collection('videos').doc(videoId).update({'commentCount': FieldValue.increment(-1)});
    } catch (_) {}
  }
}

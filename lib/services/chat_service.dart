import 'package:cloud_firestore/cloud_firestore.dart';

import '../models.dart';

class ChatService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static Stream<List<ChatMessage>> messages(String uid) {
    return _db
        .collection('chats')
        .doc(uid)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .limit(200)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> s) =>
            s.docs.map(ChatMessage.fromDoc).toList());
  }

  static Future<void> send({
    required String uid,
    required String email,
    required String text,
    bool fromAdmin = false,
  }) async {
    final chatRef = _db.collection('chats').doc(uid);
    await chatRef.collection('messages').add(<String, dynamic>{
      'text': text,
      'fromAdmin': fromAdmin,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await chatRef.set(<String, dynamic>{
      'email': email,
      'lastMessage': text,
      'updatedAt': FieldValue.serverTimestamp(),
      'lastFromAdmin': fromAdmin,
    }, SetOptions(merge: true));
  }

  static Future<void> submitPayment({
    required String uid,
    required String email,
    required Plan plan,
    required String screenshotBase64,
  }) async {
    await _db.collection('payments').add(<String, dynamic>{
      'uid': uid,
      'email': email,
      'planId': plan.id,
      'amount': plan.amount,
      'days': plan.days,
      'screenshot': screenshotBase64,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static Stream<PaymentRequest?> myLatestPayment(String uid) {
    return _db
        .collection('payments')
        .where('uid', isEqualTo: uid)
        .limit(20)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> s) {
      if (s.docs.isEmpty) return null;
      final list = s.docs.map(PaymentRequest.fromDoc).toList();
      list.sort((a, b) {
        final ad = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bd = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bd.compareTo(ad);
      });
      return list.first;
    });
  }
}

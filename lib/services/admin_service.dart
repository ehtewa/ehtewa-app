import 'package:cloud_firestore/cloud_firestore.dart';

import '../models.dart';
import 'social_service.dart';

class AdminService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static Future<void> addVideo({
    required String title,
    required String description,
    required String url,
    required String thumb,
    required int durationSec,
    required bool isFree,
    required String category,
  }) async {
    final ref = _db.collection('videos').doc();
    await ref.set(<String, dynamic>{
      'title': title,
      'description': description,
      'durationSec': durationSec,
      'isFree': isFree,
      'thumb': thumb,
      'views': 0,
      'likes': 0,
      'category': category,
      'isNew': true,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _db.collection('videoLinks').doc(ref.id).set(<String, dynamic>{'url': url});
    await _syncShareCard(ref.id,
        type: 'video',
        title: title,
        description: description,
        thumb: thumb,
        isFree: isFree);
    // الفيديو بينزل في الفيد كمنشور على طول
    await SocialService.createContentPost(
      text: title.trim(),
      type: 'video',
      thumb: thumb,
      videoId: ref.id,
      isFree: isFree,
    );
  }


  /// كارت المعاينة العام اللي صفحات الشير بتتولد منه (tool/share_pages.py).
  static Future<void> _syncShareCard(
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
        'title': title.trim(),
        'description': description.trim(),
        'thumb': thumb,
        'isFree': isFree,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  static Future<void> _dropShareCard(String id) async {
    try {
      await _db.collection('shareCards').doc(id).delete();
    } catch (_) {}
  }

  static Future<void> deleteVideo(String id) async {
    await _db.collection('videos').doc(id).delete();
    await _db.collection('videoLinks').doc(id).delete().catchError((_) {});
    await _dropShareCard(id);
  }

  static Future<void> deletePhoto(String id) async {
    await _db.collection('photos').doc(id).delete();
    await _db.collection('photoLinks').doc(id).delete().catchError((_) {});
    await _dropShareCard(id);
  }

  static Future<void> addPhoto({required String url, String title = '', required bool isFree}) async {
    final ref = _db.collection('photos').doc();
    await ref.set(<String, dynamic>{
      'title': title.trim(),
      'isFree': isFree,
      'thumb': url,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _db.collection('photoLinks').doc(ref.id).set(<String, dynamic>{'url': url});
    await _syncShareCard(ref.id, type: 'photo', title: title, thumb: url, isFree: isFree);
    await SocialService.createContentPost(
      text: title.trim(),
      type: 'photo',
      thumb: url,
      photoId: ref.id,
      isFree: isFree,
    );
  }

  static Stream<List<PaymentRequest>> payments() {
    return _db
        .collection('payments')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> s) => s.docs.map(PaymentRequest.fromDoc).toList());
  }

  static Future<void> approve(PaymentRequest p) async {
    final userRef = _db.collection('users').doc(p.uid);
    final payRef = _db.collection('payments').doc(p.id);
    await _db.runTransaction((Transaction tx) async {
      final snap = await tx.get(userRef);
      final current = (snap.data()?['subscriptionEnd'] as Timestamp?)?.toDate();
      final now = DateTime.now();
      final base = (current != null && current.isAfter(now)) ? current : now;
      final until = base.add(Duration(days: p.days));
      tx.set(
        userRef,
        <String, dynamic>{
          'subscriptionEnd': Timestamp.fromDate(until),
          'lastPlan': p.planId,
          'lastPaymentAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      tx.update(payRef, <String, dynamic>{
        'status': 'approved',
        'reviewedAt': FieldValue.serverTimestamp(),
        'grantedUntil': Timestamp.fromDate(until),
      });
    });
  }

  static Future<void> reject(String paymentId, {String reason = ''}) async {
    await _db.collection('payments').doc(paymentId).update(<String, dynamic>{
      'status': 'rejected',
      'reviewedAt': FieldValue.serverTimestamp(),
      'rejectReason': reason,
    });
  }

  static Stream<Map<String, dynamic>> config() {
    return _db
        .collection('config')
        .doc('app')
        .snapshots()
        .map((DocumentSnapshot<Map<String, dynamic>> d) => d.data() ?? <String, dynamic>{});
  }

  static Future<void> setConfig(Map<String, dynamic> values) async {
    await _db.collection('config').doc('app').set(values, SetOptions(merge: true));
  }

  static Stream<List<ChatThread>> threads() {
    return _db
        .collection('chats')
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> s) {
      final list = s.docs.map(ChatThread.fromDoc).toList();
      list.sort((a, b) {
        final ad = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bd = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bd.compareTo(ad);
      });
      return list;
    });
  }

  static Future<void> reply(String uid, String text) async {
    final chatRef = _db.collection('chats').doc(uid);
    await chatRef.collection('messages').add(<String, dynamic>{
      'text': text,
      'fromAdmin': true,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await chatRef.set(<String, dynamic>{
      'lastMessage': text,
      'updatedAt': FieldValue.serverTimestamp(),
      'lastFromAdmin': true,
    }, SetOptions(merge: true));
  }
}

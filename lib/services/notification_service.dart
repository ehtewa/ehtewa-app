import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models.dart';
import 'chat_service.dart';

/// إشعار جوه التطبيق: مين عمل إيه، وعلى أي محتوى.
class AppNotification {
  final String id;
  final String toUid;
  final String type; // signup | comment | like | subscribe
  final String fromUid;
  final String fromName;
  final String text;
  final String targetType; // video | post | photo | none
  final String targetId;
  final String targetTitle;
  final bool read;
  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    required this.toUid,
    required this.type,
    required this.fromUid,
    required this.fromName,
    required this.text,
    required this.targetType,
    required this.targetId,
    required this.targetTitle,
    required this.read,
    required this.createdAt,
  });

  factory AppNotification.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    return AppNotification(
      id: doc.id,
      toUid: (d['toUid'] ?? '') as String,
      type: (d['type'] ?? '') as String,
      fromUid: (d['fromUid'] ?? '') as String,
      fromName: (d['fromName'] ?? '').toString(),
      text: (d['text'] ?? '').toString(),
      targetType: (d['targetType'] ?? 'none') as String,
      targetId: (d['targetId'] ?? '') as String,
      targetTitle: (d['targetTitle'] ?? '').toString(),
      read: (d['read'] ?? false) as bool,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  bool get hasTarget => targetId.isNotEmpty && targetType != 'none';
}

class NotificationService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;
  static String get _uid {
    try {
      return FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

  /// بيسجّل إشعار لصاحب المحتوى. بيسكت لو صاحب المحتوى هو نفسه اللي عمل الحركة.
  static Future<void> push({
    required String toUid,
    required String type,
    required String text,
    String targetType = 'none',
    String targetId = '',
    String targetTitle = '',
    String fromName = '',
  }) async {
    final String me = _uid;
    if (me.isEmpty || toUid.isEmpty || toUid == me) return;
    try {
      final String name = fromName.trim().isNotEmpty ? fromName.trim() : await ChatService.myName();
      await _db.collection('notifications').add(<String, dynamic>{
        'toUid': toUid,
        'type': type,
        'fromUid': me,
        'fromName': name,
        'text': text,
        'targetType': targetType,
        'targetId': targetId,
        'targetTitle': targetTitle,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  /// الأدمن بيشوف كل الإشعارات، والمستخدم بيشوف اللي تخصه بس.
  /// من غير orderBy عشان مايحتاجش فهرس مركّب — الترتيب بيتم في التطبيق.
  /// بيانات معاينة للاختبارات ولقطات الشاشة.
  static bool demoMode = false;
  static List<AppNotification> demoList = const <AppNotification>[];

  static Stream<List<AppNotification>> stream({required bool isAdmin}) {
    if (demoMode) return Stream<List<AppNotification>>.value(demoList);
    final String uid = _uid;
    if (uid.isEmpty) return Stream<List<AppNotification>>.value(const <AppNotification>[]);
    final Query<Map<String, dynamic>> q = isAdmin
        ? _db.collection('notifications').limit(300)
        : _db
            .collection('notifications')
            .where('toUid', whereIn: <String>[uid, '*'])
            .limit(300);
    return q.snapshots().map((QuerySnapshot<Map<String, dynamic>> s) {
      final List<AppNotification> list =
          s.docs.map(AppNotification.fromDoc).toList();
      list.sort((AppNotification a, AppNotification b) =>
          (b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0))
              .compareTo(a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0)));
      return list;
    });
  }

  static Stream<int> unreadCount({required bool isAdmin}) {
    return stream(isAdmin: isAdmin)
        .map((List<AppNotification> l) => l.where((AppNotification n) => !n.read).length);
  }

  static Future<void> markRead(String id) async {
    try {
      await _db.collection('notifications').doc(id).update(<String, dynamic>{'read': true});
    } catch (_) {}
  }

  static Future<void> markAllRead(List<String> ids) async {
    for (final String id in ids) {
      await markRead(id);
    }
  }
}

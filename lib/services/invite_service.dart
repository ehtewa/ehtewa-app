import 'dart:async';

import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'storage_service.dart';
import '../models.dart';
import 'notification_service.dart';

class InviteCode {
  final String code;
  final int days;
  final bool used;
  final String usedBy;
  final DateTime? createdAt;

  InviteCode({
    required this.code,
    required this.days,
    required this.used,
    required this.usedBy,
    required this.createdAt,
  });

  factory InviteCode.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return InviteCode(
      code: doc.id,
      days: (d['days'] as num?)?.toInt() ?? 7,
      used: (d['used'] ?? false) as bool,
      usedBy: (d['usedBy'] ?? '') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class InviteService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static Stream<List<InviteCode>> all() {
    return _db
        .collection('invites')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((s) => s.docs.map(InviteCode.fromDoc).toList());
  }

  static String _randomCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rnd = Random.secure();
    return List.generate(6, (_) => chars[rnd.nextInt(chars.length)]).join();
  }

  static Future<String> create(int days, String adminEmail) async {
    final code = _randomCode();
    await _db.collection('invites').doc(code).set({
      'days': days,
      'used': false,
      'usedBy': '',
      'createdBy': adminEmail,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return code;
  }

  static Future<int> redeem(String code) async {
    final int days = await StorageService.redeemInvite(code.trim().toUpperCase());
    unawaited(NotificationService.push(
      toUid: kAdminUid,
      type: 'subscribe',
      text: 'اشترك أو جدّد بكود دعوة ($days يوم)',
    ));
    return days;
  }
}

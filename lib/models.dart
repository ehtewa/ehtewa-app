import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

String compactNumber(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)} مليون';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(n % 1000 == 0 ? 0 : 1)} ألف';
  return '$n';
}

String timeAgo(DateTime? d) {
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 60) return 'من ${diff.inMinutes} دقيقة';
  if (diff.inHours < 24) return 'من ${diff.inHours} ساعة';
  if (diff.inDays == 1) return 'امبارح';
  if (diff.inDays < 30) return 'من ${diff.inDays} يوم';
  if (diff.inDays < 60) return 'من شهر';
  if (diff.inDays < 365) return 'من ${(diff.inDays / 30).floor()} شهور';
  return 'من ${(diff.inDays / 365).floor()} سنة';
}

class VideoItem {
  final String id;
  final String title;
  final String description;
  final int durationSec;
  final bool isFree;
  final String thumb;
  final int views;
  final int likes;
  final String category;
  final bool isNew;
  final String storagePath;
  final String thumbPath;
  final DateTime? createdAt;

  VideoItem({
    required this.id,
    required this.title,
    required this.description,
    required this.durationSec,
    required this.isFree,
    required this.thumb,
    required this.views,
    required this.likes,
    required this.category,
    required this.isNew,
    this.storagePath = '',
    this.thumbPath = '',
    required this.createdAt,
  });

  factory VideoItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return VideoItem(
      id: doc.id,
      title: (d['title'] ?? '') as String,
      description: (d['description'] ?? '') as String,
      durationSec: (d['durationSec'] as num?)?.toInt() ?? 0,
      isFree: (d['isFree'] ?? false) as bool,
      thumb: (d['thumb'] ?? '') as String,
      views: (d['views'] as num?)?.toInt() ?? 0,
      likes: (d['likes'] as num?)?.toInt() ?? 0,
      category: (d['category'] ?? 'dance') as String,
      isNew: (d['isNew'] ?? false) as bool,
      storagePath: (d['storagePath'] ?? '') as String,
      thumbPath: (d['thumbPath'] ?? '') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  String get durationLabel {
    final m = durationSec ~/ 60;
    final s = durationSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

class PhotoItem {
  final String id;
  final String title;
  final bool isFree;
  final String thumb;
  final String storagePath;
  final String thumbPath;
  final DateTime? createdAt;

  PhotoItem({
    required this.id,
    this.title = '',
    required this.isFree,
    required this.thumb,
    this.storagePath = '',
    this.thumbPath = '',
    required this.createdAt,
  });

  factory PhotoItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return PhotoItem(
      id: doc.id,
      title: (d['title'] ?? '').toString(),
      isFree: (d['isFree'] ?? false) as bool,
      thumb: (d['thumb'] ?? '') as String,
      storagePath: (d['storagePath'] ?? '') as String,
      thumbPath: (d['thumbPath'] ?? '') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class AppUser {
  final String uid;
  final String email;
  final DateTime? subscriptionEnd;

  AppUser({required this.uid, required this.email, required this.subscriptionEnd});

  bool get isAdmin => email.toLowerCase() == kAdminEmail;
  bool get isSubscriber =>
      subscriptionEnd != null && subscriptionEnd!.isAfter(DateTime.now());
  int get daysLeft {
    if (subscriptionEnd == null) return 0;
    final d = subscriptionEnd!.difference(DateTime.now()).inHours / 24;
    return d <= 0 ? 0 : d.ceil();
  }

  factory AppUser.fromDoc(User u, DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return AppUser(
      uid: u.uid,
      email: (d['email'] as String?) ?? (u.email ?? ''),
      subscriptionEnd: (d['subscriptionEnd'] as Timestamp?)?.toDate(),
    );
  }
}

const String kAdminEmail = 'solygalal30@gmail.com';
const String kAdminUid = 'uvE8BHzuTSRL1AlycmGXbcWPkzw1';
/// الاسم اللي بيظهر بيه حساب الأدمن في الشات.
const String kAdminDisplayName = 'احتواء';

// عنوان إنستاباي بتاع أحمد (٢٢ ديسمبر ٢٠٢٦) — بيتغير من لوحة الأدمن لو حب.
const String kDefaultInstapay = 'https://ipn.eg/S/karinoo286/instapay/46uqlf';

class Plan {
  final String id;
  final String label;
  final String sub;
  final int amount;
  final int days;
  const Plan(this.id, this.label, this.sub, this.amount, this.days);
}

const List<Plan> kPlans = [
  Plan('week', 'أسبوع', 'اشتراك أسبوع، مش بيتجدد لوحده', 200, 7),
  Plan('twoweeks', 'أسبوعين', 'أوفر — ٣٥٠ بدل ٤٠٠', 350, 14),
];

class PaymentRequest {
  final String id;
  final String uid;
  final String email;
  final String planId;
  final int amount;
  final int days;
  final String screenshot;
  final String status;
  final DateTime? createdAt;

  PaymentRequest({
    required this.id,
    required this.uid,
    required this.email,
    required this.planId,
    required this.amount,
    required this.days,
    required this.screenshot,
    required this.status,
    required this.createdAt,
  });

  factory PaymentRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return PaymentRequest(
      id: doc.id,
      uid: (d['uid'] ?? '') as String,
      email: (d['email'] ?? '') as String,
      planId: (d['planId'] ?? '') as String,
      amount: (d['amount'] as num?)?.toInt() ?? 0,
      days: (d['days'] as num?)?.toInt() ?? 7,
      screenshot: (d['screenshot'] ?? '') as String,
      status: (d['status'] ?? 'pending') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class ChatMessage {
  final String id;
  final String text;
  final bool fromAdmin;
  final DateTime? createdAt;

  ChatMessage({required this.id, required this.text, required this.fromAdmin, required this.createdAt});

  factory ChatMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return ChatMessage(
      id: doc.id,
      text: (d['text'] ?? '') as String,
      fromAdmin: (d['fromAdmin'] ?? false) as bool,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class ChatThread {
  final String uid;
  final String email;
  final String lastMessage;
  final DateTime? updatedAt;

  ChatThread({required this.uid, required this.email, required this.lastMessage, required this.updatedAt});

  factory ChatThread.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return ChatThread(
      uid: doc.id,
      email: (d['email'] ?? '') as String,
      lastMessage: (d['lastMessage'] ?? '') as String,
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}

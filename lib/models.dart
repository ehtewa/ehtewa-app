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
  final int commentCount;
  final String category;
  final bool isNew;
  final String storagePath;
  final String thumbPath;
  final bool isStory;
  final String previewUrl;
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
    this.commentCount = 0,
    required this.category,
    required this.isNew,
    this.storagePath = '',
    this.thumbPath = '',
    this.isStory = false,
    this.previewUrl = '',
    required this.createdAt,
  });

  factory VideoItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return VideoItem.fromMap(doc.id, doc.data() ?? <String, dynamic>{});
  }

  /// نفس التحويل بس من خريطة عادية — عشان الاختبارات والاستخدام من غير Firestore.
  factory VideoItem.fromMap(String id, Map<String, dynamic> d) {
    return VideoItem(
      id: id,
      title: (d['title'] ?? '') as String,
      description: (d['description'] ?? '') as String,
      durationSec: (d['durationSec'] as num?)?.toInt() ?? 0,
      isFree: (d['isFree'] ?? false) as bool,
      thumb: (d['thumb'] ?? '') as String,
      views: (d['views'] as num?)?.toInt() ?? 0,
      likes: (d['likes'] as num?)?.toInt() ?? 0,
      commentCount: (d['commentCount'] as num?)?.toInt() ?? 0,
      isStory: (d['isStory'] ?? false) as bool,
      previewUrl: (d['previewUrl'] ?? '') as String,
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

  bool get isAdmin => uid == kAdminUid;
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

const String kAdminUid = 'uvE8BHzuTSRL1AlycmGXbcWPkzw1';
/// الاسم اللي بيظهر بيه حساب الأدمن في الشات.
const String kAdminDisplayName = 'احتواء';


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

/// اسم بديل لطيف لأي مستخدم مالوش اسم محفوظ.
String fallbackUserName(String uid) {
  if (uid.isEmpty) return 'مستخدم';
  if (uid == kAdminUid) return kAdminDisplayName;
  int h = 0;
  for (final int c in uid.codeUnits) {
    h = (h * 31 + c) % 9000;
  }
  return 'مستخدم ${h + 1000}';
}

/// الصفحة الشخصية لأي مشترك: صورة، غلاف، بايو، واسم.
class UserProfile {
  final String uid;
  final String name;
  final String bio;
  final String avatarPath;
  final String coverPath;
  final DateTime? createdAt;

  const UserProfile({
    required this.uid,
    this.name = '',
    this.bio = '',
    this.avatarPath = '',
    this.coverPath = '',
    this.createdAt,
  });

  String get displayName => name.trim().isNotEmpty ? name.trim() : fallbackUserName(uid);

  factory UserProfile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    return UserProfile(
      uid: doc.id,
      name: (d['name'] ?? '').toString(),
      bio: (d['bio'] ?? '').toString(),
      avatarPath: (d['avatarPath'] ?? '').toString(),
      coverPath: (d['coverPath'] ?? '').toString(),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// منشور في الفيد: نص، صورة، أو فيديو.
class PostItem {
  final String id;
  final String uid;
  final String name;
  final String avatarPath;
  final String text;
  final String type; // text | image | video
  final String mediaPath; // ملف مرفوع في باكِت الشات (لينك موقّع)
  final String thumb; // لينك عام جاهز
  final String videoId;
  final String photoId;
  final int likeCount;
  final int commentCount;
  final bool hidden;
  final bool isFree;
  final DateTime? createdAt;

  const PostItem({
    required this.id,
    required this.uid,
    this.name = '',
    this.avatarPath = '',
    this.text = '',
    this.type = 'text',
    this.mediaPath = '',
    this.thumb = '',
    this.videoId = '',
    this.photoId = '',
    this.likeCount = 0,
    this.commentCount = 0,
    this.hidden = false,
    this.isFree = false,
    this.createdAt,
  });

  String get displayName => name.trim().isNotEmpty ? name.trim() : fallbackUserName(uid);
  bool get hasMedia => mediaPath.isNotEmpty || thumb.isNotEmpty || videoId.isNotEmpty || photoId.isNotEmpty;

  factory PostItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    return PostItem(
      id: doc.id,
      uid: (d['uid'] ?? '').toString(),
      name: (d['name'] ?? '').toString(),
      avatarPath: (d['avatarPath'] ?? '').toString(),
      text: (d['text'] ?? '').toString(),
      type: (d['type'] ?? 'text').toString(),
      mediaPath: (d['mediaPath'] ?? '').toString(),
      thumb: (d['thumb'] ?? '').toString(),
      videoId: (d['videoId'] ?? '').toString(),
      photoId: (d['photoId'] ?? '').toString(),
      likeCount: (d['likeCount'] as num?)?.toInt() ?? 0,
      commentCount: (d['commentCount'] as num?)?.toInt() ?? 0,
      hidden: (d['hidden'] ?? false) as bool,
      isFree: (d['isFree'] ?? false) as bool,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// تعليق على منشور.
class PostComment {
  final String id;
  final String uid;
  final String name;
  final String text;
  final DateTime? createdAt;

  const PostComment({
    required this.id,
    required this.uid,
    this.name = '',
    required this.text,
    this.createdAt,
  });

  String get displayName => name.trim().isNotEmpty ? name.trim() : fallbackUserName(uid);

  factory PostComment.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    return PostComment(
      id: doc.id,
      uid: (d['uid'] ?? '').toString(),
      name: (d['name'] ?? '').toString(),
      text: (d['text'] ?? '').toString(),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// قصة تاريخية — لينك يوتيوب بيتشغّل ببلاير يوتيوب الرسمي.
class StoryItem {
  final String id;
  final String url;
  final String videoId;
  final String title;
  final String thumb;
  final String channel;
  final DateTime? createdAt;

  const StoryItem({
    required this.id,
    required this.url,
    required this.videoId,
    this.title = '',
    this.thumb = '',
    this.channel = '',
    this.createdAt,
  });

  factory StoryItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    return StoryItem(
      id: doc.id,
      url: (d['url'] ?? '').toString(),
      videoId: (d['videoId'] ?? '').toString(),
      title: (d['title'] ?? '').toString(),
      thumb: (d['thumb'] ?? '').toString(),
      channel: (d['channel'] ?? '').toString(),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

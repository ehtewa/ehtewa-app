import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

/// التخزين على Supabase: الفيديوهات في باكِت خاص، والصور المصغرة في باكِت عام.
/// القراءة بتتم بلينك موقّع من Edge Function بيتأكد إن المستخدم مشترك.
class StorageService {
  static const String supabaseUrl = 'https://cilnxrycztmjzqypynmu.supabase.co';
  static const String anonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNpbG54cnljenRtanpxeXB5bm11Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTc5NTUzMzAsImV4cCI6MjExMzUzMTMzMH0.6RFO8Li51qA7nPcnNUyh94r__5JC-jUWtqLo2g_WCoE';
  static const String signedUrlFunction = '$supabaseUrl/functions/v1/signed-url';
  static const String redeemFunction = '$supabaseUrl/functions/v1/redeem-invite';

  static Future<void> uploadFile({
    required File file,
    required String path,
    required String bucket,
    required String contentType,
  }) async {
    final bytes = await file.readAsBytes();
    final res = await http
        .post(
          Uri.parse('$supabaseUrl/storage/v1/object/$bucket/$path'),
          headers: {
            'Authorization': 'Bearer $anonKey',
            'apikey': anonKey,
            'Content-Type': contentType,
          },
          body: bytes,
        )
        .timeout(const Duration(minutes: 10));
    if (res.statusCode >= 300) {
      throw Exception('upload ${res.statusCode}: ${res.body}');
    }
  }

  static Future<String> uploadThumb(File file, String path) async {
    await uploadFile(file: file, path: path, bucket: 'thumbs', contentType: 'image/jpeg');
    return '$supabaseUrl/storage/v1/object/public/thumbs/$path';
  }

  /// بيرجع لينك موقّع صالح ساعة، أو بيرمي exception لو المستخدم مش مشترك.
  static Future<String> signedVideoUrl(String path) => _signed(path, 'videos');

  static Future<String> _signed(String path, String bucket) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('not_signed_in');
    final idToken = await user.getIdToken(true);
    final res = await http
        .post(
          Uri.parse(signedUrlFunction),
          headers: {'Content-Type': 'application/json'},
          // لينك قصير الصلاحية (١٥ دقيقة) — من غير أي تعديل على دالة signed-url.
          body: jsonEncode({'path': path, 'idToken': idToken, 'bucket': bucket, 'expiresIn': 900}),
        )
        .timeout(const Duration(seconds: 30));
    if (res.statusCode == 403) throw Exception('subscription_required');
    if (res.statusCode >= 300) throw Exception('sign ${res.statusCode}: ${res.body}');
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final url = data['url'] as String?;
    if (url == null) throw Exception('no_url');
    return url;
  }

  static String publicUrl(String bucket, String path) =>
      '$supabaseUrl/storage/v1/object/public/$bucket/$path';

  /// لينك موقّع لأي ملف في باكِت خاص (بيتحقق من الاشتراك على السيرفر).
  static Future<String> signedObjectUrl(String path, String bucket) => _signed(path, bucket);

  /// لينك موقّع لصورة من باكِت الصور الخاص.
  static Future<String> signedPhotoUrl(String path) => _signed(path, 'photos');

  static const String notifyFunction = '$supabaseUrl/functions/v1/notify';

  /// إشعار كل المستخدمين بفيديو جديد (بيتبعت من السيرفر بـFCM).
  static Future<void> notifyNewVideo({required String title, required String videoId}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final idToken = await user.getIdToken(true);
    final res = await http
        .post(
          Uri.parse(notifyFunction),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'title': title, 'videoId': videoId, 'idToken': idToken}),
        )
        .timeout(const Duration(seconds: 30));
    if (res.statusCode >= 300) throw Exception('notify ${res.statusCode}: ${res.body}');
    // نسجّل الإشعار جوه التطبيق كمان (لكل المستخدمين) عشان يلاقوه لما يفتحوا.
    try {
      final fs = FirebaseFirestore.instance;
      await fs.collection('notifications').add(<String, dynamic>{
        'toUid': '*',
        'type': 'video',
        'fromUid': user.uid,
        'fromName': 'احتواء',
        'text': 'فيديو جديد: $title',
        'targetType': 'video',
        'targetId': videoId,
        'targetTitle': title,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  static const String photoPageFunction = '$supabaseUrl/functions/v1/photo-page';

  /// تنبيه السيرفر إن صفحة مشاركة الصورة محتاجة تتولد فورًا (بدون إشعار).
  static Future<void> refreshPhotoPage(String photoId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final idToken = await user.getIdToken(true);
    final res = await http
        .post(
          Uri.parse(photoPageFunction),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'id': photoId, 'idToken': idToken}),
        )
        .timeout(const Duration(seconds: 30));
    if (res.statusCode >= 300) throw Exception('photo-page ${res.statusCode}: ${res.body}');
  }

  static const String adminStorageFunction = '$supabaseUrl/functions/v1/admin-storage';

  /// حذف ملف من التخزين (أدمن بس).
  static Future<void> deleteObject({required String bucket, required String path}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final idToken = await user.getIdToken(true);
    try {
      await http
          .post(
            Uri.parse(adminStorageFunction),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'idToken': idToken, 'bucket': bucket, 'path': path}),
          )
          .timeout(const Duration(seconds: 30));
    } catch (_) {}
  }

  /// تفعيل كود دعوة — بيتنفّذ على السيرفر عشان محدش يقدر يزوّد اشتراكه بنفسه.
  static Future<int> redeemInvite(String code) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('not_signed_in');
    final idToken = await user.getIdToken(true);
    final res = await http
        .post(
          Uri.parse(redeemFunction),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'code': code, 'idToken': idToken}),
        )
        .timeout(const Duration(seconds: 30));
    final data = jsonDecode(res.body.isEmpty ? '{}' : res.body) as Map<String, dynamic>;
    if (res.statusCode >= 300) throw Exception(data['error'] ?? 'redeem_failed');
    return (data['days'] as num?)?.toInt() ?? 0;
  }
}

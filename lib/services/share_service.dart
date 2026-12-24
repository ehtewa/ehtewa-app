import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';

/// مشاركة التطبيق: لينك التحميل + رسالة يعدّلها الأدمن + كود دعوة شخصي لكل مستخدم.
class ShareService {
  static const String defaultApkUrl =
      'https://github.com/solygalal30-pixel/ehtewa-app/releases/download/apk-latest/app-release.apk';

  static const String defaultMessage =
      'جرّب تطبيق احتواء — فيديوهات رقص وجيم وصور. حمّل التطبيق من اللينك ده:';

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static Stream<Map<String, dynamic>> config() {
    return _db.collection('config').doc('app').snapshots().map(
          (DocumentSnapshot<Map<String, dynamic>> d) => d.data() ?? <String, dynamic>{},
        );
  }

  static Future<Map<String, dynamic>> configOnce() async {
    try {
      final d = await _db.collection('config').doc('app').get();
      return d.data() ?? <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static String apkUrl(Map<String, dynamic> cfg) {
    final v = (cfg['apkUrl'] ?? '') as String;
    return v.trim().isEmpty ? defaultApkUrl : v.trim();
  }

  static String message(Map<String, dynamic> cfg) {
    final v = (cfg['shareMessage'] ?? '') as String;
    return v.trim().isEmpty ? defaultMessage : v.trim();
  }

  /// مشاركة على واتساب مباشرة.
  static Future<void> toWhatsApp(String text) async {
    try {
      await launchUrl(
        Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
  }

  /// مشاركة على فيسبوك مباشرة.
  static Future<void> toFacebook(String link) async {
    try {
      await launchUrl(
        Uri.parse('https://www.facebook.com/sharer/sharer.php?u=${Uri.encodeComponent(link)}'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {}
  }

  /// كود الدعوة الشخصي: مشتق من الـuid، ومسجّل في referrals عشان السيرفر يعرف صاحبه.
  static String codeFor(String uid) {
    final clean = uid.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    return clean.length >= 6 ? clean.substring(0, 6) : clean.padRight(6, 'X');
  }

  static Future<String> ensureReferral(String uid) async {
    final code = codeFor(uid);
    try {
      final ref = _db.collection('referrals').doc(code);
      final doc = await ref.get();
      if (!doc.exists) {
        await ref.set(<String, dynamic>{
          'ownerUid': uid,
          'days': 3,
          'uses': 0,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      return code;
    } catch (_) {
      return code;
    }
  }

  static Future<String> shareText(String uid) async {
    final cfg = await configOnce();
    final code = await ensureReferral(uid);
    final buffer = StringBuffer()
      ..writeln(message(cfg))
      ..writeln(apkUrl(cfg))
      ..writeln('كود الدعوة بتاعي: $code');
    return buffer.toString().trim();
  }
}

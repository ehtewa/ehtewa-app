import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'image_tools.dart';
import 'media_service.dart';
import 'storage_service.dart';
import 'tus_uploader.dart';

/// رفع صور وفيديوهات الشات: ضغط معقول وبعدها رفع على باكِت الشات.
class ChatMediaService {
  static const String bucket = 'chat_media';

  static String _id() {
    final String uid = FirebaseAuth.instance.currentUser?.uid ?? 'u';
    return '${DateTime.now().millisecondsSinceEpoch}_${uid.hashCode.abs()}';
  }

  static final Map<String, _Cached> _cache = <String, _Cached>{};

  /// لينك موقّع للملف — بيتأكد على السيرفر إن المستخدم مشارك في المحادثة.
  static Future<String?> signedUrl(String path, {String dmId = ''}) async {
    if (path.isEmpty) return null;
    final _Cached? hit = _cache[path];
    if (hit != null && hit.expires.isAfter(DateTime.now())) return hit.url;
    try {
      final User? u = FirebaseAuth.instance.currentUser;
      if (u == null) return null;
      final String? idToken = await u.getIdToken();
      if (idToken == null) return null;
      final http.Response res = await http
          .post(
            Uri.parse('https://cilnxrycztmjzqypynmu.supabase.co/functions/v1/chat-media-sign'),
            headers: <String, String>{'Content-Type': 'application/json'},
            body: jsonEncode(<String, String>{'idToken': idToken, 'path': path, 'dmId': dmId}),
          )
          .timeout(const Duration(seconds: 20));
      if (res.statusCode >= 300) return null;
      final String? url = (jsonDecode(res.body) as Map<String, dynamic>)['url'] as String?;
      if (url == null) return null;
      _cache[path] = _Cached(url, DateTime.now().add(const Duration(minutes: 45)));
      return url;
    } catch (_) {
      return null;
    }
  }

  static Future<String> uploadImage(File file) async {
    final File small = await ImageTools.resized(file, maxWidth: 1080, quality: 82) ?? file;
    final String name = '${_id()}.jpg';
    await StorageService.uploadFile(
      file: small,
      path: name,
      bucket: bucket,
      contentType: 'image/jpeg',
    );
    return name;
  }

  static Future<String> uploadVideo(
    File file, {
    void Function(int sent, int total, double speed, int attempt)? onProgress,
  }) async {
    final String compressedPath = await MediaService.compress720(file.path);
    final String name = '${_id()}.mp4';
    final TusUploader uploader = TusUploader(
      file: File(compressedPath),
      bucket: bucket,
      objectPath: name,
      onProgress: onProgress,
    );
    await uploader.upload();
    return name;
  }
}

class _Cached {
  final String url;
  final DateTime expires;
  _Cached(this.url, this.expires);
}

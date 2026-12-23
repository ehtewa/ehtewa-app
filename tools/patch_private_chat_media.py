import os
os.chdir('/workspace/ehtewa')

# ---------- ChatMsg: mediaPath ----------
p = 'lib/services/chat_service.dart'
s = open(p).read()
if 'mediaPath' not in s:
    s = s.replace("""  final String mediaUrl;
  final DateTime? createdAt;""","""  final String mediaUrl;
  final String mediaPath;
  final DateTime? createdAt;""")
    s = s.replace("""    required this.mediaUrl,
    required this.createdAt,
  });""","""    required this.mediaUrl,
    this.mediaPath = '',
    required this.createdAt,
  });""")
    s = s.replace("""      mediaUrl: (d['mediaUrl'] ?? '') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),""","""      mediaUrl: (d['mediaUrl'] ?? '') as String,
      mediaPath: (d['mediaPath'] ?? '') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),""")

    # sendPublic with mediaPath
    s = s.replace("""  static Future<void> sendPublic({
    String text = '',
    String type = 'text',
    String mediaUrl = '',
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty && mediaUrl.isEmpty) return;""","""  static Future<void> sendPublic({
    String text = '',
    String type = 'text',
    String mediaPath = '',
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty && mediaPath.isEmpty) return;""")
    s = s.replace("""      'type': type,
      'mediaUrl': mediaUrl,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await markPublicRead();""","""      'type': type,
      'mediaUrl': '',
      'mediaPath': mediaPath,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await markPublicRead();""")

    # sendDm with mediaPath
    s = s.replace("""    String text = '',
    String type = 'text',
    String mediaUrl = '',
    String toUid = '',
    String toEmail = '',
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty && mediaUrl.isEmpty) return;""","""    String text = '',
    String type = 'text',
    String mediaPath = '',
    String toUid = '',
    String toEmail = '',
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty && mediaPath.isEmpty) return;""")
    s = s.replace("""      'type': type,
      'mediaUrl': mediaUrl,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await ref.set(<String, dynamic>{""","""      'type': type,
      'mediaUrl': '',
      'mediaPath': mediaPath,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await ref.set(<String, dynamic>{""")
    open(p, 'w').write(s)
    print('chat_service ok')

# ---------- ChatMediaService: return paths + signed urls ----------
p = 'lib/services/chat_media_service.dart'
s = open(p).read()
if 'signedUrl' not in s:
    s = s.replace("""  static Future<String> uploadImage(File file) async {""",
"""  static final Map<String, _Cached> _cache = <String, _Cached>{};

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

  static Future<String> uploadImage(File file) async {""")
    s = s.replace("""    return StorageService.publicUrl(bucket, name);""",
                  """    return name;""")
    s = s.replace("import 'dart:io';", "import 'dart:convert';\nimport 'dart:io';")
    s = s.replace("import 'package:firebase_auth/firebase_auth.dart';",
                  "import 'package:firebase_auth/firebase_auth.dart';\nimport 'package:http/http.dart' as http;")
    s = s.rstrip() + """

class _Cached {
  final String url;
  final DateTime expires;
  _Cached(this.url, this.expires);
}
"""
    open(p, 'w').write(s)
    print('chat_media_service ok')

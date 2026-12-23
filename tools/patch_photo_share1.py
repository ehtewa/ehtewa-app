import os
os.chdir('/workspace/ehtewa')

# ---------- 1) deep link service: photos ----------
p = 'lib/services/deep_link_service.dart'
s = open(p).read()
if 'photoLinkFor' not in s:
    s = s.replace("""  static final StreamController<String> _ids = StreamController<String>.broadcast();
  static Stream<String> get ids => _ids.stream;

  static String? pending;""",
"""  static final StreamController<String> _ids = StreamController<String>.broadcast();
  static Stream<String> get ids => _ids.stream;

  static final StreamController<String> _photoIds = StreamController<String>.broadcast();
  static Stream<String> get photoIds => _photoIds.stream;

  static String? pending;
  static String? pendingPhoto;""")
    s = s.replace("""  static String linkFor(String videoId) => '$pageBase$videoId.html';""",
"""  static String linkFor(String videoId) => '$pageBase$videoId.html';

  /// صفحة مشاركة الصورة.
  static String photoLinkFor(String photoId) =>
      'https://solygalal30-pixel.github.io/p/$photoId.html';""")
    s = s.replace("""  static void _handle(Uri uri) {
    String? id;
    if (uri.scheme == 'ehtewa' && uri.host == 'video') {
      if (uri.pathSegments.isNotEmpty) id = uri.pathSegments.first;
    } else if (uri.host.endsWith('github.io')) {
      id = uri.queryParameters['id'];
      if ((id == null || id.isEmpty) && uri.pathSegments.length >= 2 && uri.pathSegments.first == 'v') {
        id = uri.pathSegments[1].replaceAll('.html', '');
      }
    }
    if (id == null || id.trim().isEmpty) return;
    pending = id.trim();
    _ids.add(pending!);
  }""",
"""  static void _handle(Uri uri) {
    String? id;
    bool isPhoto = false;

    if (uri.scheme == 'ehtewa' && (uri.host == 'video' || uri.host == 'photo')) {
      isPhoto = uri.host == 'photo';
      if (uri.pathSegments.isNotEmpty) id = uri.pathSegments.first;
    } else if (uri.host.endsWith('github.io')) {
      id = uri.queryParameters['id'];
      if (uri.pathSegments.length >= 2 && (uri.pathSegments.first == 'v' || uri.pathSegments.first == 'p')) {
        isPhoto = uri.pathSegments.first == 'p';
        final String candidate = uri.pathSegments[1].replaceAll('.html', '');
        if (candidate.isNotEmpty && candidate != 'index') id = candidate;
      }
    }

    if (id == null || id.trim().isEmpty) return;
    if (isPhoto) {
      pendingPhoto = id.trim();
      _photoIds.add(pendingPhoto!);
    } else {
      pending = id.trim();
      _ids.add(pending!);
    }
  }""")
    s = s.replace("""  static String? takePending() {
    final String? id = pending;
    pending = null;
    return id;
  }""",
"""  static String? takePending() {
    final String? id = pending;
    pending = null;
    return id;
  }

  static String? takePendingPhoto() {
    final String? id = pendingPhoto;
    pendingPhoto = null;
    return id;
  }""")
    open(p, 'w').write(s)
    print('deeplink ok')

# ---------- 2) content service: photo by id ----------
p = 'lib/services/content_service.dart'
s = open(p).read()
if 'photoById' not in s:
    s = s.replace("  static Future<String?> videoUrl(String id) async {",
"""  static Future<PhotoItem?> photoById(String id) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> d =
          await _db.collection('photos').doc(id).get();
      if (!d.exists) return null;
      return PhotoItem.fromDoc(d);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> videoUrl(String id) async {""")
    open(p, 'w').write(s)
    print('content ok')

import 'dart:async';

import 'package:app_links/app_links.dart';

/// استقبال لينكات المشاركة: ehtewa://video/<id> أو https://solygalal30-pixel.github.io/v/?id=<id>
class DeepLinkService {
  static const String webBase = 'https://solygalal30-pixel.github.io/v/';
  static const String apkUrl =
      'https://github.com/solygalal30-pixel/ehtewa-app/releases/download/apk-latest/app-release.apk';

  static final StreamController<String> _ids = StreamController<String>.broadcast();
  static Stream<String> get ids => _ids.stream;

  static String? pending;

  static String linkFor(String videoId) => '$webBase?id=$videoId';

  static Future<void> init() async {
    try {
      final AppLinks links = AppLinks();
      final Uri? initial = await links.getInitialLink();
      if (initial != null) _handle(initial);
      links.uriLinkStream.listen(_handle, onError: (Object _) {});
    } catch (_) {
      // لو الإضافة مش متاحة على النسخة دي، بنكمل عادي
    }
  }

  static void _handle(Uri uri) {
    String? id;
    if (uri.scheme == 'ehtewa' && uri.host == 'video') {
      if (uri.pathSegments.isNotEmpty) id = uri.pathSegments.first;
    } else if (uri.host.endsWith('github.io')) {
      id = uri.queryParameters['id'];
    }
    if (id == null || id.trim().isEmpty) return;
    pending = id.trim();
    _ids.add(pending!);
  }

  static String? takePending() {
    final String? id = pending;
    pending = null;
    return id;
  }
}

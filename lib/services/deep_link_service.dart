import 'dart:math';
import 'dart:async';

import 'package:app_links/app_links.dart';

/// استقبال لينكات المشاركة: ehtewa://video/<id> أو https://ehtewa.github.io/v/?id=<id>
class DeepLinkService {
  // صفحات المعاينة بتتولد لحظة الرفع على موقع الحساب (ehtewa.github.io) عن طريق
  // GitHub Actions + repository_dispatch من دالة photo-page/notify — مش بجدول.
  // صفحات الدومين /ehtewa-app/ فضلت شغالة كاحتياطي للينكات القديمة.
  static const String webBase = 'https://ehtewa.github.io/v/';
  static const String pageBase = 'https://ehtewa.github.io/v/';
  /// صفحة المعاينة الديناميكية على Supabase: بترجّع HTML فيه og:title
  /// وog:image بتاع الفيديو نفسه، وبتتولد وقت الطلب — يعني مفيش انتظار
  /// ولا صفحة ناقصة زي /v/<id>.html اللي كانت بترجع 404.
  static const String fnBase =
      'https://cilnxrycztmjzqypynmu.supabase.co/functions/v1/share-page';

  static const String apkUrl =
      'https://github.com/ehtewa/ehtewa-app/releases/download/apk-latest/app-release.apk';

  static final StreamController<String> _ids = StreamController<String>.broadcast();
  static Stream<String> get ids => _ids.stream;

  static final StreamController<String> _photoIds = StreamController<String>.broadcast();
  static Stream<String> get photoIds => _photoIds.stream;

  static String? pending;
  static String? pendingPhoto;

  /// صفحة ثابتة لكل فيديو فيها كارت معاينة (صورة وعنوان الفيديو).
  /// العنوان بصيغة /v/<id>.html عشان واتساب/فيسبوك يقرأوا og:title وog:image
  /// بتاع الفيديو نفسه (صفحة ?id= واحدة لكل اللينكات فمعاينتها عامة).
  /// باراميتر عشوائي في آخر اللينك: واتساب/فيسبوك بيكاشوا المعاينة على نفس
  /// اللينك، فكل شير بيطلع بلينك مختلف عشان يتقرا من الأول.
  static final Random _rnd = Random();
  static String get _bust =>
      DateTime.now().millisecondsSinceEpoch.toRadixString(36) +
      _rnd.nextInt(1 << 20).toRadixString(36);

  static String linkFor(String videoId) => '$pageBase$videoId.html?s=$_bust';

  /// صفحة مشاركة الصورة.
  static String photoLinkFor(String photoId) =>
      'https://ehtewa.github.io/p/$photoId.html?s=$_bust';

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
    bool isPhoto = false;

    if (uri.scheme == 'ehtewa' && (uri.host == 'video' || uri.host == 'photo')) {
      isPhoto = uri.host == 'photo';
      if (uri.pathSegments.isNotEmpty) id = uri.pathSegments.first;
    } else if (uri.host.endsWith('supabase.co')) {
      id = uri.queryParameters['id'];
      isPhoto = uri.queryParameters['t'] == 'photo';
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
  }

  static String? takePending() {
    final String? id = pending;
    pending = null;
    return id;
  }

  static String? takePendingPhoto() {
    final String? id = pendingPhoto;
    pendingPhoto = null;
    return id;
  }
}

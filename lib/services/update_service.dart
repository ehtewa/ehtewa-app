import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../version.dart';

class UpdateInfo {
  final int build;
  final String version;
  final String url;
  final int size;
  final String sha256;
  /// ملاحظات النسخة الجديدة — بتيجي من version.json (المولّدة مع البناء).
  final List<String> notes;
  const UpdateInfo({
    required this.build,
    required this.version,
    required this.url,
    this.size = 0,
    this.sha256 = '',
    this.notes = const <String>[],
  });
}

/// تحديث التطبيق من جوه نفسه: يقرا latest.json ويحمّل الـAPK ويثبّته.
class UpdateService {
  static const MethodChannel _ch = MethodChannel('ehtewa/installer');

  static UpdateInfo? latest;
  static final StreamController<UpdateInfo?> _info = StreamController<UpdateInfo?>.broadcast();
  static final StreamController<double> _progress = StreamController<double>.broadcast();

  static Stream<UpdateInfo?> get stream => _info.stream;
  static Stream<double> get progress => _progress.stream;

  static Future<UpdateInfo?> check() async {
    // مانيفست النسخة (version.json) هو المصدر الأول، وlatest.json احتياطي
    // لو المانيفست مش موجود أو مش قاري، عشان محدش يعلق على نسخة قديمة.
    Map<String, dynamic>? d = await _readJson(kVersionJsonUrl);
    if (d != null) {
      final String v = (d['versionName'] ?? d['version'] ?? '').toString();
      final int b = ((d['versionCode'] ?? d['build']) as num?)?.toInt() ?? 0;
      if (v.isEmpty || b <= 0) d = null;
    }
    d ??= await _readJson(kLatestJsonUrl);
    if (d == null) return null;
    try {
      final String vName = (d['versionName'] ?? d['version'] ?? '').toString();
      final int build = ((d['versionCode'] ?? d['build']) as num?)?.toInt() ?? 0;
      if (build <= kAppBuild) {
        latest = null;
        _info.add(null);
        return null;
      }
      final String url = (d['url'] ?? d['download'] ?? kApkUrl).toString();
      final UpdateInfo info = UpdateInfo(
        build: build,
        version: vName,
        url: url.isNotEmpty ? url : kApkUrl,
        size: (d['size'] as num?)?.toInt() ?? 0,
        sha256: (d['sha256'] ?? '').toString().toLowerCase(),
        notes: (d['notes'] is List)
            ? (d['notes'] as List<dynamic>).map((dynamic e) => e.toString().trim()).where((String e) => e.isNotEmpty).toList()
            : const <String>[],
      );
      latest = info;
      _info.add(info);
      return info;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> _readJson(String url) async {
    try {
      final http.Response res = await http
          .get(Uri.parse('$url?t=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) return null;
      final Object? o = jsonDecode(res.body);
      return o is Map<String, dynamic> ? o : null;
    } catch (_) {
      return null;
    }
  }

  /// كل يوم: فحص أول ما التطبيق يفتح، وبعدها كل ٢٤ ساعة.
  static void startDailyCheck() {
    check();
    Timer.periodic(const Duration(hours: 24), (_) => check());
  }

  static Future<bool> canInstall() async {
    try {
      return (await _ch.invokeMethod<bool>('canInstall')) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> openInstallSettings() async {
    try {
      await _ch.invokeMethod('openInstallSettings');
    } catch (_) {}
  }

  /// بينزّل الملف ويتأكد من بصمة sha256 قبل ما يرجّعه.
  /// لو التحميل ناقص أو مختلف، بيمسح الملف ويعيد المحاولة مرة واحدة.
  static Future<String?> downloadApk() async {
    for (int attempt = 0; attempt < 2; attempt++) {
      final String? path = await _downloadOnce();
      if (path == null) return null;
      final String want = (latest?.sha256 ?? '').toLowerCase();
      if (want.isEmpty) return path;
      final String got = await _sha256Of(path);
      if (got == want) return path;
      try {
        await File(path).delete();
      } catch (_) {}
      _progress.add(0);
    }
    return null;
  }

  static Future<String> _sha256Of(String path) async {
    try {
      final Digest d = await sha256.bind(File(path).openRead()).first;
      return d.toString().toLowerCase();
    } catch (_) {
      return '';
    }
  }

  static Future<String?> _downloadOnce() async {
    final UpdateInfo? info = latest;
    if (info == null) return null;
    try {
      final Directory dir = await getTemporaryDirectory();
      final File file = File('${dir.path}/ehtewa-update.apk');
      if (await file.exists()) await file.delete();
      final http.Client client = http.Client();
      final http.StreamedResponse res = await client.send(http.Request('GET', Uri.parse(info.url)));
      if (res.statusCode >= 300) return null;
      final int total = res.contentLength ?? info.size;
      final IOSink sink = file.openWrite();
      int received = 0;
      await for (final List<int> chunk in res.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) _progress.add(received / total);
      }
      await sink.flush();
      await sink.close();
      return file.path;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> install(String path) async {
    try {
      return (await _ch.invokeMethod<bool>('installApk', <String, dynamic>{'path': path})) ?? false;
    } catch (_) {
      return false;
    }
  }
}

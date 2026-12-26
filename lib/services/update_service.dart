import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../version.dart';

class UpdateInfo {
  final int build;
  final String version;
  final String url;
  final int size;
  const UpdateInfo({required this.build, required this.version, required this.url, this.size = 0});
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
    try {
      final http.Response res = await http
          .get(Uri.parse('$kLatestJsonUrl?t=${DateTime.now().millisecondsSinceEpoch}'))
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) return null;
      final Map<String, dynamic> d = jsonDecode(res.body) as Map<String, dynamic>;
      final int build = (d['build'] as num?)?.toInt() ?? 0;
      if (build <= kAppBuild) {
        latest = null;
        _info.add(null);
        return null;
      }
      final UpdateInfo info = UpdateInfo(
        build: build,
        version: (d['version'] ?? '').toString(),
        url: (d['download'] ?? kApkUrl).toString(),
        size: (d['size'] as num?)?.toInt() ?? 0,
      );
      latest = info;
      _info.add(info);
      return info;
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

  static Future<String?> downloadApk() async {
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

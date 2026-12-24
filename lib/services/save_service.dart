import 'dart:io';

import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// حفظ الصور والفيديوهات على جهاز المستخدم.
class SaveService {
  static Future<bool> saveImageUrl(String url) async {
    try {
      final http.Response res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 45));
      if (res.statusCode >= 300 || res.bodyBytes.isEmpty) return false;
      await Gal.putImageBytes(
        res.bodyBytes,
        name: 'ehtewa_${DateTime.now().millisecondsSinceEpoch}',
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// الفيديو اللي اتحمّل في التطبيق → معرض الموبايل.
  static Future<bool> saveVideoFile(File file) async {
    try {
      if (!await file.exists()) return false;
      await Gal.putVideo(file.path, album: 'احتواء');
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<File> videoFileFor(String videoId) async {
    final Directory base = await getApplicationDocumentsDirectory();
    return File('${base.path}/downloads/$videoId.mp4');
  }
}

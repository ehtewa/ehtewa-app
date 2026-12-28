import 'package:flutter/services.dart';

/// ضغط الفيديو واستخراج الصورة المصغرة — الشغل كله على الموبايل (MediaCodec).
class MediaService {
  static const MethodChannel _ch = MethodChannel('ehtewa/media');

  /// بيرجع مسار الملف بعد الضغط على 720، ولو الضغط فشل بيرجع الأصل.
  static Future<String> compress720(String path) async {
    try {
      final out = await _ch.invokeMethod<String>('compress720', {'path': path});
      return (out == null || out.isEmpty) ? path : out;
    } catch (_) {
      return path;
    }
  }

  static Future<int> durationMs(String path) async {
    try {
      final ms = await _ch.invokeMethod<int>('duration', {'path': path});
      return ms ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// مقطع ٥ ثواني من غير صوت — معاينة لغير المشتركين. null لو مش متاح.
  static Future<String?> clip5s(String path) async {
    try {
      return await _ch.invokeMethod<String>('clip5s', {'path': path});
    } catch (_) {
      return null;
    }
  }

  static Future<String?> thumbnail(String path, {int atMs = 0}) async {
    try {
      return await _ch.invokeMethod<String>('thumbnail', {'path': path, 'atMs': atMs});
    } catch (_) {
      return null;
    }
  }
}

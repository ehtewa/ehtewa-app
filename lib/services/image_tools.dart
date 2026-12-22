import 'dart:io';

import 'package:image/image.dart' as img;

/// معالجة الصور على الموبايل: نسخة واضحة مصغّرة، ونسخة مغبشة بجد (مش بلور في الواجهة).
class ImageTools {
  static Future<File?> _decode(File src) async {
    try {
      final bytes = await src.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return null;
      return File('${src.path}.work')
        ..writeAsBytesSync(img.encodeJpg(decoded, quality: 92));
    } catch (_) {
      return null;
    }
  }

  /// نسخة واضحة بعرض محدود (للثمبنيل الحقيقي).
  static Future<File?> clearThumb(File src, {int width = 540, int quality = 82}) async {
    try {
      final bytes = await src.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return null;
      final resized = img.copyResize(decoded, width: width, interpolation: img.Interpolation.average);
      final out = File('${src.path}.clear.jpg');
      await out.writeAsBytes(img.encodeJpg(resized, quality: quality));
      return out;
    } catch (_) {
      return null;
    }
  }

  /// نسخة مغبشة فعليًا: تصغير شديد ثم تكبير مع بلور — التفاصيل مش قابلة للاسترجاع.
  static Future<File?> blurredThumb(File src, {int width = 540}) async {
    try {
      final bytes = await src.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return null;
      final tiny = img.copyResize(decoded, width: 44, interpolation: img.Interpolation.average);
      final blurred = img.gaussianBlur(tiny, radius: 2);
      final big = img.copyResize(blurred, width: width, interpolation: img.Interpolation.linear);
      final out = File('${src.path}.blur.jpg');
      await out.writeAsBytes(img.encodeJpg(big, quality: 70));
      return out;
    } catch (_) {
      return null;
    }
  }

  /// نسخة أكبر للصورة الكاملة (بتتحفظ في الباكِت الخاص).
  static Future<File?> resized(File src, {int maxWidth = 1600, int quality = 88}) async {
    try {
      final bytes = await src.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return null;
      final img.Image out = decoded.width <= maxWidth
          ? decoded
          : img.copyResize(decoded, width: maxWidth, interpolation: img.Interpolation.average);
      final file = File('${src.path}.full.jpg');
      await file.writeAsBytes(img.encodeJpg(out, quality: quality));
      return file;
    } catch (_) {
      return null;
    }
  }
}

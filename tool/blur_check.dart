import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

import '../lib/services/image_tools.dart';

/// فحص إن التغبيش حقيقي: بنقيس حدة التفاصيل (فرق البكسلات المتجاورة) قبل وبعد.
double sharpness(img.Image im) {
  double total = 0;
  int count = 0;
  for (int y = 1; y < im.height; y++) {
    for (int x = 1; x < im.width; x++) {
      final a = im.getPixel(x, y);
      final b = im.getPixel(x - 1, y);
      final c = im.getPixel(x, y - 1);
      final d = ((a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs()) / 3;
      final e = ((a.r - c.r).abs() + (a.g - c.g).abs() + (a.b - c.b).abs()) / 3;
      total += d + e;
      count += 2;
    }
  }
  return count == 0 ? 0 : total / count;
}

Future<void> main() async {
  // صورة اختبار: مربعات أبيض/أسود حادة (أعلى تفاصيل ممكنة)
  final img.Image src = img.Image(width: 240, height: 320);
  for (int y = 0; y < src.height; y++) {
    for (int x = 0; x < src.width; x++) {
      final bool white = ((x ~/ 12) + (y ~/ 12)) % 2 == 0;
      src.setPixelRgb(x, y, white ? 255 : 0, white ? 255 : 0, white ? 255 : 0);
    }
  }
  final File input = File('/tmp/blurcheck-in.jpg');
  await input.writeAsBytes(img.encodeJpg(src, quality: 95));

  final File? clear = await ImageTools.clearThumb(input, width: 540);
  final File? blurred = await ImageTools.blurredThumb(input, width: 540);
  if (clear == null || blurred == null) {
    print('FAIL: processing returned null');
    exit(1);
  }

  final double sIn = sharpness(img.decodeImage(await input.readAsBytes())!);
  final double sClear = sharpness(img.decodeImage(await clear.readAsBytes())!);
  final double sBlur = sharpness(img.decodeImage(await blurred.readAsBytes())!);

  print('sharpness input  = ${sIn.toStringAsFixed(2)}');
  print('sharpness clear  = ${sClear.toStringAsFixed(2)}');
  print('sharpness blur   = ${sBlur.toStringAsFixed(2)}');
  final double ratio = sBlur / sIn;
  print('blur/input ratio = ${ratio.toStringAsFixed(3)}');
  final bool ok = ratio < 0.15 && sBlur < sClear / 3;
  print(ok ? 'RESULT: BLUR IS REAL' : 'RESULT: BLUR TOO WEAK');
  if (!ok) exit(1);
  // إحصائية إضافية: مدى التباين
  final double span = math.max(0, sClear - sBlur);
  print('clear-blur difference = ${span.toStringAsFixed(2)}');
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ehtewa/services/tus_uploader.dart';

/// سيرفر محلي بيحاكي TUS وبيقطّع الاتصال أول محاولتين — عشان نتأكد إن إعادة المحاولة والاستكمال شغالين.
Future<void> main() async {
  final File file = File('/tmp/tus-local.bin');
  final RandomAccessFile raf = await file.open(mode: FileMode.write);
  await raf.writeFrom(List<int>.generate(1024 * 1024 * 12, (int i) => i % 251));
  await raf.close();
  final int total = await file.length();

  int stored = 0;
  int patchAttempts = 0;

  final HttpServer server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final String base = 'http://127.0.0.1:${server.port}';
  print('local tus server on $base');

  server.listen((HttpRequest req) async {
    if (req.method == 'POST') {
      await req.drain<void>();
      req.response.statusCode = 201;
      req.response.headers.set('Location', '$base/session/1');
      await req.response.close();
      return;
    }
    if (req.method == 'HEAD') {
      req.response.statusCode = 200;
      req.response.headers.set('Upload-Offset', '$stored');
      await req.response.close();
      return;
    }
    if (req.method == 'PATCH') {
      patchAttempts++;
      final int offset = int.tryParse(req.headers.value('upload-offset') ?? '0') ?? 0;
      final List<int> body = await req.fold<List<int>>(<int>[], (List<int> a, List<int> b) => a..addAll(b));
      if (patchAttempts <= 2) {
        // نقطع الاتصال من غير رد (زي الشبكة لما بتموت في نص الرفع)
        print('simulated drop on attempt $patchAttempts at offset $offset');
        req.response.detachSocket().then((Socket s) => s.destroy());
        return;
      }
      stored = offset + body.length;
      req.response.statusCode = 204;
      req.response.headers.set('Upload-Offset', '$stored');
      await req.response.close();
      return;
    }
    req.response.statusCode = 404;
    await req.response.close();
  });

  final TusUploader up = TusUploader(
    file: file,
    bucket: 'videos',
    objectPath: 'local.mp4',
    baseUrl: base,
    onProgress: (int sent, int t, double speed, int attempt) {
      if (attempt > 0) print('progress ${(sent / 1048576).toStringAsFixed(1)}MB attempt=$attempt');
    },
    onLog: (String m) => print('log: $m'),
  );

  final DateTime t0 = DateTime.now();
  try {
    await up.upload();
  } catch (e) {
    print('FAILED: $e');
    await server.close(force: true);
    exit(1);
  }
  final int secs = DateTime.now().difference(t0).inSeconds;
  print('done in ${secs}s — stored=$stored total=$total patches=$patchAttempts');
  print(stored == total ? 'RETRY+RESUME OK ✔' : 'MISMATCH ✘');
  await server.close(force: true);
  exit(stored == total ? 0 : 1);
}

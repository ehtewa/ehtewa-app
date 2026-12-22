import 'dart:io';
import 'dart:math';

import 'package:ehtewa/services/tus_uploader.dart';

Future<File> makeFile(int mb) async {
  final File f = File('/tmp/tus-test-$mb.bin');
  if (await f.exists() && await f.length() == mb * 1024 * 1024) return f;
  final RandomAccessFile raf = await f.open(mode: FileMode.write);
  final Random rnd = Random(7);
  final List<int> block = List<int>.generate(1024 * 1024, (_) => rnd.nextInt(256));
  for (int i = 0; i < mb; i++) {
    await raf.writeFrom(block);
  }
  await raf.close();
  return f;
}

String serviceKey() {
  final File f = File('/workspace/ehtewa/.secrets/sb_sr');
  return f.existsSync() ? f.readAsStringSync().trim() : '';
}

Future<int?> remoteSizeAuth(String path) async {
  final HttpClient client = HttpClient();
  try {
    final HttpClientRequest req = await client.headUrl(
        Uri.parse('${TusUploader.supabaseUrl}/storage/v1/object/videos/$path'));
    req.headers.set('Authorization', 'Bearer ${serviceKey()}');
    req.headers.set('apikey', serviceKey());
    final HttpClientResponse res = await req.close();
    await res.drain<void>();
    if (res.statusCode != 200) return -res.statusCode;
    return int.tryParse(res.headers.value('content-length') ?? '');
  } finally {
    client.close(force: true);
  }
}

Future<int?> remoteSize(String path) async {
  final HttpClient client = HttpClient();
  try {
    final HttpClientRequest req = await client.headUrl(
        Uri.parse('${TusUploader.supabaseUrl}/storage/v1/object/videos/$path'));
    req.headers.set('Authorization', 'Bearer ${TusUploader.anonKey}');
    req.headers.set('apikey', TusUploader.anonKey);
    final HttpClientResponse res = await req.close();
    await res.drain<void>();
    if (res.statusCode != 200) return res.statusCode;
    return int.tryParse(res.headers.value('content-length') ?? '');
  } finally {
    client.close(force: true);
  }
}

Future<void> main(List<String> args) async {
  final File file = await makeFile(40);
  final int size = await file.length();
  print('file: ${file.path} (${(size / 1048576).toStringAsFixed(1)} MB)');
  final String name = 'tustest-${DateTime.now().millisecondsSinceEpoch}.mp4';

  int lastPct = -1;
  final DateTime t0 = DateTime.now();
  final TusUploader up = TusUploader(
    file: file,
    bucket: 'videos',
    objectPath: name,
    onLog: (String m) => print('log: $m'),
    onProgress: (int sent, int total, double speed, int attempt) {
      final int pct = total == 0 ? 0 : (sent * 100 ~/ total);
      if (pct != lastPct && pct % 10 == 0) {
        lastPct = pct;
        print('progress $pct%  ${(sent / 1048576).toStringAsFixed(1)}MB  '
            '${(speed / 1048576).toStringAsFixed(2)} MB/s  attempt=$attempt');
      }
    },
  );
  await up.upload();

  final double secs = DateTime.now().difference(t0).inMilliseconds / 1000.0;
  print('upload finished in ${secs.toStringAsFixed(1)}s');
  final int? remote = await remoteSizeAuth(name);
  print('remote size on server: $remote  (local $size)');
  print(remote == size ? 'SIZE MATCH ✔' : 'SIZE MISMATCH ✘');

  // ---- اختبار الاستكمال: جزء واحد، بعدين نكمّل بجلسة جديدة ----
  final String name2 = 'tusresume-${DateTime.now().millisecondsSinceEpoch}.mp4';
  final TusUploader part = TusUploader(file: file, bucket: 'videos', objectPath: name2);
  final String url2 = await part.create();
  final int after = await part.sendOneChunk(url2, 0);
  print('partial upload stopped at ${(after / 1048576).toStringAsFixed(1)} MB');
  final TusUploader resume = TusUploader(file: file, bucket: 'videos', objectPath: name2,
      onLog: (String m) => print('resume log: $m'));
  await resume.upload(resumeUrl: url2);
  final int? remote2 = await remoteSizeAuth(name2);
  print('resumed object size: $remote2  (local $size)');
  print(remote2 == size ? 'RESUME MATCH ✔' : 'RESUME MISMATCH ✘');
  print('OBJECTS: $name $name2');
}

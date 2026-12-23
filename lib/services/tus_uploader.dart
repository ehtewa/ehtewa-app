import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// رفع مُستكمَل (resumable) لـSupabase Storage ببروتوكول TUS.
/// بيقسّم الملف لأجزاء، بيعيد المحاولة لوحده، ولو قفل خالص بيقدر يكمّل من نفس المكان.
class TusUploader {
  static const String supabaseUrl = 'https://cilnxrycztmjzqypynmu.supabase.co';
  static const String anonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImNpbG54cnljenRtanpxeXB5bm11Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTc5NTUzMzAsImV4cCI6MjExMzUzMTMzMH0.6RFO8Li51qA7nPcnNUyh94r__5JC-jUWtqLo2g_WCoE';

  static const int chunkSize = 6 * 1024 * 1024; // ٦ ميجا — مضاعف لـ256 كيلو
  static const int maxRetries = 3;

  final File file;
  final String bucket;
  final String objectPath;
  final String contentType;
  final String baseUrl;

  /// (اتبعت, الإجمالي, بايت/ثانية, المحاولة الحالية)
  final void Function(int sent, int total, double bytesPerSecond, int attempt)? onProgress;
  final void Function(String message)? onLog;

  TusUploader({
    required this.file,
    required this.bucket,
    required this.objectPath,
    this.contentType = 'video/mp4',
    this.baseUrl = supabaseUrl,
    this.onProgress,
    this.onLog,
  });

  String? _uploadUrl;

  String? get uploadUrl => _uploadUrl;

  static String _b64(String v) => base64.encode(utf8.encode(v));

  Map<String, String> get _authHeaders => <String, String>{
        'Authorization': 'Bearer $anonKey',
        'apikey': anonKey,
        'Tus-Resumable': '1.0.0',
      };

  /// بيفتح جلسة رفع جديدة ويرجّع لينك الجلسة.
  Future<String> create() async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30);
    try {
      final HttpClientRequest req =
          await client.postUrl(Uri.parse('$baseUrl/storage/v1/upload/resumable'));
      _authHeaders.forEach(req.headers.set);
      req.headers.set('Upload-Length', '${await file.length()}');
      req.headers.set(
        'Upload-Metadata',
        'bucketName ${_b64(bucket)},objectName ${_b64(objectPath)},'
            'contentType ${_b64(contentType)},cacheControl ${_b64('3600')}',
      );
      req.headers.set('x-upsert', 'false');
      final HttpClientResponse res = await req.close().timeout(const Duration(seconds: 60));
      await res.drain<void>();
      if (res.statusCode != 201 && res.statusCode != 200) {
        throw TusException('create_failed', 'فشل بدء الرفع (${res.statusCode})');
      }
      final String? loc = res.headers.value('location');
      if (loc == null || loc.isEmpty) {
        throw TusException('no_location', 'السيرفر مارجّعش مكان الرفع');
      }
      _uploadUrl = loc.startsWith('http') ? loc : '$baseUrl/storage/v1$loc';
      return _uploadUrl!;
    } finally {
      client.close(force: true);
    }
  }

  /// بيسأل السيرفر وصل لحد فين.
  Future<int> offset(String url) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final HttpClientRequest req = await client.headUrl(Uri.parse(url));
      _authHeaders.forEach(req.headers.set);
      final HttpClientResponse res = await req.close().timeout(const Duration(seconds: 30));
      await res.drain<void>();
      if (res.statusCode == 404) return 0;
      if (res.statusCode != 200) {
        throw TusException('offset_failed', 'مش قادر أعرف مكان الوقوف (${res.statusCode})');
      }
      final String? off = res.headers.value('upload-offset');
      return int.tryParse(off ?? '0') ?? 0;
    } finally {
      client.close(force: true);
    }
  }

  /// بيرفع جزء واحد من مكان معيّن.
  Future<int> _patchChunk(String url, int from) async {
    final int total = await file.length();
    final int end = (from + chunkSize) > total ? total : from + chunkSize;
    final int length = end - from;

    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30);
    try {
      final HttpClientRequest req = await client.patchUrl(Uri.parse(url));
      _authHeaders.forEach(req.headers.set);
      req.headers.set('Upload-Offset', '$from');
      req.headers.set('Content-Type', 'application/offset+octet-stream');
      req.headers.contentLength = length;

      final RandomAccessFile raf = await file.open();
      try {
        await raf.setPosition(from);
        int sent = 0;
        while (sent < length) {
          final int take = (length - sent) > (256 * 1024) ? 256 * 1024 : length - sent;
          final List<int> buf = await raf.read(take);
          if (buf.isEmpty) break;
          req.add(buf);
          sent += buf.length;
          onProgress?.call(from + sent, total, _avgSpeed, _attempt);
        }
        await req.flush();
      } finally {
        await raf.close();
      }

      final HttpClientResponse res = await req.close().timeout(const Duration(minutes: 5));
      await res.drain<void>();
      if (res.statusCode != 204 && res.statusCode != 200) {
        throw TusException('chunk_failed', 'الجزء اترفض (${res.statusCode})');
      }
      // السرعة الحقيقية: بنقيسها بعد ما الجزء يوصل فعلًا للسيرفر
      final double chunkSecs =
          DateTime.now().difference(_startedAt).inMilliseconds / 1000.0;
      _doneBytes = end;
      _avgSpeed = chunkSecs > 0 ? _doneBytes / chunkSecs : 0;
      onProgress?.call(end, total, _avgSpeed, _attempt);
      final String? off = res.headers.value('upload-offset');
      return int.tryParse(off ?? '') ?? end;
    } finally {
      client.close(force: true);
    }
  }

  /// بيرفع جزء واحد بس (مفيدة للاختبار ولإعادة المحاولة اليدوية).
  Future<int> sendOneChunk(String url, int from) => _patchChunk(url, from);

  int _attempt = 0;
  int _doneBytes = 0;
  double _avgSpeed = 0;
  DateTime _startedAt = DateTime.now();

  /// بيرفع الملف كله، مع إعادة محاولة واستكمال من آخر مكان.
  /// [resumeUrl] لو عندك جلسة قديمة عايز تكمّل عليها.
  Future<void> upload({String? resumeUrl, void Function()? onRetry}) async {
    final int total = await file.length();
    String url = resumeUrl ?? _uploadUrl ?? await create();
    _uploadUrl = url;

    _startedAt = DateTime.now();
    int done = await offset(url);
    _doneBytes = done;
    if (done > 0) onLog?.call('بنكمّل من ${(done / 1048576).toStringAsFixed(1)} ميجا');
    onProgress?.call(done, total, 0, 0);

    while (done < total) {
      try {
        _attempt++;
        done = await _patchChunk(url, done);
        _attempt = 0;
      } catch (e) {
        if (_attempt >= maxRetries) {
          throw TusException('gave_up', _message(e));
        }
        onRetry?.call();
        final int wait = 2 * (1 << (_attempt - 1)); // ٢، ٤، ٨ ثواني
        onLog?.call('الاتصال اتقطع — بنعيد المحاولة بعد $wait ثانية (محاولة $_attempt)');
        await Future<void>.delayed(Duration(seconds: wait));
        // بنسأل السيرفر من جديد قبل ما نكمل
        try {
          done = await offset(url);
        } catch (_) {
          // لو حتى السؤال فشل، بنعيد إنشاء الجلسة من نفس المكان
          url = await create();
          _uploadUrl = url;
          done = await offset(url);
        }
      }
    }
  }

  String _message(Object e) {
    final String raw = e.toString();
    if (e is TusException) return e.arabic;
    if (raw.contains('SocketException') || raw.contains('Connection reset')) {
      return 'الاتصال بالإنترنت اتقطع أثناء الرفع';
    }
    if (raw.contains('TimeoutException')) return 'الرفع خد وقت أطول من المسموح';
    return 'حصل خطأ أثناء الرفع';
  }
}

class TusException implements Exception {
  final String code;
  final String arabic;
  TusException(this.code, this.arabic);

  @override
  String toString() => '$code: $arabic';
}

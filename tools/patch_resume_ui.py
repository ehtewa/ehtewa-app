import os
os.chdir('/workspace/ehtewa')

# fix typo in upload_service
p = 'lib/services/upload_service.dart'
s = open(p).read()
s = s.replace('double doubleSpeed', 'double bytesPerSecond')
open(p, 'w').write(s)

p = 'lib/screens/admin_screen.dart'
s = open(p).read()

# 1) state fields + initState
if '_pct' not in s:
    s = s.replace("""  bool _uploading = false;
  String _stage = '';
  String? _error;

  @override
  void dispose() {""",
"""  bool _uploading = false;
  String _stage = '';
  String? _error;
  double _pct = 0;
  double _speed = 0;
  int _attempt = 0;
  String _log = '';
  bool _hasPending = false;

  @override
  void initState() {
    super.initState();
    UploadService.pendingUpload().then((Map<String, dynamic>? p) {
      if (mounted && p != null) setState(() => _hasPending = true);
    });
  }

  @override
  void dispose() {""")

# 2) upload method with progress + resume
old_upload_start = "  Future<void> _upload() async {"
old_upload_end = "  @override\n  Widget build(BuildContext context) {\n    final L t = L.of(context);\n    return ListView(\n      padding: const EdgeInsets.all(16),\n      children: [\n        GestureDetector(\n          onTap: _uploading ? null : _pick,"
i = s.index(old_upload_start)
j = s.index(old_upload_end)
new_upload = """  void _onProgress(int sent, int total, double speed, int attempt) {
    if (!mounted) return;
    setState(() {
      _pct = total == 0 ? 0 : sent / total;
      _speed = speed;
      _attempt = attempt;
    });
  }

  Future<void> _upload() async {
    if (_picked == null) {
      setState(() => _error = 'اختار فيديو من الموبايل الأول.');
      return;
    }
    if (_title.text.trim().isEmpty) {
      setState(() => _error = 'اكتب عنوان للفيديو.');
      return;
    }
    setState(() {
      _uploading = true;
      _error = null;
      _stage = 'compress';
      _pct = 0;
      _speed = 0;
      _log = '';
    });
    try {
      await UploadService.uploadVideo(
        video: File(_picked!.path),
        title: _title.text,
        description: _desc.text,
        isFree: _free,
        category: _category,
        adminEmail: FirebaseAuth.instance.currentUser?.email ?? '',
        onStage: (String v) {
          if (mounted) setState(() => _stage = v);
        },
        onProgress: _onProgress,
        onLog: (String m) {
          if (mounted) setState(() => _log = m);
        },
      );
      if (!mounted) return;
      _title.clear();
      _desc.clear();
      setState(() {
        _picked = null;
        _hasPending = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L.of(context).t('upload_done'))),
      );
    } catch (e) {
      if (!mounted) return;
      final String msg = e is TusException ? e.arabic : 'حصل خطأ مش متوقع';
      final bool canResume = await UploadService.pendingUpload() != null;
      if (!mounted) return;
      setState(() {
        _error = canResume
            ? '$msg. الرفع اتحفظ عند ${(_pct * 100).toStringAsFixed(0)}% — دوس «كمّل الرفع».'
            : '$msg. جرّب تختار الفيديو وتعمل رفع من جديد.';
        _hasPending = canResume;
      });
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _resume() async {
    setState(() {
      _uploading = true;
      _error = null;
      _stage = 'upload_video';
      _log = '';
    });
    try {
      await UploadService.resumePending(
        onStage: (String v) {
          if (mounted) setState(() => _stage = v);
        },
        onProgress: _onProgress,
        onLog: (String m) {
          if (mounted) setState(() => _log = m);
        },
      );
      if (!mounted) return;
      setState(() {
        _hasPending = false;
        _picked = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L.of(context).t('upload_done'))),
      );
    } catch (e) {
      if (!mounted) return;
      final String msg = e is TusException ? e.arabic : 'حصل خطأ مش متوقع';
      setState(() => _error = msg);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

"""
s = s[:i] + new_upload + s[j:]

# 3) progress UI + resume button
old_ui = """        if (_uploading) ...[
          Row(
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(color: C.orange, strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(_stageLabel(_stage), style: const TextStyle(fontSize: 12, color: C.muted)),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        PrimaryButton(
          label: _uploading ? t.t('uploading') : t.t('upload'),
          loading: _uploading,
          onPressed: _uploading ? null : _upload,
        ),"""
new_ui = """        if (_uploading) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_stageLabel(_stage)} ${_pct > 0 ? '${(_pct * 100).toStringAsFixed(0)}%' : ''}',
                  style: const TextStyle(fontSize: 12, color: C.muted),
                ),
              ),
              if (_pct > 0)
                Text(
                  '${(_speed / 1048576).toStringAsFixed(1)} م.ب/ث',
                  style: const TextStyle(fontSize: 11, color: C.orange),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: _pct == 0 ? null : _pct,
              minHeight: 8,
              backgroundColor: C.card2,
              valueColor: const AlwaysStoppedAnimation<Color>(C.orange),
            ),
          ),
          if (_attempt > 0) ...[
            const SizedBox(height: 6),
            Text(
              'بيحاول تاني... (محاولة $_attempt)',
              style: const TextStyle(fontSize: 11, color: C.orange),
            ),
          ],
          if (_log.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(_log, style: const TextStyle(fontSize: 11, color: C.muted)),
          ],
          const SizedBox(height: 12),
        ],
        PrimaryButton(
          label: _uploading ? t.t('uploading') : t.t('upload'),
          loading: _uploading,
          onPressed: _uploading ? null : _upload,
        ),
        if (_hasPending && !_uploading) ...[
          const SizedBox(height: 10),
          GhostButton(
            label: 'كمّل الرفع اللي اتقطع',
            icon: Icons.refresh_rounded,
            onPressed: _resume,
          ),
        ],"""
assert old_ui in s
s = s.replace(old_ui, new_ui)

if "import '../services/tus_uploader.dart';" not in s:
    s = s.replace("import '../services/upload_service.dart';",
                  "import '../services/tus_uploader.dart';\nimport '../services/upload_service.dart';")
open(p, 'w').write(s)
print('admin patched')

import os
os.chdir('/workspace/ehtewa')

# ---------- E) photos_screen ----------
p = 'lib/screens/photos_screen.dart'
s = open(p).read()
if 'signedPhotoUrl' not in s:
    s = s.replace("import '../services/content_service.dart';",
                  "import '../services/content_service.dart';\nimport '../services/storage_service.dart';")
    s = s.replace("          future: ContentService.photoUrl(p.id),", "          future: _photoUrl(p),")
    s = s.replace("""  @override
  Widget build(BuildContext context) {""",
"""  Future<String?> _photoUrl(PhotoItem p) async {
    if (p.storagePath.isNotEmpty) {
      try {
        return await StorageService.signedPhotoUrl(p.storagePath);
      } catch (_) {
        return null;
      }
    }
    return ContentService.photoUrl(p.id);
  }

  @override
  Widget build(BuildContext context) {""", 1)
    s = s.replace("                                    AppThumb(url: p.thumb, seed: p.id.hashCode),",
                  "                                    _PhotoThumb(photo: p, locked: locked),")
    s += """

class _PhotoThumb extends StatelessWidget {
  final PhotoItem photo;
  final bool locked;
  const _PhotoThumb({required this.photo, required this.locked});

  @override
  Widget build(BuildContext context) {
    if (photo.thumb.isNotEmpty) {
      return AppThumb(url: photo.thumb, seed: photo.id.hashCode);
    }
    if (locked || photo.storagePath.isEmpty) {
      return Container(color: C.card2);
    }
    return FutureBuilder<String?>(
      future: StorageService.signedPhotoUrl(photo.storagePath),
      builder: (BuildContext context, AsyncSnapshot<String?> snap) {
        if (snap.data == null) return Container(color: C.card2);
        return AppThumb(url: snap.data!, seed: photo.id.hashCode);
      },
    );
  }
}
"""
    open(p, 'w').write(s)
    print('photos screen ok')
else:
    print('photos screen already')

# ---------- F) admin photos tab ----------
p = 'lib/screens/admin_screen.dart'
s = open(p).read()
if '_PhotosTab' not in s:
    s = s.replace("late final TabController _tab = TabController(length: 5, vsync: this);",
                  "late final TabController _tab = TabController(length: 6, vsync: this);")
    s = s.replace("""            Tab(text: L.of(context).t('admin_videos')),""",
"""            Tab(text: L.of(context).t('admin_videos')),
            Tab(text: L.of(context).t('photos')),""")
    s = s.replace("""        children: const [
          _VideosTab(),""",
"""        children: const [
          _VideosTab(),
          _PhotosTab(),""")
    s += """

class _PhotosTab extends StatefulWidget {
  const _PhotosTab();

  @override
  State<_PhotosTab> createState() => _PhotosTabState();
}

class _PhotosTabState extends State<_PhotosTab> {
  XFile? _picked;
  bool _free = false;
  bool _busy = false;
  String? _error;

  Future<void> _pick() async {
    final XFile? file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 88,
    );
    if (file == null) return;
    setState(() {
      _picked = file;
      _error = null;
    });
  }

  Future<void> _upload() async {
    if (_picked == null) {
      setState(() => _error = 'اختار صورة من الموبايل الأول.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await UploadService.uploadPhoto(
        image: File(_picked!.path),
        isFree: _free,
        adminEmail: FirebaseAuth.instance.currentUser?.email ?? '',
      );
      if (!mounted) return;
      setState(() => _picked = null);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L.of(context).t('upload_done'))),
      );
    } catch (e) {
      if (mounted) setState(() => _error = '${L.of(context).t('upload_failed')} ($e)');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GestureDetector(
          onTap: _busy ? null : _pick,
          child: Container(
            height: 120,
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _picked == null ? C.line : C.orange.withValues(alpha: 0.6)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _picked == null ? Icons.add_photo_alternate_rounded : Icons.check_circle_rounded,
                  color: _picked == null ? C.muted : C.orange,
                  size: 28,
                ),
                const SizedBox(height: 8),
                Text(
                  _picked == null ? tr('اختار صورة من الموبايل') : _picked!.path.split('/').last,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: _picked == null ? C.muted : C.text),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Text(t.t('free_switch'), style: const TextStyle(fontSize: 13, color: C.muted)),
            Switch(
              value: _free,
              activeThumbColor: C.orange,
              onChanged: (bool v) => setState(() => _free = v),
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: C.orange, fontSize: 12)),
        ],
        const SizedBox(height: 10),
        PrimaryButton(
          label: _busy ? t.t('uploading') : t.t('upload'),
          loading: _busy,
          onPressed: _busy ? null : _upload,
        ),
        const SizedBox(height: 24),
        StreamBuilder<List<PhotoItem>>(
          stream: ContentService.photos(),
          builder: (BuildContext context, AsyncSnapshot<List<PhotoItem>> snap) {
            final list = snap.data ?? const <PhotoItem>[];
            if (list.isEmpty) {
              return EmptyState(title: t.t('no_photos'), subtitle: t.t('no_photos_sub'), icon: Icons.photo_library_outlined);
            }
            return Column(
              children: [
                for (final PhotoItem ph in list)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: C.card2,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        ph.isFree ? Icons.lock_open_rounded : Icons.lock_rounded,
                        size: 18,
                        color: C.orange,
                      ),
                    ),
                    title: Text(
                      ph.isFree ? t.t('free') : t.t('subscribers'),
                      style: const TextStyle(fontSize: 13),
                    ),
                    subtitle: Text(
                      timeAgo(ph.createdAt),
                      style: const TextStyle(fontSize: 11, color: C.muted),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: C.muted, size: 20),
                      onPressed: () async {
                        if (ph.storagePath.isNotEmpty) {
                          await StorageService.deleteObject(bucket: 'photos', path: ph.storagePath);
                        }
                        await AdminService.deletePhoto(ph.id);
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
"""
    open(p, 'w').write(s)
    print('admin photos tab ok')
else:
    print('admin photos tab already')

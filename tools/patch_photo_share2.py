import os
os.chdir('/workspace/ehtewa')

# ---------- root shell: photo deep links ----------
p = 'lib/screens/root_shell.dart'
s = open(p).read()
if 'PhotoViewScreen' not in s:
    s = s.replace("import 'photos_screen.dart';", "import 'photo_view_screen.dart';\nimport 'photos_screen.dart';")
    s = s.replace("  StreamSubscription<String>? _linkSub;",
                  "  StreamSubscription<String>? _linkSub;\n  StreamSubscription<String>? _photoLinkSub;")
    s = s.replace("""    _linkSub = DeepLinkService.ids.listen(_openFromLink);
    final String? pending = DeepLinkService.takePending();
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openFromLink(pending));
    }""",
"""    _linkSub = DeepLinkService.ids.listen(_openFromLink);
    _photoLinkSub = DeepLinkService.photoIds.listen(_openPhotoFromLink);
    final String? pending = DeepLinkService.takePending();
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openFromLink(pending));
    }
    final String? pendingPhoto = DeepLinkService.takePendingPhoto();
    if (pendingPhoto != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openPhotoFromLink(pendingPhoto));
    }""")
    s = s.replace("""    _linkSub?.cancel();
    super.dispose();""",
"""    _linkSub?.cancel();
    _photoLinkSub?.cancel();
    super.dispose();""")
    s = s.replace("""  Future<void> _openFromLink(String id) async {""",
"""  Future<void> _openPhotoFromLink(String id) async {
    final PhotoItem? photo = await ContentService.photoById(id);
    if (!mounted) return;
    if (photo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L.of(context).t('video_missing'))),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoViewScreen(user: widget.user, photo: photo),
      ),
    );
  }

  Future<void> _openFromLink(String id) async {""")
    open(p, 'w').write(s)
    print('root ok')

# ---------- photos screen: share buttons ----------
p = 'lib/screens/photos_screen.dart'
s = open(p).read()
if 'photoLinkFor' not in s:
    s = s.replace("import '../services/storage_service.dart';",
                  "import 'package:share_plus/share_plus.dart';\n\nimport '../services/deep_link_service.dart';\nimport '../services/storage_service.dart';")
    # share in dialog
    s = s.replace("""                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: Text(tr('إغلاق'), style: TextStyle(color: C.orange)),
                    ),""",
"""                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        TextButton.icon(
                          onPressed: () => SharePlus.instance.share(
                            ShareParams(
                              text: '${tr('صورة من احتواء')}\\n${DeepLinkService.photoLinkFor(p.id)}',
                            ),
                          ),
                          icon: const Icon(Icons.share_rounded, size: 18, color: C.orange),
                          label: Text(tr('شارك'), style: const TextStyle(color: C.orange)),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: Text(tr('إغلاق'), style: TextStyle(color: C.orange)),
                        ),
                      ],
                    ),""")
    # share icon on grid tile
    s = s.replace("""                                    _PhotoThumb(photo: p, locked: locked),""",
"""                                    _PhotoThumb(photo: p, locked: locked),
                                    Positioned(
                                      top: 4,
                                      left: 4,
                                      child: GestureDetector(
                                        onTap: () => SharePlus.instance.share(
                                          ShareParams(
                                            text: '${tr('صورة من احتواء')}\\n${DeepLinkService.photoLinkFor(p.id)}',
                                          ),
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.all(5),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withValues(alpha: 0.55),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(Icons.share_rounded, size: 14, color: Colors.white),
                                        ),
                                      ),
                                    ),""")
    open(p, 'w').write(s)
    print('photos ok')

# ---------- manifest: photo intent filters ----------
p = 'android/app/src/main/AndroidManifest.xml'
s = open(p).read()
if 'android:host="photo"' not in s:
    s = s.replace("""                <data android:scheme="ehtewa" android:host="video"/>
            </intent-filter>""",
"""                <data android:scheme="ehtewa" android:host="video"/>
                <data android:scheme="ehtewa" android:host="photo"/>
            </intent-filter>""")
    s = s.replace("""                <data android:scheme="https" android:host="solygalal30-pixel.github.io" android:pathPrefix="/v"/>
            </intent-filter>""",
"""                <data android:scheme="https" android:host="solygalal30-pixel.github.io" android:pathPrefix="/v"/>
                <data android:scheme="https" android:host="solygalal30-pixel.github.io" android:pathPrefix="/p"/>
            </intent-filter>""")
    open(p, 'w').write(s)
    print('manifest ok')

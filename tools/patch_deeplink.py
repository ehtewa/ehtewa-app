import os
os.chdir('/workspace/ehtewa')

# ---------- 1) content service: video by id ----------
p = 'lib/services/content_service.dart'
s = open(p).read()
if 'videoById' not in s:
    s = s.replace("  static Future<String?> videoUrl(String id) async {",
"""  static Future<VideoItem?> videoById(String id) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> d =
          await _db.collection('videos').doc(id).get();
      if (!d.exists) return null;
      return VideoItem.fromDoc(d);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> videoUrl(String id) async {""")
    open(p, 'w').write(s)
    print('content ok')

# ---------- 2) ui.dart: share button in VideoRow ----------
p = 'lib/widgets/ui.dart'
s = open(p).read()
if 'share_plus' not in s:
    s = s.replace("import 'package:cached_network_image/cached_network_image.dart';",
                  "import 'package:cached_network_image/cached_network_image.dart';\nimport 'package:share_plus/share_plus.dart';")
    s = s.replace("import '../services/storage_service.dart';",
                  "import '../services/deep_link_service.dart';\nimport '../services/storage_service.dart';")
    s = s.replace("""                  Text(
                    '${compactNumber(video.views)} ${currentLang == 'ar' ? 'مشاهدة' : 'views'} · ${timeAgo(video.createdAt)}',
                    style: TextStyle(fontSize: 11, color: C.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}""",
"""                  Text(
                    '${compactNumber(video.views)} ${currentLang == 'ar' ? 'مشاهدة' : 'views'} · ${timeAgo(video.createdAt)}',
                    style: TextStyle(fontSize: 11, color: C.muted),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(Icons.share_rounded, size: 18, color: C.muted),
              tooltip: currentLang == 'ar' ? 'مشاركة' : 'Share',
              onPressed: () => SharePlus.instance.share(ShareParams(
                text: '${video.title}\\n${DeepLinkService.linkFor(video.id)}',
              )),
            ),
          ],
        ),
      ),
    );
  }
}""")
    open(p, 'w').write(s)
    print('ui ok')

# ---------- 3) video detail: share chip ----------
p = 'lib/screens/video_detail_screen.dart'
s = open(p).read()
if 'DeepLinkService' not in s:
    s = s.replace("import '../services/comment_service.dart';",
                  "import '../services/comment_service.dart';\nimport '../services/deep_link_service.dart';")
    s = s.replace("import 'package:video_player/video_player.dart';",
                  "import 'package:share_plus/share_plus.dart';\nimport 'package:video_player/video_player.dart';")
    s = s.replace("""        if (canDownload)
          _actionChip(""",
"""        _actionChip(
          icon: Icons.share_rounded,
          label: t.t('share'),
          active: false,
          onTap: () => SharePlus.instance.share(ShareParams(
            text: '${widget.video.title}\\n${DeepLinkService.linkFor(widget.video.id)}',
          )),
        ),
        const SizedBox(width: 8),
        if (canDownload)
          _actionChip(""")
    open(p, 'w').write(s)
    print('detail ok')

# ---------- 4) root shell: handle incoming links ----------
p = 'lib/screens/root_shell.dart'
s = open(p).read()
if 'DeepLinkService' not in s:
    s = s.replace("import '../l10n.dart';",
                  "import 'dart:async';\n\nimport '../l10n.dart';\nimport '../services/content_service.dart';\nimport '../services/deep_link_service.dart';")
    s = s.replace("import 'videos_screen.dart';", "import 'video_detail_screen.dart';\nimport 'videos_screen.dart';")
    s = s.replace("""class _RootShellState extends State<RootShell> {
  int _index = 0;""",
"""class _RootShellState extends State<RootShell> {
  int _index = 0;
  StreamSubscription<String>? _linkSub;

  @override
  void initState() {
    super.initState();
    _linkSub = DeepLinkService.ids.listen(_openFromLink);
    final String? pending = DeepLinkService.takePending();
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openFromLink(pending));
    }
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    super.dispose();
  }

  Future<void> _openFromLink(String id) async {
    final VideoItem? video = await ContentService.videoById(id);
    if (!mounted) return;
    if (video == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L.of(context).t('video_missing'))),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoDetailScreen(user: widget.user, video: video),
      ),
    );
  }""")
    open(p, 'w').write(s)
    print('root ok')

# ---------- 5) main.dart: init deep links ----------
p = 'lib/main.dart'
s = open(p).read()
if 'DeepLinkService' not in s:
    s = s.replace("import 'screens/bootstrap_screen.dart';",
                  "import 'screens/bootstrap_screen.dart';\nimport 'services/deep_link_service.dart';")
    s = s.replace("""  void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EhtewaApp());
}""", "")
    s = s.replace("""void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const EhtewaApp());
}""",
"""void main() {
  WidgetsFlutterBinding.ensureInitialized();
  DeepLinkService.init();
  runApp(const EhtewaApp());
}""")
    open(p, 'w').write(s)
    print('main ok')

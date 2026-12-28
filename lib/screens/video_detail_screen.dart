import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/chat_service.dart';
import '../services/save_service.dart';
import '../services/comment_service.dart';
import '../services/deep_link_service.dart';
import '../services/content_service.dart';
import '../services/share_service.dart';
import '../services/storage_service.dart';
import '../services/user_data_service.dart';
import '../theme.dart';
import '../widgets/likes_sheet.dart';
import '../widgets/social_actions.dart';
import '../widgets/ui.dart';
import 'subscribe_screen.dart';

class VideoDetailScreen extends StatefulWidget {
  final AppUser user;
  final VideoItem video;
  const VideoDetailScreen({super.key, required this.user, required this.video});

  @override
  State<VideoDetailScreen> createState() => _VideoDetailScreenState();
}

class _VideoDetailScreenState extends State<VideoDetailScreen> {
  VideoPlayerController? _controller;
  String? _error;
  String? _errDetail;
  bool _slow = false;
  late final Stream<List<CommentItem>> _commentsStream =
      CommentService.comments(widget.video.id);
  bool _loading = true;
  bool _liked = false;
  bool _favorite = false;
  bool _downloading = false;
  bool _downloaded = false;
  int _resumeMs = 0;
  final TextEditingController _commentCtrl = TextEditingController();
  bool _sending = false;

  bool get _locked => !widget.video.isFree && !widget.user.isSubscriber && !widget.user.isAdmin;

  @override
  void initState() {
    super.initState();
    if (!_locked) {
      _load();
    } else {
      _loading = false;
    }
    ContentService.liked(widget.video.id, widget.user.uid).listen((bool liked) {
      if (mounted) setState(() => _liked = liked);
    });
    UserDataService.isFavorite(widget.user.uid, widget.video.id).listen((bool fav) {
      if (mounted) setState(() => _favorite = fav);
    });
    UserDataService.isDownloaded(widget.video.id).then((bool v) {
      if (mounted) setState(() => _downloaded = v);
    });
  }

  /// محاولة أولى، ولو فشلت محاولة تانية تلقائيًا (لينك منتهي أو نت متقطع)
  /// قبل ما تظهر أي رسالة للمستخدم.
  Future<void> _load() async {
    _errDetail = null;
    _slow = false;
    final Timer slow = Timer(const Duration(seconds: 6), () {
      if (mounted && _loading) setState(() => _slow = true);
    });
    try {
      await _start();
      slow.cancel();
      return;
    } catch (e) {
      slow.cancel();
      _errDetail = e.toString();
      if (e.toString().contains('subscription_required')) {
        if (!mounted) return;
        setState(() {
          _error = 'subscribers_only';
          _loading = false;
        });
        return;
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    try {
      await _start();
      slow.cancel();
    } catch (e) {
      slow.cancel();
      if (!mounted) return;
      setState(() {
        _error = e.toString().contains('subscription_required') ? 'subscribers_only' : 'video_error';
        _errDetail = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _start() async {
    final local = await UserDataService.downloadedFile(widget.video.id);
    final bool isLocal = await local.exists();
    _resumeMs = await UserDataService.progress(widget.user.uid, widget.video.id);

    String? source;
    if (isLocal) {
      source = local.path;
    } else if (widget.video.storagePath.isNotEmpty) {
      // لينك موقّع جديد في كل محاولة — عشان مايفشلش بسبب انتهاء الصلاحية.
      source = await StorageService.signedVideoUrl(widget.video.storagePath);
    } else {
      source = await ContentService.videoUrl(widget.video.id);
    }
    if (source == null) {
      throw Exception('video_missing');
    }
    final VideoPlayerController c = isLocal
        ? VideoPlayerController.file(File(source))
        : VideoPlayerController.networkUrl(Uri.parse(source));
    try {
      await c.initialize().timeout(const Duration(seconds: 20));
    } catch (e) {
      await c.dispose();
      rethrow;
    }
    if (_resumeMs > 3000) {
      await c.seekTo(Duration(milliseconds: _resumeMs));
    }
    c.addListener(_onTick);
    if (!mounted) {
      await c.dispose();
      return;
    }
    setState(() {
      _controller = c;
      _loading = false;
    });
    await c.play();
    ContentService.bumpViews(widget.video.id);
  }

  DateTime _lastSave = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastTick = DateTime.fromMillisecondsSinceEpoch(0);

  void _onTick() {
    if (!mounted) return;
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    // إعادة البناء كل لحظة بتصفّر أي StreamBuilder جوه الشاشة، فبنحدّثها
    // بمعدل معقول (٤ مرات في الثانية) بدل كل تِك من البلاير.
    final DateTime nowTick = DateTime.now();
    if (nowTick.difference(_lastTick).inMilliseconds < 250) return;
    _lastTick = nowTick;
    setState(() {});
    final now = DateTime.now();
    if (now.difference(_lastSave).inSeconds >= 5) {
      _lastSave = now;
      UserDataService.saveProgress(
        widget.user.uid,
        widget.video.id,
        c.value.position.inMilliseconds,
        c.value.duration.inMilliseconds,
      );
    }
  }

  @override
  void dispose() {
    final c = _controller;
    if (c != null) {
      UserDataService.saveProgress(
        widget.user.uid,
        widget.video.id,
        c.value.position.inMilliseconds,
        c.value.duration.inMilliseconds,
      );
      c.removeListener(_onTick);
      c.dispose();
    }
    _commentCtrl.dispose();
    super.dispose();
  }

  double _progress = 0;
  bool _cancelDownload = false;

  Future<void> _download() async {
    setState(() {
      _downloading = true;
      _progress = 0;
      _cancelDownload = false;
    });
    final String vid = widget.video.id;
    try {
      String? url;
      if (widget.video.storagePath.isNotEmpty) {
        url = await StorageService.signedVideoUrl(widget.video.storagePath);
      } else {
        url = await ContentService.videoUrl(vid);
      }
      if (url == null) throw Exception('no_url');
      final http.Client client = http.Client();
      final http.StreamedResponse res =
          await client.send(http.Request('GET', Uri.parse(url))).timeout(const Duration(minutes: 2));
      if (res.statusCode >= 300) throw Exception('download ${res.statusCode}');
      final int total = res.contentLength ?? 0;
      final File file = await UserDataService.downloadedFile(vid);
      final IOSink sink = file.openWrite();
      int got = 0;
      await for (final List<int> chunk in res.stream) {
        if (_cancelDownload) {
          await sink.close();
          client.close();
          try {
            await file.delete();
          } catch (_) {}
          if (mounted) setState(() { _downloading = false; _progress = 0; });
          return;
        }
        sink.add(chunk);
        got += chunk.length;
        if (total > 0 && mounted) setState(() => _progress = got / total);
      }
      await sink.flush();
      await sink.close();
      client.close();
      await UserDataService.saveDownloadMeta(
        widget.user.uid,
        vid,
        title: widget.video.title,
        thumb: widget.video.thumb,
        durationSec: widget.video.durationSec,
      );
      if (!mounted) return;
      setState(() {
        _downloaded = true;
        _downloading = false;
        _progress = 0;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(L.of(context).t('downloaded'))));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _progress = 0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('التحميل مكملش — اتأكد من النت وجرّب تاني'))),
      );
    }
  }

  Future<void> _removeDownload() async {
    await UserDataService.deleteDownload(widget.user.uid, widget.video.id);
    if (!mounted) return;
    setState(() => _downloaded = false);
  }

  Future<void> _sendComment() async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final String nm = await ChatService.myName();
      await CommentService.add(widget.video.id, widget.user.uid, widget.user.email, text,
          name: nm, videoTitle: widget.video.title);
      _commentCtrl.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(L.of(context).t('server_error'))));
      }
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    final v = widget.video;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(v.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: EdgeInsets.only(bottom: 24 + MediaQuery.of(context).padding.bottom),
        children: [
          _player(t),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(v.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  '${compactNumber(v.views)} ${t.t('views')} • ${timeAgo(v.createdAt)}',
                  style: const TextStyle(fontSize: 11.5, color: C.muted),
                ),
                if (v.description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(v.description, style: const TextStyle(fontSize: 13, height: 1.7, color: C.text)),
                ],
                const SizedBox(height: 12),
                _actions(t),
                const Divider(height: 28, color: C.line),
                Text(t.t('comments'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                _commentInput(t),
                const SizedBox(height: 10),
                _commentList(t),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _player(L t) {
    if (_locked) {
      // معاينة ٥ ثواني بدل البلور الكامل — والقفل بيرجع بعد المقطع.
      if (widget.video.previewUrl.isNotEmpty) {
        return LockedPreview(
          url: widget.video.previewUrl,
          thumb: widget.video.thumb,
          onSubscribe: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => SubscribeScreen(user: widget.user)),
          ),
        );
      }
      return Container(
        height: 220,
        color: C.card,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const LockBox(),
            const SizedBox(height: 10),
            Text(t.t('subscribers_only'), style: const TextStyle(fontSize: 13, color: C.muted)),
            const SizedBox(height: 12),
            SizedBox(
              width: 200,
              child: PrimaryButton(
                label: t.t('open_with_sub'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => SubscribeScreen(user: widget.user)),
                ),
              ),
            ),
          ],
        ),
      );
    }
    if (_loading) {
      return SizedBox(
        height: 220,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const CircularProgressIndicator(color: C.orange),
              if (_slow) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  tr('النت بطيء شوية... بنحاول تاني'),
                  style: const TextStyle(color: C.muted, fontSize: 11.5),
                ),
              ],
            ],
          ),
        ),
      );
    }
    if (_error != null) {
      return Container(
        height: 220,
        color: C.card,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(t.t(_error!), textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
                if (_errDetail != null && _errDetail!.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    _errDetail!,
                    textAlign: TextAlign.center,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: C.muted, fontSize: 10.5),
                  ),
                ],
                const SizedBox(height: 10),
                GhostButton(
                  label: t.t('retry'),
                  onPressed: () {
                    setState(() {
                      _error = null;
                      _errDetail = null;
                      _loading = true;
                    });
                    _load();
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }
    final c = _controller;
    if (c == null) return const SizedBox(height: 220);
    return AspectRatio(
      aspectRatio: c.value.aspectRatio == 0 ? 9 / 16 : c.value.aspectRatio,
      child: Stack(
        alignment: Alignment.center,
        children: [
          VideoPlayer(c),
          GestureDetector(
            onTap: () {
              if (c.value.isPlaying) {
                c.pause();
              } else {
                c.play();
              }
            },
            child: AnimatedOpacity(
              opacity: c.value.isPlaying ? 0 : 1,
              duration: const Duration(milliseconds: 150),
              child: Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), shape: BoxShape.circle),
                child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 38),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: VideoProgressIndicator(c, allowScrubbing: true, colors: const VideoProgressColors(playedColor: C.orange)),
          ),
        ],
      ),
    );
  }

  /// مشاركة مباشرة: بنفتح شيت النظام فورًا، ولو فشل بنقول للمستخدم.
  Future<void> _shareNow() async {
    final String text = '$_shareText\n${DeepLinkService.linkFor(widget.video.id)}';
    final bool ok = await ShareService.shareSystem(text);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('مش قادر أفتح المشاركة — جرّب تاني'))),
      );
    }
  }

  /// نص الشير: عنوان الفيديو ووصفه المختصر.
  String get _shareText {
    final String title = widget.video.title.trim().isEmpty ? tr('فيديو على احتواء') : widget.video.title.trim();
    final String d = widget.video.description.trim();
    final String desc = d.isEmpty ? '' : '\n${d.length > 90 ? '${d.substring(0, 90)}…' : d}';
    return '$title$desc\nاحتواء';
  }

  Widget _actions(L t) {
    // المجاني بيتحمّل ويتشير، والمقفول مالوش تحميل ولا شير خالص.
    final bool canShare = widget.video.isFree;
    final bool canDownload = widget.video.isFree;
    if (_downloading && canDownload) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: LinearProgressIndicator(
                  value: _progress > 0 ? _progress : null,
                  minHeight: 6,
                  backgroundColor: C.line,
                  color: C.orange,
                ),
              ),
              const SizedBox(width: 10),
              TextButton(
                onPressed: () => setState(() => _cancelDownload = true),
                child: Text(tr('إلغاء'), style: const TextStyle(color: C.orange, fontSize: 12.5)),
              ),
            ],
          ),
        ],
      );
    }
    return Row(
      children: [
        _actionChip(
          icon: _liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          label: compactNumber(widget.video.likes + (_liked ? 1 : 0)),
          active: _liked,
          // الضغط على العدد بيفتح قايمة اللي عملوا لايك، والضغط على القلب بيعمل لايك
          onLabelTap: () => showLikesSheet(
            context,
            contentId: widget.video.id,
            title: widget.video.title,
            meUid: widget.user.uid,
          ),
          onTap: () async {
            final next = !_liked;
            setState(() => _liked = next);
            try {
              await ContentService.setLike(widget.video.id, widget.user.uid, next);
            } catch (_) {
              if (mounted) setState(() => _liked = !next);
            }
          },
        ),
        const SizedBox(width: 8),
        _actionChip(
          icon: _favorite ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
          label: _favorite ? t.t('saved') : t.t('save'),
          active: _favorite,
          onTap: () async {
            final next = !_favorite;
            setState(() => _favorite = next);
            try {
              await UserDataService.toggleFavorite(widget.user.uid, widget.video.id, next);
            } catch (_) {
              if (mounted) setState(() => _favorite = !next);
            }
          },
        ),
        if (canShare) ...<Widget>[
          const SizedBox(width: 8),
          _actionChip(
            icon: Icons.share_rounded,
            label: t.t('share'),
            active: false,
            // الضغط بيفتح شيت المشاركة بتاع النظام على طول (مضمون)،
            // والضغط المطوّل بيدي اختيار واتساب/فيسبوك مباشرة.
            onTap: () => _shareNow(),
            onLongPress: () => showShareSheet(
              context,
              _shareText,
              DeepLinkService.linkFor(widget.video.id),
            ),
          ),
        ],
        const SizedBox(width: 8),
        if (_downloaded)
          _actionChip(
            icon: Icons.save_alt_rounded,
            label: tr('حفظ في المعرض'),
            active: false,
            onTap: () async {
              final File f = await SaveService.videoFileFor(widget.video.id);
              final bool ok = await SaveService.saveVideoFile(f);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(ok ? tr('اتحفظ في معرض الفيديو') : tr('مقدرتش أحفظه — جرّب تاني'))),
              );
            },
          ),
        if (canDownload)
          _actionChip(
            icon: _downloaded ? Icons.download_done_rounded : Icons.download_rounded,
            label: _downloading
                ? '${(_progress * 100).round()}% — إلغاء'
                : (_downloaded ? t.t('downloaded') : t.t('download')),
            active: _downloaded,
            onTap: () {
              if (_downloading) {
                _cancelDownload = true;
              } else if (_downloaded) {
                _removeDownload();
              } else {
                _download();
              }
            },
          ),
      ],
    );
  }

  Widget _actionChip({
    required IconData icon,
    required String label,
    required bool active,
    VoidCallback? onTap,
    VoidCallback? onLabelTap,
    VoidCallback? onLongPress,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
          decoration: BoxDecoration(
            color: active ? C.orange.withValues(alpha: 0.14) : C.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: active ? C.orange.withValues(alpha: 0.5) : C.line),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: active ? C.orange : C.muted),
              const SizedBox(width: 5),
              Flexible(
                child: GestureDetector(
                  onTap: onLabelTap,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: active ? C.orange : C.muted, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _commentInput(L t) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _commentCtrl,
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: t.t('add_comment'),
              hintStyle: const TextStyle(color: C.muted, fontSize: 12.5),
              filled: true,
              fillColor: C.card,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
            onSubmitted: (_) => _sendComment(),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: _sendComment,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: C.orange, borderRadius: BorderRadius.circular(12)),
            child: _sending
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
          ),
        ),
      ],
    );
  }

  Widget _commentList(L t) {
    return StreamBuilder<List<CommentItem>>(
      stream: _commentsStream,
      builder: (BuildContext context, AsyncSnapshot<List<CommentItem>> snap) {
        final list = snap.data ?? const <CommentItem>[];
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text('${t.t('no_comments')} (${snap.error})',
                style: const TextStyle(fontSize: 10.5, color: C.muted)),
          );
        }
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator(color: C.orange)),
          );
        }
        if (list.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(t.t('no_comments'), style: const TextStyle(fontSize: 12, color: C.muted)),
          );
        }
        return Column(
          children: [
            for (final CommentItem c in list)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: C.line),
                ),
                child: GestureDetector(
                  onLongPress: () => showCommentActions(context, c),
                  child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: C.card2,
                      child: Text(
                        c.name.isEmpty ? '?' : c.name[0].toUpperCase(),
                        style: const TextStyle(fontSize: 12, color: C.orange, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  c.name,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                ),
                              ),
                              Text(timeAgo(c.createdAt), style: const TextStyle(fontSize: 10, color: C.muted)),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(c.text, style: const TextStyle(fontSize: 12.5, height: 1.6)),
                        ],
                      ),
                    ),
                    if (widget.user.isAdmin)
                      GestureDetector(
                        onTap: () => CommentService.delete(widget.video.id, c.id),
                        child: const Padding(
                          padding: EdgeInsets.only(right: 4),
                          child: Icon(Icons.close_rounded, size: 16, color: C.muted),
                        ),
                      ),
                  ],
                ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// معاينة ٥ ثواني لغير المشتركين: مقطع صغير من غير صوت، وبعد ٥ ثواني بيقف
/// ويظهر القفل وزرار الاشتراك. الفيديو الكامل لسه مقفول.
class LockedPreview extends StatefulWidget {
  final String url;
  final String thumb;
  final VoidCallback onSubscribe;
  const LockedPreview({super.key, required this.url, required this.thumb, required this.onSubscribe});

  @override
  State<LockedPreview> createState() => _LockedPreviewState();
}

class _LockedPreviewState extends State<LockedPreview> {
  VideoPlayerController? _c;
  Timer? _timer;
  bool _ended = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final VideoPlayerController c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
      _c = c;
      await c.setVolume(0);
      await c.initialize();
      if (!mounted) return;
      setState(() => _ready = true);
      await c.play();
      _timer = Timer(const Duration(seconds: 5), () async {
        try {
          await c.pause();
        } catch (_) {}
        if (mounted) setState(() => _ended = true);
      });
    } catch (_) {
      if (mounted) setState(() => _ended = true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final VideoPlayerController? c = _c;
    final double ratio = (_ready && c != null && c.value.aspectRatio > 0) ? c.value.aspectRatio : 9 / 16;
    return AspectRatio(
      aspectRatio: ratio,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (_ready && c != null)
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: c.value.size.width,
                height: c.value.size.height,
                child: VideoPlayer(c),
              ),
            )
          else
            Container(color: C.card),
          if (_ended)
            Container(
              color: Colors.black.withValues(alpha: 0.55),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const LockBox(),
                  const SizedBox(height: 10),
                  const Text('كمل المشاهدة بالاشتراك', style: TextStyle(fontSize: 13, color: C.muted)),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: 200,
                    child: PrimaryButton(label: 'اشترك وشوف كامل', onPressed: widget.onSubscribe),
                  ),
                ],
              ),
            )
          else if (_ready)
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('معاينة ٥ ثواني', style: TextStyle(fontSize: 11, color: Colors.white)),
              ),
            ),
        ],
      ),
    );
  }
}

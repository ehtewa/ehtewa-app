import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../models.dart';
import '../services/content_service.dart';
import '../theme.dart';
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
  bool _loading = true;
  bool _liked = false;
  bool _started = false;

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
  }

  Future<void> _load() async {
    try {
      final url = await ContentService.videoUrl(widget.video.id);
      if (url == null) {
        setState(() {
          _error = 'الفيديو مش متاح دلوقتي.';
          _loading = false;
        });
        return;
      }
      final c = VideoPlayerController.networkUrl(Uri.parse(url));
      await c.initialize();
      c.addListener(() {
        if (mounted) setState(() {});
      });
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _controller = c;
        _loading = false;
      });
      if (!_started) {
        _started = true;
        ContentService.bumpViews(widget.video.id);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'مش قادر يشغّل الفيديو. اتأكد من النت.';
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _toggleLike() async {
    final next = !_liked;
    setState(() => _liked = next);
    try {
      await ContentService.setLike(widget.video.id, widget.user.uid, next);
    } catch (_) {
      if (mounted) setState(() => _liked = !next);
    }
  }

  void _goSubscribe() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SubscribeScreen(user: widget.user)),
    );
  }

  Widget _player() {
    if (_locked) {
      return Container(
        color: C.card,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AppThumb(url: widget.video.thumb, seed: widget.video.id.hashCode),
            Container(color: Colors.black.withValues(alpha: 0.55)),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: C.card2,
                      border: Border.all(color: C.orange.withValues(alpha: 0.7)),
                    ),
                    child: const Icon(Icons.lock_outline, color: C.orange, size: 28),
                  ),
                  const SizedBox(height: 14),
                  const Text('محتوى للمشتركين', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: 200,
                    child: PrimaryButton(label: 'افتح بالاشتراك', onPressed: _goSubscribe),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    if (_loading) {
      return const ColoredBox(
        color: Colors.black,
        child: Center(child: CircularProgressIndicator(color: C.orange)),
      );
    }
    if (_error != null || _controller == null) {
      return ColoredBox(
        color: Colors.black,
        child: Center(
          child: Text(_error ?? 'حصلت مشكلة', style: const TextStyle(color: C.muted)),
        ),
      );
    }
    final c = _controller!;
    final pos = c.value.position;
    final dur = c.value.duration;
    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: c.value.aspectRatio == 0 ? 16 / 9 : c.value.aspectRatio,
              child: VideoPlayer(c),
            ),
          ),
          Positioned.fill(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  if (c.value.isPlaying) {
                    c.pause();
                  } else {
                    c.play();
                  }
                });
              },
              child: Center(
                child: c.value.isPlaying
                    ? const SizedBox.shrink()
                    : Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: C.orange,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: C.orange.withValues(alpha: 0.5), blurRadius: 26),
                          ],
                        ),
                        child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 38),
                      ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
              color: Colors.black.withValues(alpha: 0.45),
              child: Row(
                children: [
                  Text(
                    _fmt(pos),
                    style: const TextStyle(fontSize: 11, color: Colors.white),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderThemeData(
                        trackHeight: 3,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                        activeTrackColor: C.orange,
                        inactiveTrackColor: Colors.white24,
                        thumbColor: C.orange,
                      ),
                      child: Slider(
                        value: dur.inMilliseconds == 0
                            ? 0
                            : pos.inMilliseconds.clamp(0, dur.inMilliseconds).toDouble(),
                        max: dur.inMilliseconds.toDouble() == 0 ? 1 : dur.inMilliseconds.toDouble(),
                        onChanged: (double v) {
                          c.seekTo(Duration(milliseconds: v.toInt()));
                        },
                      ),
                    ),
                  ),
                  Text(_fmt(dur), style: const TextStyle(fontSize: 11, color: Colors.white)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.video;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Stack(
              children: [
                AspectRatio(aspectRatio: 16 / 10, child: _player()),
                Positioned(
                  top: 10,
                  left: 10,
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          v.title,
                          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, height: 1.4),
                        ),
                      ),
                      if (v.isNew) ...[
                        const SizedBox(width: 8),
                        const Badge3D(label: 'جديد'),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${compactNumber(v.views)} مشاهدة · ${timeAgo(v.createdAt)}',
                    style: const TextStyle(fontSize: 12, color: C.muted),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _action(
                        icon: _liked ? Icons.favorite : Icons.favorite_border,
                        label: compactNumber(v.likes + (_liked ? 0 : 0)),
                        color: _liked ? C.orange : C.text,
                        onTap: _toggleLike,
                      ),
                      const SizedBox(width: 8),
                      _action(
                        icon: Icons.bookmark_border_rounded,
                        label: 'حفظ',
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('الحفظ هيتضاف في التحديث الجاي.')),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      _action(
                        icon: Icons.share_outlined,
                        label: 'مشاركة',
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('المشاركة هتتضاف في التحديث الجاي.')),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      _action(
                        icon: Icons.chat_bubble_outline_rounded,
                        label: 'تعليقات',
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('التعليقات هتتضاف في التحديث الجاي.')),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (v.description.isNotEmpty) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: C.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: C.line),
                      ),
                      child: Text(
                        v.description,
                        style: const TextStyle(fontSize: 13, height: 1.7, color: C.text),
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                  if (_locked)
                    PrimaryButton(label: 'اشترك عشان تشوف الفيديو كامل', onPressed: _goSubscribe)
                  else
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: C.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: C.line),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.verified_rounded, color: C.orange, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              widget.user.isSubscriber
                                  ? 'اشتراكك شغال — باقي ${widget.user.daysLeft} يوم'
                                  : 'وصلت للفيديو كـ أدمن',
                              style: const TextStyle(fontSize: 12.5, color: C.muted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 26),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _action({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color color = C.text,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: C.line),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(fontSize: 10.5, color: color)),
            ],
          ),
        ),
      ),
    );
  }
}

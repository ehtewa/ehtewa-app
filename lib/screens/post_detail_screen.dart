import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/chat_media_service.dart';
import '../services/social_service.dart';
import '../theme.dart';
import '../widgets/social_ui.dart';

/// شاشة منشور كامل مع تعليقاته.
class PostDetailScreen extends StatefulWidget {
  final AppUser user;
  final PostItem post;
  const PostDetailScreen({super.key, required this.user, required this.post});

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  final TextEditingController _ctrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final String text = _ctrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await SocialService.addComment(widget.post.id, text);
      _ctrl.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('التعليق مبعتش — جرّب تاني.'))),
        );
      }
    }
    if (mounted) setState(() => _sending = false);
  }

  void _openMedia() {
    final PostItem p = widget.post;
    if (p.type == 'video' && p.mediaPath.isNotEmpty) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => PostVideoScreen(path: p.mediaPath)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(tr('المنشور'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      ),
      body: StreamBuilder<PostItem?>(
        stream: SocialService.postStream(widget.post.id),
        builder: (BuildContext context, AsyncSnapshot<PostItem?> snap) {
          final PostItem post = snap.data ?? widget.post;
          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 20),
            children: <Widget>[
              GestureDetector(
                onTap: _openMedia,
                child: PostCard(post: post, user: widget.user, onOpen: _openMedia),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.mode_comment_outlined, size: 16, color: C.orange),
                    const SizedBox(width: 6),
                    Text(t.t('comments'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              StreamBuilder<List<PostComment>>(
                stream: SocialService.comments(widget.post.id),
                builder: (BuildContext c, AsyncSnapshot<List<PostComment>> cs) {
                  final List<PostComment> list = cs.data ?? const <PostComment>[];
                  if (cs.connectionState == ConnectionState.waiting && !cs.hasData) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(child: CircularProgressIndicator(color: C.orange)),
                    );
                  }
                  if (list.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Center(
                        child: Text(t.t('no_comments'), style: const TextStyle(fontSize: 12, color: C.muted)),
                      ),
                    );
                  }
                  return Column(
                    children: <Widget>[
                      for (final PostComment cm in list)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: C.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: C.line),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              UserAvatar(avatarPath: '', name: cm.displayName, size: 30),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Flexible(
                                          child: Text(
                                            cm.displayName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(timeAgo(cm.createdAt),
                                            style: const TextStyle(fontSize: 10, color: C.muted)),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(cm.text, style: const TextStyle(fontSize: 12.5, height: 1.5)),
                                  ],
                                ),
                              ),
                              if (cm.uid == widget.user.uid || widget.user.isAdmin)
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => SocialService.deleteComment(widget.post.id, cm.id),
                                  icon: const Icon(Icons.close_rounded, size: 16, color: C.muted),
                                ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: const BoxDecoration(
            color: C.card,
            border: Border(top: BorderSide(color: C.line)),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: t.t('اكتب تعليق...'),
                    filled: true,
                    fillColor: C.card2,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: const BorderSide(color: C.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(22),
                      borderSide: const BorderSide(color: C.line),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox(
                        width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: C.orange))
                    : const Icon(Icons.send_rounded, color: C.orange),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// تشغيل فيديو منشور رفعه مستخدم.
class PostVideoScreen extends StatefulWidget {
  final String path;
  const PostVideoScreen({super.key, required this.path});

  @override
  State<PostVideoScreen> createState() => _PostVideoScreenState();
}

class _PostVideoScreenState extends State<PostVideoScreen> {
  VideoPlayerController? _c;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final String? url = await ChatMediaService.signedUrl(widget.path);
    if (url == null) {
      if (mounted) {
        setState(() {
          _error = 'video_error';
          _loading = false;
        });
      }
      return;
    }
    try {
      final VideoPlayerController c = VideoPlayerController.networkUrl(Uri.parse(url));
      await c.initialize();
      c.setLooping(true);
      await c.play();
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _c = c;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'video_error';
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, elevation: 0, iconTheme: const IconThemeData(color: Colors.white)),
      body: Center(
        child: _loading
            ? const CircularProgressIndicator(color: C.orange)
            : _error != null
                ? Text(tr('الفيديو مش راضي يفتح'), style: const TextStyle(color: Colors.white70))
                : AspectRatio(
                    aspectRatio: _c!.value.aspectRatio,
                    child: Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        VideoPlayer(_c!),
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _c!.value.isPlaying ? _c!.pause() : _c!.play();
                            });
                          },
                          child: Container(
                            color: Colors.transparent,
                            width: double.infinity,
                            height: double.infinity,
                          ),
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }
}

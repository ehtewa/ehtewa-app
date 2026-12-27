import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/chat_media_service.dart';
import '../services/social_service.dart';
import '../theme.dart';

/// صورة محفوظة في باكِت الشات — بترجع لينك موقّع قبل ما تتعرض.
class SignedImage extends StatefulWidget {
  final String path;
  final BoxFit fit;
  final int seed;
  final Widget? overlay;
  const SignedImage({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.seed = 0,
    this.overlay,
  });

  @override
  State<SignedImage> createState() => _SignedImageState();
}

class _SignedImageState extends State<SignedImage> {
  String? _url;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(SignedImage old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) {
      _url = null;
      _failed = false;
      _load();
    }
  }

  Future<void> _load() async {
    final String path = widget.path;
    if (path.isEmpty) return;
    final String? url = await ChatMediaService.signedUrl(path);
    if (!mounted) return;
    setState(() {
      _url = url;
      _failed = url == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final Widget fallback = Container(decoration: BoxDecoration(gradient: thumbGradient(widget.seed)));
    if (widget.path.isEmpty || _failed) return _stack(fallback);
    if (_url == null) {
      return _stack(
        Container(
          color: C.card2,
          child: const Center(
            child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: C.orange)),
          ),
        ),
      );
    }
    return _stack(CachedNetworkImage(
      imageUrl: _url!,
      fit: widget.fit,
      // الصور المصغّرة بتتفك بحد أقصى ٧٢٠ بكسل بدل الحجم الكامل — أخف على الذاكرة
      memCacheWidth: 720,
      placeholder: (BuildContext c, String u) => fallback,
      errorWidget: (BuildContext c, String u, Object e) => fallback,
    ));
  }

  Widget _stack(Widget child) {
    if (widget.overlay == null) return SizedBox.expand(child: child);
    return Stack(fit: StackFit.expand, children: <Widget>[child, widget.overlay!]);
  }
}

/// صورة بروفايل دائرية — أو الحرف الأول لو مفيش صورة.
class UserAvatar extends StatelessWidget {
  final String avatarPath;
  final String name;
  final double size;
  final VoidCallback? onTap;
  const UserAvatar({
    super.key,
    required this.avatarPath,
    required this.name,
    this.size = 40,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final String letter = name.trim().isEmpty ? '؟' : name.trim().substring(0, 1);
    final Widget content = avatarPath.isEmpty
        ? Container(
            color: C.card2,
            alignment: Alignment.center,
            child: Text(
              letter,
              style: TextStyle(fontSize: size * 0.4, fontWeight: FontWeight.w700, color: C.orange),
            ),
          )
        : SignedImage(path: avatarPath);
    final Widget avatar = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: C.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: content,
    );
    if (onTap == null) return avatar;
    return GestureDetector(onTap: onTap, child: avatar);
  }
}

/// كارت منشور في الفيد: صاحب المنشور، النص، الوسائط، واللايك والتعليقات.
class PostCard extends StatelessWidget {
  final PostItem post;
  final AppUser user;
  final VoidCallback onOpen;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onDeleted;
  final bool showHiddenBadge;

  const PostCard({
    super.key,
    required this.post,
    required this.user,
    required this.onOpen,
    this.onOpenProfile,
    this.onDeleted,
    this.showHiddenBadge = false,
  });

  bool get _mine => post.uid == user.uid;
  bool get _isContentVideo => post.videoId.isNotEmpty;
  bool get _isContentPhoto => post.photoId.isNotEmpty;

  Future<void> _confirmDelete(BuildContext context) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: C.card,
        title: Text(tr('حذف المنشور؟'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        content: Text(tr('المنشور هيتشال خالص.'), style: const TextStyle(fontSize: 12.5, color: C.muted)),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('إلغاء'))),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('حذف'), style: const TextStyle(color: C.orange)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await SocialService.deletePost(post.id);
      onDeleted?.call();
    } catch (_) {}
  }

  Future<void> _toggleHidden(BuildContext context) async {
    try {
      await SocialService.setPostHidden(post.id, !post.hidden);
    } catch (_) {}
  }

  void _openMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (_mine || user.isAdmin)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: C.orange),
                title: Text(tr('حذف المنشور')),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _confirmDelete(context);
                },
              ),
            if (user.isAdmin)
              ListTile(
                leading: Icon(post.isFree ? Icons.lock_rounded : Icons.lock_open_rounded, color: C.orange),
                title: Text(post.isFree ? tr('خلّيه للمشتركين') : tr('خلّيه مجاني للكل')),
                onTap: () {
                  Navigator.of(ctx).pop();
                  SocialService.setPostFree(post.id, !post.isFree).catchError((Object _) {});
                },
              ),
            if (user.isAdmin)
              ListTile(
                leading: Icon(post.hidden ? Icons.visibility_rounded : Icons.visibility_off_rounded, color: C.muted),
                title: Text(post.hidden ? tr('إظهار المنشور') : tr('حجب المنشور')),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _toggleHidden(context);
                },
              ),
            if (onOpenProfile != null)
              ListTile(
                leading: const Icon(Icons.person_outline_rounded, color: C.muted),
                title: Text(tr('صفحة صاحب المنشور')),
                onTap: () {
                  Navigator.of(ctx).pop();
                  onOpenProfile!.call();
                },
              ),
            ListTile(
              leading: const Icon(Icons.close_rounded, color: C.muted),
              title: Text(tr('إغلاق')),
              onTap: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _media() {
    if (!post.hasMedia) return const SizedBox.shrink();
    if (_isContentVideo || _isContentPhoto) {
      return GestureDetector(
        onTap: onOpen,
        child: AspectRatio(
          aspectRatio: 1,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              post.thumb.isEmpty
                  ? Container(decoration: BoxDecoration(gradient: thumbGradient(post.id.hashCode)))
                  : CachedNetworkImage(
                      imageUrl: post.thumb,
                      fit: BoxFit.cover,
                      placeholder: (BuildContext c, String u) =>
                          Container(decoration: BoxDecoration(gradient: thumbGradient(post.id.hashCode))),
                      errorWidget: (BuildContext c, String u, Object e) =>
                          Container(decoration: BoxDecoration(gradient: thumbGradient(post.id.hashCode))),
                    ),
              if (_isContentVideo)
                const Center(
                  child: Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 54),
                ),
            ],
          ),
        ),
      );
    }
    if (post.type == 'video') {
      return GestureDetector(
        onTap: onOpen,
        child: AspectRatio(
          aspectRatio: 1,
          child: post.mediaPath.isEmpty
              ? Container(
                  color: C.card2,
                  child: const Center(
                    child: Icon(Icons.play_circle_fill_rounded, color: C.orange, size: 56),
                  ),
                )
              : VideoPoster(path: post.mediaPath, seed: post.id.hashCode),
        ),
      );
    }
    return GestureDetector(
      onTap: onOpen,
      child: AspectRatio(
        aspectRatio: 1,
        child: post.thumb.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: post.thumb,
                fit: BoxFit.cover,
                placeholder: (BuildContext c, String u) =>
                    Container(decoration: BoxDecoration(gradient: thumbGradient(post.id.hashCode))),
                errorWidget: (BuildContext c, String u, Object e) =>
                    Container(decoration: BoxDecoration(gradient: thumbGradient(post.id.hashCode))),
              )
            : SignedImage(path: post.mediaPath, seed: post.id.hashCode),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: C.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 8),
            child: Row(
              children: <Widget>[
                UserAvatar(avatarPath: post.avatarPath, name: post.displayName, size: 38, onTap: onOpenProfile),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: onOpenProfile,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                post.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                              ),
                            ),
                            if (post.uid == kAdminUid) ...<Widget>[
                              const SizedBox(width: 4),
                              const Icon(Icons.verified_rounded, size: 14, color: C.orange),
                            ],
                          ],
                        ),
                        Text(
                          timeAgo(post.createdAt),
                          style: const TextStyle(fontSize: 10.5, color: C.muted),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: post.isFree
                        ? const Color(0xFF4BC26D).withValues(alpha: 0.15)
                        : C.muted.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        post.isFree ? Icons.lock_open_rounded : Icons.lock_rounded,
                        size: 11,
                        color: post.isFree ? const Color(0xFF4BC26D) : C.muted,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        post.isFree ? tr('مجاني') : tr('للمشتركين'),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: post.isFree ? const Color(0xFF4BC26D) : C.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (showHiddenBadge && post.hidden)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: C.orange.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(tr('محجوب'),
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: C.orange)),
                  ),
                IconButton(
                  onPressed: () => _openMenu(context),
                  icon: const Icon(Icons.more_horiz_rounded, color: C.muted, size: 20),
                ),
              ],
            ),
          ),
          _media(),
          _Actions(post: post, user: user, onOpen: onOpen),
          if (post.text.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Text(
                post.text,
                style: const TextStyle(fontSize: 13.5, height: 1.6),
              ),
            ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  final PostItem post;
  final AppUser user;
  final VoidCallback onOpen;
  const _Actions({required this.post, required this.user, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: Row(
        children: <Widget>[
          StreamBuilder<bool>(
            stream: SocialService.liked(post.id, user.uid),
            builder: (BuildContext context, AsyncSnapshot<bool> snap) {
              final bool liked = snap.data ?? false;
              return TextButton.icon(
                onPressed: () async {
                  try {
                    await SocialService.setLike(post.id, !liked);
                  } catch (_) {}
                },
                icon: Icon(
                  liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  size: 21,
                  color: liked ? C.orange : C.muted,
                ),
                label: Text(
                  '${post.likeCount < 0 ? 0 : post.likeCount}',
                  style: TextStyle(fontSize: 12, color: liked ? C.orange : C.muted),
                ),
              );
            },
          ),
          TextButton.icon(
            onPressed: onOpen,
            icon: const Icon(Icons.mode_comment_outlined, size: 19, color: C.muted),
            label: Text('${post.commentCount}', style: const TextStyle(fontSize: 12, color: C.muted)),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: onOpen,
            icon: const Icon(Icons.ios_share_rounded, size: 18, color: C.muted),
            label: Text(tr('مشاركة'), style: const TextStyle(fontSize: 12, color: C.muted)),
          ),
        ],
      ),
    );
  }
}

/// بوستر الفيديو: أول فريم من الفيديو نفسه بدل مربع فاضي.
class VideoPoster extends StatefulWidget {
  final String path;
  final int seed;
  const VideoPoster({super.key, required this.path, this.seed = 0});

  @override
  State<VideoPoster> createState() => _VideoPosterState();
}

class _VideoPosterState extends State<VideoPoster> {
  VideoPlayerController? _c;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.path.isEmpty) return;
    final String? url = await ChatMediaService.signedUrl(widget.path);
    if (url == null) return;
    try {
      final VideoPlayerController c = VideoPlayerController.networkUrl(Uri.parse(url));
      await c.initialize();
      await c.seekTo(Duration.zero);
      await c.pause();
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _c = c;
        _ready = true;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready || _c == null) {
      return Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Container(decoration: BoxDecoration(gradient: thumbGradient(widget.seed))),
          const Center(child: Icon(Icons.play_circle_fill_rounded, color: Colors.white70, size: 54)),
        ],
      );
    }
    final Size size = _c!.value.size;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        FittedBox(
          fit: BoxFit.cover,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: VideoPlayer(_c!),
          ),
        ),
        const Center(child: Icon(Icons.play_circle_fill_rounded, color: Colors.white70, size: 54)),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/content_service.dart';
import '../services/deep_link_service.dart';
import '../services/share_service.dart';
import '../services/storage_service.dart';
import '../theme.dart';
import '../widgets/comments_sheet.dart';
import '../services/comment_service.dart';
import '../services/photo_social.dart';
import '../services/save_service.dart';
import '../widgets/likes_sheet.dart';
import '../widgets/social_actions.dart';
import '../widgets/ui.dart';
import 'subscribe_screen.dart';

/// شاشة صورة واحدة — بتتفتح من لينك المشاركة أو من شبكة الصور.
class PhotoViewScreen extends StatefulWidget {
  final AppUser user;
  final PhotoItem? photo;
  final String? photoId;
  const PhotoViewScreen({super.key, required this.user, this.photo, this.photoId});

  @override
  State<PhotoViewScreen> createState() => _PhotoViewScreenState();
}

class _PhotoViewScreenState extends State<PhotoViewScreen> {
  late final Stream<List<CommentItem>> _commentsStream =
      CommentService.comments(widget.photo?.id ?? widget.photoId ?? '');
  PhotoItem? _photo;
  String? _url;
  bool _loading = true;
  bool _saving = false;

  bool get _locked {
    final PhotoItem? p = _photo;
    if (p == null) return false;
    return !p.isFree && !widget.user.isSubscriber && !widget.user.isAdmin;
  }

  @override
  void initState() {
    super.initState();
    _photo = widget.photo;
    _load();
  }

  Future<void> _load() async {
    PhotoItem? p = _photo;
    if (p == null && widget.photoId != null) {
      p = await ContentService.photoById(widget.photoId!);
    }
    if (p == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    String? url;
    if (!(!p.isFree && !widget.user.isSubscriber && !widget.user.isAdmin)) {
      try {
        if (p.storagePath.isNotEmpty) {
          url = await StorageService.signedPhotoUrl(p.storagePath);
        } else {
          url = await ContentService.photoUrl(p.id);
        }
      } catch (_) {
        url = null;
      }
    }
    if (!mounted) return;
    setState(() {
      _photo = p;
      _url = url;
      _loading = false;
    });
  }

  Widget _socialBar(PhotoItem p) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: <Widget>[
            StreamBuilder<bool>(
              stream: PhotoSocial.liked(p.id, widget.user.uid),
              builder: (BuildContext c, AsyncSnapshot<bool> snap) {
                final bool liked = snap.data ?? false;
                return StreamBuilder<int>(
                  stream: PhotoSocial.likeCount(p.id),
                  builder: (BuildContext c2, AsyncSnapshot<int> cnt) {
                    return TextButton.icon(
                      onPressed: () async {
                        try {
                          await PhotoSocial.setLike(p.id, widget.user.uid, !liked);
                        } catch (_) {}
                      },
                      icon: Icon(
                        liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        size: 20,
                        color: liked ? C.orange : C.muted,
                      ),
                      label: GestureDetector(
                        // الضغط على العدد بيفتح قايمة اللي عملوا لايك
                        onTap: () => showLikesSheet(
                          context,
                          contentId: p.id,
                          title: p.title,
                          meUid: widget.user.uid,
                        ),
                        child: Text(
                          (cnt.data ?? 0) > 0 ? '${cnt.data}' : tr('إعجاب'),
                          style: TextStyle(fontSize: 12.5, color: liked ? C.orange : C.muted),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
            StreamBuilder<List<CommentItem>>(
              stream: _commentsStream,
              builder: (BuildContext c, AsyncSnapshot<List<CommentItem>> snap) {
                final int n = (snap.data ?? const <CommentItem>[]).length;
                return TextButton.icon(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    backgroundColor: C.card,
                    isScrollControlled: true,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                    ),
                    builder: (_) => CommentsSheet(itemId: p.id, user: widget.user),
                  ),
                  icon: const Icon(Icons.mode_comment_outlined, size: 19, color: C.muted),
                  label: Text(
                    n > 0 ? '$n' : tr('تعليقات'),
                    style: const TextStyle(fontSize: 12.5, color: C.muted),
                  ),
                );
              },
            ),
            if (p.isFree)
            TextButton.icon(
              onPressed: _saving
                  ? null
                  : () async {
                      final String? url = _url;
                      if (url == null || url.isEmpty) return;
                      setState(() => _saving = true);
                      final bool ok = await SaveService.saveImageUrl(url);
                      if (!mounted) return;
                      setState(() => _saving = false);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(ok ? tr('اتحفظت في معرض الصور') : tr('مقدرتش أحفظها — جرّب تاني'))),
                      );
                    },
              icon: _saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: C.muted))
                  : const Icon(Icons.download_rounded, size: 19, color: C.muted),
              label: Text(tr('حفظ'), style: const TextStyle(fontSize: 12.5, color: C.muted)),
            ),
            if (p.isFree)
            TextButton.icon(
              onPressed: () => _shareNow(p),
              icon: const Icon(Icons.share_rounded, size: 19, color: C.muted),
              label: Text(tr('مشاركة'), style: const TextStyle(fontSize: 12.5, color: C.muted)),
            ),

          ],
        ),
      ),
    );
  }

  /// مشاركة مباشرة بشيت النظام — مفيش أي خطوة وسيطة ممكن تسكت.
  Future<void> _shareNow(PhotoItem p) async {
    final String text = '${_shareText(p)}\n${DeepLinkService.photoLinkFor(p.id)}';
    final bool ok = await ShareService.shareSystem(text);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('مش قادر أفتح المشاركة — جرّب تاني'))),
      );
    }
  }

  /// نص الشير: عنوان الصورة (أو وصف قصير) وتاريخها — مش رسالة عامة.
  String _shareText(PhotoItem p) {
    final String title = p.title.trim();
    final String base = title.isNotEmpty ? title : tr('صورة من احتواء');
    final DateTime? d = p.createdAt;
    if (d == null) return base;
    final String date = '${d.day}/${d.month}/${d.year}';
    return '$base\n$date · احتواء';
  }

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    final PhotoItem? p = _photo;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: (p != null && p.title.trim().isNotEmpty)
            ? Text(
                p.title.trim(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              )
            : null,
        actions: [
          // المشاركة للمحتوى المجاني بس — المقفول مالوش شير خالص.
          if (p != null && p.isFree)
            IconButton(
              icon: const Icon(Icons.share_rounded, size: 20),
              onPressed: () => _shareNow(p),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: C.orange))
          : p == null
              ? Center(child: Text(t.t('video_missing')))
              : Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: _locked
                            ? Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (p.thumb.isNotEmpty)
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(18),
                                      child: Image.network(p.thumb, height: 320, fit: BoxFit.cover),
                                    ),
                                  const SizedBox(height: 18),
                                  const LockBox(),
                                  const SizedBox(height: 12),
                                  Text(t.t('subscribers_only'), style: const TextStyle(color: C.muted)),
                                  const SizedBox(height: 14),
                                  SizedBox(
                                    width: 220,
                                    child: PrimaryButton(
                                      label: t.t('open_with_sub'),
                                      onPressed: () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => SubscribeScreen(user: widget.user),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : InteractiveViewer(
                                child: _url == null
                                    ? Text(t.t('video_missing'))
                                    : Image.network(_url!, fit: BoxFit.contain),
                              ),
                      ),
                    ),
                    if (!_locked && p.title.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                        child: Text(
                          p.title.trim(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: C.text),
                        ),
                      ),
                    if (!_locked) _socialBar(p),
                  ],
                ),
    );
  }
}

import '../l10n.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../services/deep_link_service.dart';
import '../services/storage_service.dart';
import '../services/chat_service.dart';
import '../services/content_service.dart';
import '../theme.dart';

class LogoMark extends StatelessWidget {
  final double size;
  const LogoMark({super.key, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: C.card2,
        shape: BoxShape.circle,
        border: Border.all(color: C.line),
      ),
      child: Icon(Icons.favorite, color: C.orange, size: size * 0.55),
    );
  }
}

class HeartPlayLogo extends StatelessWidget {
  final double size;
  const HeartPlayLogo({super.key, this.size = 96});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.favorite, color: C.orange, size: size),
          Padding(
            padding: EdgeInsets.only(left: size * 0.06),
            child: Icon(Icons.play_arrow_rounded, color: C.bg, size: size * 0.42),
          ),
        ],
      ),
    );
  }
}

class AppField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final int maxLines;
  const AppField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.obscure = false,
    this.keyboardType,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: C.muted, fontSize: 13, fontWeight: FontWeight.w600)),
        SizedBox(height: 8),
        TextField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboardType,
          maxLines: maxLines,
          style: TextStyle(color: C.text, fontSize: 15),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: C.muted),
            filled: true,
            fillColor: C.card,
            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: C.line)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: C.line)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: C.orange)),
          ),
        ),
      ],
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  const PrimaryButton({super.key, required this.label, this.onPressed, this.loading = false, this.icon});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: C.orange,
          foregroundColor: Colors.white,
          disabledBackgroundColor: C.orange.withValues(alpha: 0.5),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: loading
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[Icon(icon, size: 20), SizedBox(width: 8)],
                  Text(label, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ],
              ),
      ),
    );
  }
}

class GhostButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  const GhostButton({super.key, required this.label, this.onPressed, this.icon});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: C.text,
          side: BorderSide(color: C.line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 18, color: C.muted), SizedBox(width: 8)],
            Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  const SectionHeader({super.key, required this.title, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          Spacer(),
          if (actionLabel != null)
            GestureDetector(
              onTap: onAction,
              child: Text(actionLabel!, style: TextStyle(color: C.orange, fontSize: 13, fontWeight: FontWeight.w600)),
            ),
        ],
      ),
    );
  }
}

class Pill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  const Pill({super.key, required this.label, this.selected = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? C.orange : C.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? C.orange : C.line),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : C.muted,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class Badge3D extends StatelessWidget {
  final String label;
  final bool filled;
  const Badge3D({super.key, required this.label, this.filled = true});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: filled ? C.orange : C.bg.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(8),
        border: filled ? null : Border.all(color: C.line),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: filled ? Colors.white : C.muted,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class AppThumb extends StatelessWidget {
  final String url;
  final int seed;
  final BoxFit fit;
  const AppThumb({super.key, required this.url, this.seed = 0, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    final fallback = Container(decoration: BoxDecoration(gradient: thumbGradient(seed)));
    if (url.isEmpty) return fallback;
    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      placeholder: (BuildContext c, String u) => fallback,
      errorWidget: (BuildContext c, String u, Object e) => fallback,
    );
  }
}

class LockBox extends StatelessWidget {
  final bool compact;
  const LockBox({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55)),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: compact ? 36 : 52,
              height: compact ? 36 : 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: C.card2,
                border: Border.all(color: C.orange.withValues(alpha: 0.6)),
              ),
              child: Icon(Icons.lock_outline, color: C.orange, size: compact ? 18 : 24),
            ),
            if (!compact) ...[
              SizedBox(height: 12),
              Text(tr('محتوى للمشتركين'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ],
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  const EmptyState({super.key, required this.title, required this.subtitle, this.icon = Icons.movie_outlined});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: C.muted),
            SizedBox(height: 16),
            Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            SizedBox(height: 6),
            Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

class VideoTile extends StatelessWidget {
  final VideoItem video;
  final bool locked;
  final VoidCallback onTap;
  const VideoTile({super.key, required this.video, required this.locked, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 10,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClearThumb(video: video, unlocked: !locked),
                  if (locked)
                    LockBox(compact: true)
                  else
                    Center(
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black.withValues(alpha: 0.45),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 26),
                      ),
                    ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: locked
                        ? Badge3D(label: tr('مقفول'), filled: false)
                        : (video.isNew ? Badge3D(label: tr('جديد')) : SizedBox.shrink()),
                  ),
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(video.durationLabel, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: 8),
          Text(
            video.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 2),
          Text(
            '${compactNumber(video.views)} ${currentLang == 'ar' ? 'مشاهدة' : 'views'}',
            style: TextStyle(fontSize: 11, color: C.muted),
          ),
        ],
      ),
    );
  }
}

class VideoRow extends StatelessWidget {
  final VideoItem video;
  final bool locked;
  final VoidCallback onTap;
  const VideoRow({super.key, required this.video, required this.locked, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 120,
                height: 76,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClearThumb(video: video, unlocked: !locked),
                    if (locked) LockBox(compact: true),
                    Positioned(
                      bottom: 5,
                      right: 5,
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(video.durationLabel, style: TextStyle(fontSize: 10)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    video.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.4),
                  ),
                  SizedBox(height: 6),
                  Text(
                    '${compactNumber(video.views)} ${currentLang == 'ar' ? 'مشاهدة' : 'views'} · ${timeAgo(video.createdAt)}',
                    style: TextStyle(fontSize: 11, color: C.muted),
                  ),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                StreamBuilder<bool>(
                  stream: _safeUid().isEmpty
                      ? Stream<bool>.value(false)
                      : ContentService.liked(video.id, _safeUid()),
                  builder: (BuildContext context, AsyncSnapshot<bool> snap) {
                    final bool liked = snap.data ?? false;
                    return _MiniAction(
                      icon: liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      label: compactNumber((video.likes < 0 ? 0 : video.likes) + (liked ? 1 : 0)),
                      active: liked,
                      onTap: () async {
                        final String uid = _safeUid();
                        if (uid.isEmpty) return;
                        try {
                          await ContentService.setLike(video.id, uid, !liked);
                        } catch (_) {}
                      },
                    );
                  },
                ),
                _MiniAction(
                  icon: Icons.mode_comment_outlined,
                  label: compactNumber(video.commentCount),
                  onTap: onTap,
                ),
                if (video.isFree)
                  _MiniAction(
                    icon: Icons.share_rounded,
                    label: '',
                    onTap: () => SharePlus.instance.share(ShareParams(
                      text: '${video.title}\n${DeepLinkService.linkFor(video.id)}',
                    )),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}


/// صورة الفيديو: المغبشة للكل، والواضحة بس للي مفتوح له (مشترك/أدمن/مجاني).
class ClearThumb extends StatelessWidget {
  final VideoItem video;
  final bool unlocked;
  const ClearThumb({super.key, required this.video, required this.unlocked});

  @override
  Widget build(BuildContext context) {
    final String clearPath = video.thumbPath;
    if (!unlocked || clearPath.isEmpty) {
      return AppThumb(url: video.thumb, seed: video.id.hashCode);
    }
    return FutureBuilder<String?>(
      future: StorageService.signedObjectUrl(clearPath, 'thumbs_clear'),
      builder: (BuildContext context, AsyncSnapshot<String?> snap) {
        final String? url = snap.data;
        if (url == null || url.isEmpty) {
          return AppThumb(url: video.thumb, seed: video.id.hashCode);
        }
        return AppThumb(url: url, seed: video.id.hashCode);
      },
    );
  }
}


/// اسم المستخدم (مش الإيميل) — بيجيب الاسم من مستند المستخدم.
class UserName extends StatelessWidget {
  final String uid;
  final double fontSize;
  final FontWeight fontWeight;
  final Color? color;
  const UserName({
    super.key,
    required this.uid,
    this.fontSize = 13,
    this.fontWeight = FontWeight.w600,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: ChatService.nameForUid(uid),
      builder: (BuildContext c, AsyncSnapshot<String> snap) {
        return Text(
          snap.data ?? '...',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: fontSize, fontWeight: fontWeight, color: color),
        );
      },
    );
  }
}


/// زرار صغير للايك والتعليق والمشاركة على كروت المحتوى.
class _MiniAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _MiniAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color color = active ? C.orange : C.muted;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 18, color: color),
            if (label.isNotEmpty) ...<Widget>[
              const SizedBox(width: 3),
              Text(label, style: TextStyle(fontSize: 11, color: color)),
            ],
          ],
        ),
      ),
    );
  }
}


String _safeUid() {
  try {
    return FirebaseAuth.instance.currentUser?.uid ?? '';
  } catch (_) {
    return '';
  }
}

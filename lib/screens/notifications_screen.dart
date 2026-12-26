import 'package:flutter/material.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/content_service.dart';
import '../services/notification_service.dart';
import '../services/social_service.dart';
import '../theme.dart';
import 'photo_view_screen.dart';
import 'post_detail_screen.dart';
import 'video_detail_screen.dart';

/// شاشة الإشعارات: الأدمن بيشوف كل حاجة، والمستخدم بيشوف اللي تخصه.
class NotificationsScreen extends StatefulWidget {
  final AppUser user;
  const NotificationsScreen({super.key, required this.user});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _opened = false;

  IconData _icon(String type) {
    switch (type) {
      case 'signup':
        return Icons.person_add_alt_1_rounded;
      case 'comment':
        return Icons.mode_comment_outlined;
      case 'like':
        return Icons.favorite_rounded;
      case 'subscribe':
        return Icons.workspace_premium_rounded;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  Color _color(String type) {
    switch (type) {
      case 'like':
        return const Color(0xFFFF4B6B);
      case 'subscribe':
        return const Color(0xFFFFC24B);
      case 'signup':
        return const Color(0xFF4BC2FF);
      default:
        return C.orange;
    }
  }

  Future<void> _open(AppNotification n) async {
    await NotificationService.markRead(n.id);
    if (!mounted || !n.hasTarget) return;
    if (n.targetType == 'video') {
      final VideoItem? v = await ContentService.videoById(n.targetId);
      if (!mounted) return;
      if (v == null) {
        _snack(tr('المحتوى ده مش موجود'));
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => VideoDetailScreen(user: widget.user, video: v),
        ),
      );
    } else if (n.targetType == 'post') {
      final PostItem? p = await SocialService.postById(n.targetId);
      if (!mounted) return;
      if (p == null) {
        _snack(tr('المحتوى ده مش موجود'));
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PostDetailScreen(user: widget.user, post: p),
        ),
      );
    } else if (n.targetType == 'photo') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PhotoViewScreen(user: widget.user, photoId: n.targetId),
        ),
      );
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(tr('الإشعارات'), style: const TextStyle(fontWeight: FontWeight.w700)),
        iconTheme: const IconThemeData(color: C.text),
      ),
      body: StreamBuilder<List<AppNotification>>(
        stream: NotificationService.stream(isAdmin: widget.user.isAdmin),
        builder: (BuildContext context, AsyncSnapshot<List<AppNotification>> snap) {
          if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
            return const Center(child: CircularProgressIndicator(color: C.orange));
          }
          final List<AppNotification> list = snap.data ?? const <AppNotification>[];
          if (!_opened && list.isNotEmpty) {
            _opened = true;
            final List<String> unread = list
                .where((AppNotification n) => !n.read && widget.user.isAdmin)
                .map((AppNotification n) => n.id)
                .toList();
            if (unread.isNotEmpty) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                NotificationService.markAllRead(unread);
              });
            }
          }
          if (list.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.notifications_off_outlined, size: 44, color: C.muted),
                  const SizedBox(height: 10),
                  Text(tr('مفيش إشعارات لسه'), style: const TextStyle(color: C.muted)),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (BuildContext context, int i) {
              final AppNotification n = list[i];
              return GestureDetector(
                onTap: () => _open(n),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: n.read ? C.card : C.card2,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: n.read ? C.line : C.orange.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: _color(n.type).withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(_icon(n.type), color: _color(n.type), size: 19),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              n.fromName.isEmpty ? tr('مستخدم') : n.fromName,
                              style: const TextStyle(
                                color: C.text,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(n.text, style: const TextStyle(color: C.text, fontSize: 13)),
                            if (n.targetTitle.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 3),
                              Text(
                                n.targetTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: C.muted, fontSize: 11.5),
                              ),
                            ],
                            const SizedBox(height: 4),
                            Text(
                              timeAgo(n.createdAt),
                              style: const TextStyle(color: C.muted, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      if (!n.read)
                        Container(
                          margin: const EdgeInsets.only(right: 4),
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(color: C.orange, shape: BoxShape.circle),
                        ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

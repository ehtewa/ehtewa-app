import 'package:flutter/material.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/social_service.dart';
import '../theme.dart';
import '../widgets/social_ui.dart';
import '../widgets/ui.dart';

/// تاب «المنشورات» في لوحة الأدمن: حجب أو حذف أي منشور في التطبيق.
class AdminPostsTab extends StatelessWidget {
  const AdminPostsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return StreamBuilder<List<PostItem>>(
      stream: SocialService.allPosts(),
      builder: (BuildContext context, AsyncSnapshot<List<PostItem>> snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator(color: C.orange));
        }
        if (snap.hasError) {
          return EmptyState(
            title: tr('مش قادر يجيب المنشورات'),
            subtitle: '${snap.error}',
            icon: Icons.dynamic_feed_outlined,
          );
        }
        final List<PostItem> posts = snap.data ?? const <PostItem>[];
        if (posts.isEmpty) {
          return EmptyState(
            title: t.t('مفيش منشورات'),
            subtitle: t.t('feed_empty_sub'),
            icon: Icons.dynamic_feed_outlined,
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          itemCount: posts.length,
          itemBuilder: (BuildContext c, int i) {
            final PostItem p = posts[i];
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: C.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.hidden ? C.orange.withValues(alpha: 0.5) : C.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      UserAvatar(avatarPath: p.avatarPath, name: p.displayName, size: 32),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(p.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                            Text(
                              '${timeAgo(p.createdAt)} · ${p.type}',
                              style: const TextStyle(fontSize: 10.5, color: C.muted),
                            ),
                          ],
                        ),
                      ),
                      if (p.hidden)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: C.orange.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(tr('محجوب'),
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: C.orange)),
                        ),
                    ],
                  ),
                  if (p.text.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      p.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, height: 1.5),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Text('♥ ${p.likeCount}', style: const TextStyle(fontSize: 11, color: C.muted)),
                      const SizedBox(width: 12),
                      Text('💬 ${p.commentCount}', style: const TextStyle(fontSize: 11, color: C.muted)),
                      const Spacer(),
                      TextButton(
                        onPressed: () => SocialService.setPostHidden(p.id, !p.hidden),
                        child: Text(
                          p.hidden ? tr('إظهار') : tr('حجب'),
                          style: const TextStyle(fontSize: 12, color: C.orange),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final bool? ok = await showDialog<bool>(
                            context: context,
                            builder: (BuildContext ctx) => AlertDialog(
                              backgroundColor: C.card,
                              title: Text(t.t('حذف المنشور؟'), style: const TextStyle(fontSize: 15)),
                              content: Text(t.t('المنشور هيتشال خالص.'),
                                  style: const TextStyle(fontSize: 12.5, color: C.muted)),
                              actions: <Widget>[
                                TextButton(
                                    onPressed: () => Navigator.of(ctx).pop(false), child: Text(t.t('إلغاء'))),
                                TextButton(
                                  onPressed: () => Navigator.of(ctx).pop(true),
                                  child: Text(t.t('حذف'), style: const TextStyle(color: C.orange)),
                                ),
                              ],
                            ),
                          );
                          if (ok == true) {
                            await SocialService.deletePost(p.id);
                          }
                        },
                        child: Text(t.t('حذف'), style: const TextStyle(fontSize: 12, color: C.muted)),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

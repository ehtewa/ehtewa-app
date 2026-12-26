import 'package:flutter/material.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/content_service.dart';
import '../services/social_service.dart';
import '../theme.dart';
import '../widgets/social_ui.dart';
import '../widgets/ui.dart';
import 'photo_view_screen.dart';
import 'post_composer_screen.dart';
import 'post_detail_screen.dart';
import 'profile_screen.dart';
import 'video_detail_screen.dart';

/// الفيد الرئيسي — منشورات كل المشتركين، الأحدث الأول.
class FeedScreen extends StatefulWidget {
  final AppUser user;
  final ValueChanged<int> onOpenTab;
  const FeedScreen({super.key, required this.user, required this.onOpenTab});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  @override
  void initState() {
    super.initState();
    SocialService.ensureProfile();
  }

  Future<void> _compose() async {
    final bool? ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => PostComposerScreen(user: widget.user)),
    );
    if (ok == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('المنشور اتنشر'))),
      );
    }
  }

  void _openProfile(String uid) {
    if (uid == widget.user.uid) {
      widget.onOpenTab(4);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ProfileScreen(user: widget.user, uid: uid)),
    );
  }

  Future<void> _open(PostItem post) async {
    if (post.videoId.isNotEmpty) {
      final VideoItem? v = await ContentService.videoById(post.videoId);
      if (!mounted) return;
      if (v != null) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => VideoDetailScreen(user: widget.user, video: v)),
        );
        return;
      }
    }
    if (post.photoId.isNotEmpty) {
      final PhotoItem? p = await ContentService.photoById(post.photoId);
      if (!mounted) return;
      if (p != null) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => PhotoViewScreen(user: widget.user, photo: p)),
        );
        return;
      }
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PostDetailScreen(user: widget.user, post: post)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
          child: Row(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(tr('احتواء'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 5),
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(color: C.orange, shape: BoxShape.circle),
                  ),
                ],
              ),
              const Spacer(),
              IconButton(
                onPressed: _compose,
                icon: const Icon(Icons.add_box_outlined, color: C.orange, size: 26),
              ),
              IconButton(
                onPressed: () => widget.onOpenTab(3),
                icon: const Icon(Icons.chat_bubble_outline_rounded, color: C.text, size: 22),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<PostItem>>(
            stream: SocialService.feed(),
            builder: (BuildContext context, AsyncSnapshot<List<PostItem>> snap) {
              if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
                return const Center(child: CircularProgressIndicator(color: C.orange));
              }
              final List<PostItem> posts = snap.data ?? const <PostItem>[];
              if (posts.isEmpty) {
                return RefreshIndicator(
                  color: C.orange,
                  backgroundColor: C.card,
                  onRefresh: () async {},
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 30, 16, 30),
                    children: <Widget>[
                      EmptyState(
                        title: t.t('feed_empty'),
                        subtitle: t.t('feed_empty_sub'),
                        icon: Icons.dynamic_feed_outlined,
                      ),
                      const SizedBox(height: 14),
                      PrimaryButton(
                        label: t.t('feed_first'),
                        icon: Icons.add_rounded,
                        onPressed: _compose,
                      ),
                    ],
                  ),
                );
              }
              return RefreshIndicator(
                color: C.orange,
                backgroundColor: C.card,
                onRefresh: () async {},
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                  itemCount: posts.length,
                  itemBuilder: (BuildContext c, int i) {
                    final PostItem p = posts[i];
                    return PostCard(
                      post: p,
                      user: widget.user,
                      onOpen: () => _open(p),
                      onOpenProfile: () => _openProfile(p.uid),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

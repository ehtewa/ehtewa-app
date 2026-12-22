import 'package:flutter/material.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/content_service.dart';
import '../services/user_data_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'video_detail_screen.dart';

class FavoritesScreen extends StatelessWidget {
  final AppUser user;
  const FavoritesScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(t.t('favorites'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ),
      body: StreamBuilder<Set<String>>(
        stream: UserDataService.favoriteIds(user.uid).map((List<String> l) => l.toSet()),
        builder: (BuildContext context, AsyncSnapshot<Set<String>> favSnap) {
          final Set<String> ids = favSnap.data ?? const <String>{};
          if (favSnap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: C.orange));
          }
          if (ids.isEmpty) {
            return EmptyState(
              title: t.t('no_favorites'),
              subtitle: t.t('save'),
              icon: Icons.bookmark_border_rounded,
            );
          }
          return StreamBuilder<List<VideoItem>>(
            stream: ContentService.videos(),
            builder: (BuildContext context, AsyncSnapshot<List<VideoItem>> snap) {
              final list = (snap.data ?? const <VideoItem>[]).where((VideoItem v) => ids.contains(v.id)).toList();
              if (list.isEmpty) {
                return EmptyState(
                  title: t.t('no_favorites'),
                  subtitle: t.t('save'),
                  icon: Icons.bookmark_border_rounded,
                );
              }
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final VideoItem v in list)
                    VideoRow(
                      video: v,
                      locked: !v.isFree && !user.isSubscriber && !user.isAdmin,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => VideoDetailScreen(user: user, video: v)),
                      ),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

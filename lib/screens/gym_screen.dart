import 'package:flutter/material.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/content_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'subscribe_screen.dart';
import 'video_detail_screen.dart';

class GymScreen extends StatelessWidget {
  final AppUser user;
  const GymScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Row(
            children: [
              const Spacer(),
              Text(t.t('gym'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
        StreamBuilder<List<VideoItem>>(
          stream: ContentService.videos(category: 'gym'),
          builder: (BuildContext context, AsyncSnapshot<List<VideoItem>> snap) {
            final list = snap.data ?? const <VideoItem>[];
            if (snap.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator(color: C.orange)),
              );
            }
            if (list.isEmpty) {
              return EmptyState(
                title: t.t('no_gym'),
                subtitle: t.t('no_gym_sub'),
                icon: Icons.fitness_center_rounded,
              );
            }
            return Column(
              children: [
                for (final VideoItem v in list)
                  VideoRow(
                    video: v,
                    locked: !v.isFree && !user.isSubscriber && !user.isAdmin,
                    onTap: () {
                      final bool locked = !v.isFree && !user.isSubscriber && !user.isAdmin;
                      if (locked) {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => SubscribeScreen(user: user)),
                        );
                      } else {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => VideoDetailScreen(user: user, video: v),
                          ),
                        );
                      }
                    },
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

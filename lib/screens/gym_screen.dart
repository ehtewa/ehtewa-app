import 'package:flutter/material.dart';

import '../models.dart';
import '../services/content_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'subscribe_screen.dart';
import 'video_detail_screen.dart';

class GymScreen extends StatelessWidget {
  final AppUser user;
  const GymScreen({super.key, required this.user});

  static const _days = <List<String>>[
    ['اليوم ١', 'تسخين + جسم كامل', '١٥ دقيقة'],
    ['اليوم ٢', 'بطن + كارديو خفيف', '١٢ دقيقة'],
    ['اليوم ٣', 'راحة أو مشي', '٢٠ دقيقة'],
    ['اليوم ٤', 'أرجل + مؤخرة', '١٨ دقيقة'],
    ['اليوم ٥', 'ظهر + صدر', '١٦ دقيقة'],
    ['اليوم ٦', 'كارديو + إطالة', '١٤ دقيقة'],
    ['اليوم ٧', 'راحة كاملة', '—'],
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Row(
            children: [
              Spacer(),
              Text('الچيم', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(gradient: kGradient, borderRadius: BorderRadius.circular(20)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('برنامج ٧ أيام للمبتدئين', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
              const SizedBox(height: 6),
              Text(
                'كل يوم تمرين قصير تقدر تعمله في البيت، وفيديو شرح مع كل يوم.',
                style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.92), height: 1.6),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionHeader(title: 'الأيام'),
        for (final List<String> d in _days)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: C.line),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: C.card2,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Text(
                      d[0].split(' ').last,
                      style: const TextStyle(color: C.orange, fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d[1], style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(d[2], style: const TextStyle(fontSize: 11, color: C.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        const SectionHeader(title: 'فيديوهات الچيم'),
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
              return const EmptyState(
                title: 'مفيش فيديوهات چيم لسه',
                subtitle: 'هننزل تمارين قريب.',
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
                      final locked = !v.isFree && !user.isSubscriber && !user.isAdmin;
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

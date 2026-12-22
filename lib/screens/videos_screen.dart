import 'package:flutter/material.dart';

import '../models.dart';
import '../services/content_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'video_detail_screen.dart';

class VideosScreen extends StatefulWidget {
  final AppUser user;
  const VideosScreen({super.key, required this.user});

  @override
  State<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends State<VideosScreen> {
  int _filter = 0;

  static const _labels = ['الكل', 'مجاني', 'مشتركين', 'الأحدث'];

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<VideoItem>>(
      stream: ContentService.videos(),
      builder: (BuildContext context, AsyncSnapshot<List<VideoItem>> snap) {
        final all = snap.data ?? const <VideoItem>[];
        var list = <VideoItem>[...all];
        if (_filter == 1) list = list.where((VideoItem v) => v.isFree).toList();
        if (_filter == 2) list = list.where((VideoItem v) => !v.isFree).toList();
        if (_filter == 3) list = list.where((VideoItem v) => v.isNew).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('البحث هيتضاف في التحديث الجاي.')),
                      );
                    },
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: C.card,
                        shape: BoxShape.circle,
                        border: Border.all(color: C.line),
                      ),
                      child: const Icon(Icons.search_rounded, color: C.text, size: 20),
                    ),
                  ),
                  const Spacer(),
                  const Text('الفيديوهات', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _labels.length,
                separatorBuilder: (BuildContext c, int i) => const SizedBox(width: 8),
                itemBuilder: (BuildContext context, int i) => Pill(
                  label: _labels[i],
                  selected: _filter == i,
                  onTap: () => setState(() => _filter = i),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: snap.connectionState == ConnectionState.waiting
                  ? const Center(child: CircularProgressIndicator(color: C.orange))
                  : list.isEmpty
                      ? const EmptyState(title: 'مفيش فيديوهات هنا', subtitle: 'جرّب فلتر تاني أو استنى محتوى جديد.')
                      : ListView.builder(
                          padding: const EdgeInsets.only(bottom: 20),
                          itemCount: list.length,
                          itemBuilder: (BuildContext context, int i) {
                            final v = list[i];
                            return VideoRow(
                              video: v,
                              locked: !v.isFree && !widget.user.isSubscriber && !widget.user.isAdmin,
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => VideoDetailScreen(user: widget.user, video: v),
                                  ),
                                );
                              },
                            );
                          },
                        ),
            ),
          ],
        );
      },
    );
  }
}

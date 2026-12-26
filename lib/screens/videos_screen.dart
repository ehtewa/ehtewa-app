import '../l10n.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../services/content_service.dart';
import '../theme.dart';
import '../widgets/notify_bell.dart';
import '../widgets/ui.dart';
import 'stories_screen.dart';
import 'video_detail_screen.dart';

class VideosScreen extends StatefulWidget {
  final AppUser user;
  const VideosScreen({super.key, required this.user});

  @override
  State<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends State<VideosScreen> {
  int _filter = 0;
  int _section = 0; // 0 = فيديوهات، 1 = قصص تاريخية

  List<String> get _labels => [tr('الكل'), tr('مجاني'), tr('مشتركين'), tr('الأحدث')];

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<VideoItem>>(
      stream: ContentService.videos(),
      builder: (BuildContext context, AsyncSnapshot<List<VideoItem>> snap) {
        final all = snap.data ?? <VideoItem>[];
        var list = <VideoItem>[...all];
        if (_filter == 1) list = list.where((VideoItem v) => v.isFree).toList();
        if (_filter == 2) list = list.where((VideoItem v) => !v.isFree).toList();
        if (_filter == 3) list = list.where((VideoItem v) => v.isNew).toList();

        return Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                children: [
                  NotifyBell(user: widget.user),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(tr('البحث هيتضاف في التحديث الجاي.'))),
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
                      child: Icon(Icons.search_rounded, color: C.text, size: 20),
                    ),
                  ),
                  Spacer(),
                  Text(
                    _section == 0 ? tr('الفيديوهات') : tr('قصص تاريخية'),
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  Pill(
                    label: tr('فيديوهات'),
                    selected: _section == 0,
                    onTap: () => setState(() => _section = 0),
                  ),
                  SizedBox(width: 8),
                  Pill(
                    label: tr('قصص تاريخية'),
                    selected: _section == 1,
                    onTap: () => setState(() => _section = 1),
                  ),
                ],
              ),
            ),
            if (_section == 1)
              Expanded(child: StoriesList(user: widget.user))
            else ...[
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(horizontal: 16),
                itemCount: _labels.length,
                separatorBuilder: (BuildContext c, int i) => SizedBox(width: 8),
                itemBuilder: (BuildContext context, int i) => Pill(
                  label: _labels[i],
                  selected: _filter == i,
                  onTap: () => setState(() => _filter = i),
                ),
              ),
            ),
            SizedBox(height: 10),
            Expanded(
              child: snap.connectionState == ConnectionState.waiting
                  ? Center(child: CircularProgressIndicator(color: C.orange))
                  : list.isEmpty
                      ? EmptyState(title: tr('مفيش فيديوهات هنا'), subtitle: tr('جرّب فلتر تاني أو استنى محتوى جديد.'))
                      : ListView.builder(
                          padding: EdgeInsets.only(bottom: 20),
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
          ],
        );
      },
    );
  }
}

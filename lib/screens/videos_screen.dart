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
  bool _searchOpen = false;
  int _reload = 0;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<String> get _labels => [tr('الكل'), tr('مجاني'), tr('مشتركين'), tr('الأحدث')];

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<VideoItem>>(
      key: ValueKey<int>(_reload),
      stream: ContentService.videos(),
      builder: (BuildContext context, AsyncSnapshot<List<VideoItem>> snap) {
        // القصص التاريخية ليها تاب لوحدها، فمش بتتكرر هنا.
        final all = (snap.data ?? <VideoItem>[]).where((VideoItem v) => !v.isStory).toList();
        var list = <VideoItem>[...all];
        if (_filter == 1) list = list.where((VideoItem v) => v.isFree).toList();
        if (_filter == 2) list = list.where((VideoItem v) => !v.isFree).toList();
        if (_filter == 3) list = list.where((VideoItem v) => v.isNew).toList();
        final String q = _searchCtrl.text.trim();
        if (q.isNotEmpty) {
          list = list
              .where((VideoItem v) =>
                  v.title.toLowerCase().contains(q.toLowerCase()) ||
                  v.description.toLowerCase().contains(q.toLowerCase()))
              .toList();
        }

        return Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                children: [
                  NotifyBell(user: widget.user),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => setState(() {
                      _searchOpen = !_searchOpen;
                      if (!_searchOpen) _searchCtrl.clear();
                    }),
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
            if (_searchOpen)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: TextField(
                  controller: _searchCtrl,
                  autofocus: true,
                  textDirection: TextDirection.rtl,
                  onChanged: (String _) => setState(() {}),
                  style: const TextStyle(color: C.text, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: tr('دوّر على فيديو بالعنوان أو الوصف'),
                    hintStyle: const TextStyle(color: C.muted, fontSize: 13),
                    prefixIcon: const Icon(Icons.search_rounded, color: C.muted, size: 20),
                    filled: true,
                    fillColor: C.card,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: C.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: C.line),
                    ),
                  ),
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
              child: RefreshIndicator(
                color: C.orange,
                backgroundColor: C.card,
                onRefresh: () async {
                  setState(() => _reload++);
                  await Future<void>.delayed(const Duration(milliseconds: 500));
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 20),
                  children: <Widget>[
                    if (snap.connectionState == ConnectionState.waiting)
                      Padding(
                        padding: const EdgeInsets.only(top: 60),
                        child: Center(child: CircularProgressIndicator(color: C.orange)),
                      )
                    else if (list.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 40),
                        child: EmptyState(
                          title: q.isNotEmpty ? tr('مفيش نتائج للبحث ده') : tr('مفيش فيديوهات هنا'),
                          subtitle: q.isNotEmpty
                              ? tr('جرّب كلمة تانية أو شيل الفلتر.')
                              : tr('جرّب فلتر تاني أو استنى محتوى جديد.'),
                        ),
                      )
                    else
                      ...list.map((VideoItem v) => VideoRow(
                            video: v,
                            locked: !v.isFree && !widget.user.isSubscriber && !widget.user.isAdmin,
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => VideoDetailScreen(user: widget.user, video: v),
                                ),
                              );
                            },
                          )),
                  ],
                ),
              ),
            ),
            ],
          ],
        );
      },
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/content_service.dart';
import '../services/story_service.dart';
import '../theme.dart';
import '../widgets/notify_bell.dart';
import '../widgets/ui.dart';
import 'stories_screen.dart';
import 'video_detail_screen.dart';

/// تاب «قصص تاريخية» في الشريط السفلي: القصص اللي الأدمن رفعها من الموبايل
/// (زي الفيديوهات بالظبط، فليها لايكات وتعليقات ولينك شير)، ومعاها القصص
/// اللي متسجلة كلينك يوتيوب من الأول.
class StoriesTabScreen extends StatefulWidget {
  final AppUser user;
  const StoriesTabScreen({super.key, required this.user});

  @override
  State<StoriesTabScreen> createState() => _StoriesTabScreenState();
}

class _StoriesTabScreenState extends State<StoriesTabScreen> {
  StreamSubscription<List<VideoItem>>? _vidSub;
  StreamSubscription<List<StoryItem>>? _ytSub;
  List<VideoItem> _uploaded = const <VideoItem>[];
  List<StoryItem> _links = const <StoryItem>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _vidSub = ContentService.videos().listen((List<VideoItem> list) {
      if (!mounted) return;
      setState(() {
        _uploaded = list.where((VideoItem v) => v.isStory).toList();
        _loading = false;
      });
    }, onError: (Object _) {
      if (mounted) setState(() => _loading = false);
    });
    _ytSub = StoryService.stories().listen((List<StoryItem> list) {
      if (!mounted) return;
      setState(() {
        _links = list;
        _loading = false;
      });
    }, onError: (Object _) {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  void dispose() {
    _vidSub?.cancel();
    _ytSub?.cancel();
    super.dispose();
  }

  void _openVideo(VideoItem v) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoDetailScreen(user: widget.user, video: v),
      ),
    );
  }

  void _openLink(StoryItem s) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => StoryPlayerScreen(story: s)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int total = _uploaded.length + _links.length;
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Row(
            children: <Widget>[
              NotifyBell(user: widget.user),
              const SizedBox(width: 10),
              Text(
                tr('قصص تاريخية'),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: C.text),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading && total == 0
              ? const Center(child: CircularProgressIndicator(color: C.orange))
              : total == 0
                  ? EmptyState(
                      title: tr('مفيش قصص لسه'),
                      subtitle: tr('أول قصة تنزل هتظهر هنا.'),
                      icon: Icons.auto_stories_outlined,
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                      itemCount: total,
                      itemBuilder: (BuildContext c, int i) {
                        if (i < _uploaded.length) {
                          return _storyCard(
                            title: _uploaded[i].title,
                            subtitle: _uploaded[i].durationSec > 0
                                ? _uploaded[i].durationSec.toString() + ' ثانية'
                                : tr('قصة'),
                            thumb: _uploaded[i].thumb,
                            onTap: () => _openVideo(_uploaded[i]),
                          );
                        }
                        final StoryItem s = _links[i - _uploaded.length];
                        return _storyCard(
                          title: s.title,
                          subtitle: s.channel.isEmpty ? tr('يوتيوب') : s.channel,
                          onTap: () => _openLink(s),
                          thumbWidget: StoryThumb(story: s),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _storyCard({
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    String thumb = '',
    Widget? thumbWidget,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  thumbWidget ?? _thumb(thumb),
                  Container(color: Colors.black.withValues(alpha: 0.18)),
                  Center(
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white70),
                      ),
                      child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 30),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title.isEmpty ? tr('قصة من احتواء') : title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.5),
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle, style: const TextStyle(fontSize: 11, color: C.muted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _thumb(String url) {
    if (url.isEmpty) return Container(color: C.card2);
    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (BuildContext c, Object e, StackTrace? s) => Container(color: C.card2),
    );
  }
}

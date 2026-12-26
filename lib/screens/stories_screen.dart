import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/story_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';

/// صورة القصة: من اللينك المخزّن، ولو فشلت بترجع لصورة يوتيوب من الـid.
class StoryThumb extends StatelessWidget {
  final StoryItem story;
  final BoxFit fit;
  const StoryThumb({super.key, required this.story, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    final ui.Image? demo = StoryService.demoThumbs[story.videoId];
    if (demo != null) {
      return RawImage(image: demo, fit: fit);
    }
    final String primary = story.thumb.isNotEmpty ? story.thumb : StoryService.thumbFallback(story.videoId);
    return CachedNetworkImage(
      imageUrl: primary,
      fit: fit,
      placeholder: (BuildContext c, String u) => Container(color: C.card2),
      errorWidget: (BuildContext c, String u, Object e) => CachedNetworkImage(
        imageUrl: StoryService.thumbFallback(story.videoId),
        fit: fit,
        placeholder: (BuildContext c2, String u2) => Container(color: C.card2),
        errorWidget: (BuildContext c2, String u2, Object e2) => _fallback(),
      ),
    );
  }

  Widget _fallback() {
    return Container(
      decoration: BoxDecoration(gradient: thumbGradient(story.id.hashCode)),
      child: const Center(child: Icon(Icons.movie_outlined, color: Colors.white54, size: 20)),
    );
  }
}

/// قائمة «قصص تاريخية» — بتتعرض جوه تاب الفيديوهات.
class StoriesList extends StatelessWidget {
  final AppUser user;
  const StoriesList({super.key, required this.user});

  void _open(BuildContext context, StoryItem s) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => StoryPlayerScreen(story: s)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<StoryItem>>(
      stream: StoryService.stories(),
      builder: (BuildContext context, AsyncSnapshot<List<StoryItem>> snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator(color: C.orange));
        }
        if (snap.hasError) {
          return EmptyState(
            title: tr('مش قادر يجيب القصص'),
            subtitle: '${snap.error}',
            icon: Icons.menu_book_outlined,
          );
        }
        final List<StoryItem> list = snap.data ?? const <StoryItem>[];
        if (list.isEmpty) {
          return EmptyState(
            title: tr('مفيش قصص لسه'),
            subtitle: tr('أول قصة تنزل هتظهر هنا.'),
            icon: Icons.menu_book_outlined,
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
          itemCount: list.length,
          itemBuilder: (BuildContext c, int i) {
            final StoryItem s = list[i];
            return GestureDetector(
              onTap: () => _open(context, s),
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
                          StoryThumb(story: s),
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
                            s.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.5),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            s.channel.isEmpty ? tr('يوتيوب') : s.channel,
                            style: const TextStyle(fontSize: 11, color: C.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// بلاير يوتيوب الرسمي (embed) جوّه التطبيق — المشاهدة بتتحسب في يوتيوب.
class StoryPlayerScreen extends StatefulWidget {
  final StoryItem story;
  const StoryPlayerScreen({super.key, required this.story});

  @override
  State<StoryPlayerScreen> createState() => _StoryPlayerScreenState();
}

class _StoryPlayerScreenState extends State<StoryPlayerScreen> {
  WebViewController? _web;

  @override
  void initState() {
    super.initState();
    final String id = widget.story.videoId;
    final String html = '''
<!DOCTYPE html>
<html>
  <head>
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <style>
      html, body { margin:0; padding:0; height:100%; background:#000; }
      .wrap { position:fixed; inset:0; }
      iframe { width:100%; height:100%; border:0; }
    </style>
  </head>
  <body>
    <div class="wrap">
      <iframe
        src="https://www.youtube.com/embed/$id?playsinline=1&rel=0&modestbranding=1"
        title="YouTube video player"
        allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share"
        allowfullscreen></iframe>
    </div>
  </body>
</html>
''';
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..loadHtmlString(html, baseUrl: 'https://www.youtube.com');
  }

  @override
  Widget build(BuildContext context) {
    final WebViewController? web = _web;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          widget.story.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
      body: Column(
        children: <Widget>[
          AspectRatio(
            aspectRatio: 16 / 9,
            child: web == null
                ? const ColoredBox(color: Colors.black)
                : WebViewWidget(controller: web),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  widget.story.title,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.6),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.story.channel.isEmpty ? tr('يوتيوب') : widget.story.channel,
                  style: const TextStyle(fontSize: 11.5, color: C.muted),
                ),
                const SizedBox(height: 10),
                Text(
                  tr('المشاهدة بتتحسب في يوتيوب.'),
                  style: const TextStyle(fontSize: 11, color: C.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../l10n.dart';
import '../services/chat_media_service.dart';
import '../services/chat_service.dart';
import '../theme.dart';

/// بيعرض صورة أو فيديو من الشات — بيجيب لينك موقّع للمشاركين بس.
class ChatMediaView extends StatelessWidget {
  final ChatMsg msg;
  final String dmId;
  const ChatMediaView({super.key, required this.msg, this.dmId = ''});

  @override
  Widget build(BuildContext context) {
    if (msg.type == 'image') {
      return FutureBuilder<String?>(
        future: ChatMediaService.signedUrl(msg.mediaPath, dmId: dmId),
        builder: (BuildContext context, AsyncSnapshot<String?> snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 120,
              child: Center(child: CircularProgressIndicator(color: C.orange, strokeWidth: 2)),
            );
          }
          final String? url = snap.data;
          if (url == null) {
            return _box(tr('الصورة مش متاحة'));
          }
          return GestureDetector(
            onTap: () => _openFull(context, url),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(url, height: 180, fit: BoxFit.cover, cacheWidth: 720),
            ),
          );
        },
      );
    }

    if (msg.type == 'video') {
      return FutureBuilder<String?>(
        future: ChatMediaService.signedUrl(msg.mediaPath, dmId: dmId),
        builder: (BuildContext context, AsyncSnapshot<String?> snap) {
          final String? url = snap.data;
          return GestureDetector(
            onTap: url == null ? null : () => _openVideo(context, url),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(color: C.card2, borderRadius: BorderRadius.circular(10)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (snap.connectionState == ConnectionState.waiting)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(color: C.orange, strokeWidth: 2),
                    )
                  else
                    const Icon(Icons.play_circle_outline_rounded, size: 18, color: C.orange),
                  const SizedBox(width: 6),
                  Text(tr('فيديو'), style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          );
        },
      );
    }

    return const SizedBox.shrink();
  }

  Widget _box(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: C.card2, borderRadius: BorderRadius.circular(10)),
      child: Text(text, style: const TextStyle(fontSize: 11.5, color: C.muted)),
    );
  }

  void _openFull(BuildContext context, String url) {
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(10),
        child: InteractiveViewer(child: Image.network(url, fit: BoxFit.contain, cacheWidth: 1080)),
      ),
    );
  }

  void _openVideo(BuildContext context, String url) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _VideoDialog(url: url)),
    );
  }
}

class _VideoDialog extends StatefulWidget {
  final String url;
  const _VideoDialog({required this.url});

  @override
  State<_VideoDialog> createState() => _VideoDialogState();
}

class _VideoDialogState extends State<_VideoDialog> {
  VideoPlayerController? _c;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final VideoPlayerController c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    await c.initialize();
    if (!mounted) {
      await c.dispose();
      return;
    }
    setState(() => _c = c);
    await c.play();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, elevation: 0),
      body: Center(
        child: _c == null
            ? const CircularProgressIndicator(color: C.orange)
            : AspectRatio(
                aspectRatio: _c!.value.aspectRatio == 0 ? 9 / 16 : _c!.value.aspectRatio,
                child: VideoPlayer(_c!),
              ),
      ),
    );
  }
}

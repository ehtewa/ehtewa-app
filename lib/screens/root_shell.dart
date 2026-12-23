import 'package:flutter/material.dart';

import 'dart:async';

import '../l10n.dart';
import '../services/content_service.dart';
import '../services/deep_link_service.dart';
import '../models.dart';
import '../theme.dart';
import 'chat_screen.dart';
import 'gym_screen.dart';
import 'home_screen.dart';
import 'photo_view_screen.dart';
import 'photos_screen.dart';
import 'video_detail_screen.dart';
import 'videos_screen.dart';

class RootShell extends StatefulWidget {
  final AppUser user;
  const RootShell({super.key, required this.user});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;
  StreamSubscription<String>? _linkSub;
  StreamSubscription<String>? _photoLinkSub;

  @override
  void initState() {
    super.initState();
    _linkSub = DeepLinkService.ids.listen(_openFromLink);
    _photoLinkSub = DeepLinkService.photoIds.listen(_openPhotoFromLink);
    final String? pending = DeepLinkService.takePending();
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openFromLink(pending));
    }
    final String? pendingPhoto = DeepLinkService.takePendingPhoto();
    if (pendingPhoto != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openPhotoFromLink(pendingPhoto));
    }
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    _photoLinkSub?.cancel();
    super.dispose();
  }

  Future<void> _openPhotoFromLink(String id) async {
    final PhotoItem? photo = await ContentService.photoById(id);
    if (!mounted) return;
    if (photo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L.of(context).t('video_missing'))),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoViewScreen(user: widget.user, photo: photo),
      ),
    );
  }

  Future<void> _openFromLink(String id) async {
    final VideoItem? video = await ContentService.videoById(id);
    if (!mounted) return;
    if (video == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L.of(context).t('video_missing'))),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VideoDetailScreen(user: widget.user, video: video),
      ),
    );
  }

  void _go(int i) {
    setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      HomeScreen(user: widget.user, onOpenTab: _go),
      VideosScreen(user: widget.user),
      PhotosScreen(user: widget.user),
      GymScreen(user: widget.user),
      ChatScreen(user: widget.user),
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: _index, children: screens),
      ),
      bottomNavigationBar: _BottomBar(index: _index, onTap: _go),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const _BottomBar({required this.index, required this.onTap});

  static const _items = <List<Object>>[
    [Icons.home_rounded, 'home'],
    [Icons.play_circle_outline_rounded, 'videos'],
    [Icons.photo_library_outlined, 'photos'],
    [Icons.fitness_center_rounded, 'gym'],
    [Icons.chat_bubble_outline_rounded, 'chat'],
  ];

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return Container(
      decoration: const BoxDecoration(
        color: C.bg,
        border: Border(top: BorderSide(color: C.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List<Widget>.generate(_items.length, (int i) {
              final selected = i == index;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: SizedBox(
                  width: 64,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _items[i][0] as IconData,
                        color: selected ? C.orange : C.muted,
                        size: 24,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        t.t(_items[i][1] as String),
                        style: TextStyle(
                          color: selected ? C.orange : C.muted,
                          fontSize: 10.5,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

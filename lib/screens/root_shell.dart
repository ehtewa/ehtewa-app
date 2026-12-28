import 'package:flutter/material.dart';

import 'dart:async';

import '../l10n.dart';
import '../services/chat_service.dart';
import '../services/content_service.dart';
import '../services/net.dart';
import '../services/notify_service.dart';
import '../services/update_service.dart';
import '../services/deep_link_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/net_banner.dart';
import 'chat_screen.dart';
import 'feed_screen.dart';
import 'photo_view_screen.dart';
import 'photos_screen.dart';
import 'stories_tab_screen.dart';
import 'profile_screen.dart';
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
  int _pubUnread = 0;
  int _dmUnread = 0;
  StreamSubscription<int>? _pubSub;
  StreamSubscription<int>? _dmSub;
  StreamSubscription<String>? _linkSub;
  StreamSubscription<String>? _photoLinkSub;

  @override
  void initState() {
    super.initState();
    NotifyService.subscribeUser(widget.user.uid);
    UpdateService.startDailyCheck();
    _pubSub = ChatService.publicUnread().listen((int v) {
      if (mounted && v != _pubUnread) setState(() => _pubUnread = v);
    }, onError: (Object _) => NetStatus.markOffline());
    _dmSub = ChatService.dmUnreadTotal().listen((int v) {
      if (mounted && v != _dmUnread) setState(() => _dmUnread = v);
    }, onError: (Object _) => NetStatus.markOffline());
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
    _pubSub?.cancel();
    _dmSub?.cancel();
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
      FeedScreen(user: widget.user, onOpenTab: _go),
      StoriesTabScreen(user: widget.user),
      VideosScreen(user: widget.user),
      PhotosScreen(user: widget.user),
      ChatScreen(user: widget.user),
      ProfileScreen(user: widget.user),
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: NetBanner(child: IndexedStack(index: _index, children: screens)),
      ),
      bottomNavigationBar: BottomNavBar(
        index: _index,
        onTap: _go,
        unread: _pubUnread + _dmUnread,
      ),
    );
  }
}

/// الشريط السفلي — خمس تابات زي إنستجرام.
class BottomNavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  final int unread;
  const BottomNavBar({super.key, required this.index, required this.onTap, this.unread = 0});

  static const _items = <List<Object>>[
    [Icons.home_rounded, 'home'],
    [Icons.auto_stories_outlined, 'stories'],
    [Icons.play_circle_outline_rounded, 'videos'],
    [Icons.photo_library_outlined, 'photos'],
    [Icons.chat_bubble_outline_rounded, 'chat'],
    [Icons.person_outline_rounded, 'profile'],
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
              return Expanded(
                child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: SizedBox(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: <Widget>[
                          Icon(
                            _items[i][0] as IconData,
                            color: selected ? C.orange : C.muted,
                            size: 24,
                          ),
                          if (i == 4 && unread > 0)
                            Positioned(
                              top: -4,
                              right: -8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: C.orange,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Text(
                                  unread > 99 ? '99+' : '$unread',
                                  style: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        t.t(_items[i][1] as String),
                        style: TextStyle(
                          color: selected ? C.orange : C.muted,
                          fontSize: 9.5,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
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

import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import 'chat_screen.dart';
import 'gym_screen.dart';
import 'home_screen.dart';
import 'photos_screen.dart';
import 'videos_screen.dart';

class RootShell extends StatefulWidget {
  final AppUser user;
  const RootShell({super.key, required this.user});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _index = 0;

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
    [Icons.home_rounded, 'الرئيسية'],
    [Icons.play_circle_outline_rounded, 'فيديوهات'],
    [Icons.photo_library_outlined, 'صور'],
    [Icons.fitness_center_rounded, 'چيم'],
    [Icons.chat_bubble_outline_rounded, 'شات'],
  ];

  @override
  Widget build(BuildContext context) {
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
                        _items[i][1] as String,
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

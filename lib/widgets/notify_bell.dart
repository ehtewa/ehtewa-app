import 'package:flutter/material.dart';

import '../models.dart';
import '../services/notification_service.dart';
import '../theme.dart';
import '../screens/notifications_screen.dart';

/// جرس الإشعارات بعدّاد — بيفتح شاشة الإشعارات.
class NotifyBell extends StatelessWidget {
  final AppUser user;
  final double size;

  const NotifyBell({super.key, required this.user, this.size = 42});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int>(
      stream: NotificationService.unreadCount(isAdmin: user.isAdmin),
      builder: (BuildContext context, AsyncSnapshot<int> snap) {
        final int n = snap.data ?? 0;
        return GestureDetector(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => NotificationsScreen(user: user)),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: C.card,
                  shape: BoxShape.circle,
                  border: Border.all(color: C.line),
                ),
                child: Icon(Icons.notifications_none_rounded, color: C.text, size: size * 0.48),
              ),
              if (n > 0)
                Positioned(
                  top: -3,
                  left: -3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    constraints: const BoxConstraints(minWidth: 18),
                    decoration: BoxDecoration(
                      color: C.orange,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: C.bg, width: 1.5),
                    ),
                    child: Text(
                      n > 99 ? '99+' : '$n',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

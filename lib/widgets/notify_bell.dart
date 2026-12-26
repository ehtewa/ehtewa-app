import 'package:flutter/material.dart';

import '../l10n.dart';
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
          child: Container(
            height: size,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(size / 2),
              border: Border.all(color: n > 0 ? C.orange : C.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    Icon(Icons.notifications_none_rounded, color: C.text, size: size * 0.46),
                    if (n > 0)
                      Positioned(
                        top: -6,
                        left: -8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          constraints: const BoxConstraints(minWidth: 17),
                          decoration: BoxDecoration(
                            color: C.orange,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            n > 99 ? '99+' : '$n',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 8),
                Text(
                  tr('الإشعارات'),
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

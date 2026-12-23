import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// إشعارات Firebase: بنشترك في توبيك "new_content" وبنستقبل إشعار لما ينزل فيديو جديد.
class NotifyService {
  static const String topic = 'new_content';
  static final StreamController<String> _incoming = StreamController<String>.broadcast();

  static Stream<String> get incoming => _incoming.stream;
  static String? token;

  static Future<void> subscribeUser(String uid) async {
    try {
      await FirebaseMessaging.instance.subscribeToTopic('user_$uid');
    } catch (_) {}
  }

  static Future<void> init() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);
      token = await messaging.getToken();
      await messaging.subscribeToTopic(topic);
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        final title = message.notification?.title ?? message.data['title'] ?? '';
        if (title.isNotEmpty) _incoming.add(title);
      });
    } catch (e) {
      debugPrint('notify init failed: $e');
    }
  }
}

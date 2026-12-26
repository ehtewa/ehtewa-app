import 'dart:io';
import 'dart:typed_data';

import 'package:ehtewa/models.dart';
import 'package:ehtewa/screens/notifications_screen.dart';
import 'package:ehtewa/services/notification_service.dart';
import 'package:ehtewa/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, MethodCall, MethodChannel, rootBundle;
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFont(String family, List<String> assets) async {
  final FontLoader loader = FontLoader(family);
  for (final String a in assets) {
    loader.addFont(rootBundle.load(a));
  }
  await loader.load();
}

final AppUser _user = AppUser(
  uid: kAdminUid,
  email: 'ahmed@example.com',
  subscriptionEnd: null,
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => Directory.systemTemp.path,
    );
    await _loadFont('Cairo', <String>[
      'assets/fonts/Cairo-400.ttf',
      'assets/fonts/Cairo-600.ttf',
      'assets/fonts/Cairo-700.ttf',
    ]);
    final String root = Platform.environment['FLUTTER_ROOT'] ?? '/tmp/fl/flutter';
    final File f = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (f.existsSync()) {
      final FontLoader icons = FontLoader('MaterialIcons');
      icons.addFont(Future<ByteData>.value(ByteData.view(f.readAsBytesSync().buffer)));
      await icons.load();
    }
    NotificationService.demoMode = true;
    NotificationService.demoList = <AppNotification>[
      AppNotification(
        id: 'n1',
        toUid: '*',
        type: 'video',
        fromUid: kAdminUid,
        fromName: 'احتواء',
        text: 'فيديو جديد: 💃🕯',
        targetType: 'video',
        targetId: 'v1',
        targetTitle: '💃🕯',
        read: false,
        createdAt: DateTime.now().subtract(const Duration(minutes: 4)),
      ),
      AppNotification(
        id: 'n2',
        toUid: kAdminUid,
        type: 'comment',
        fromUid: 'u-tamer',
        fromName: 'tamer bahi',
        text: 'علّق على فيديو: الفيديوهات مش بتفتح فى ايه',
        targetType: 'video',
        targetId: 'v1',
        targetTitle: '💃🕯',
        read: false,
        createdAt: DateTime.now().subtract(const Duration(minutes: 26)),
      ),
      AppNotification(
        id: 'n3',
        toUid: kAdminUid,
        type: 'like',
        fromUid: 'u-sara',
        fromName: 'سارة',
        text: 'عمل لايك على منشورك',
        targetType: 'post',
        targetId: 'p1',
        targetTitle: 'تمرين الصبح',
        read: true,
        createdAt: DateTime.now().subtract(const Duration(hours: 3)),
      ),
      AppNotification(
        id: 'n4',
        toUid: kAdminUid,
        type: 'signup',
        fromUid: 'u-mona',
        fromName: 'منة',
        text: 'مستخدم جديد سجّل: mona@example.com',
        targetType: 'none',
        targetId: '',
        targetTitle: '',
        read: true,
        createdAt: DateTime.now().subtract(const Duration(hours: 9)),
      ),
    ];
  });

  testWidgets('notifications', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2160);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: appTheme(),
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: NotificationsScreen(user: _user),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/notifications.png'));
  });
}

import 'dart:io';
import 'dart:typed_data';

import 'package:ehtewa/models.dart';
import 'package:ehtewa/screens/home_screen.dart';
import 'package:ehtewa/services/content_service.dart';
import 'package:ehtewa/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() async {
    final FontLoader loader = FontLoader('Cairo');
    loader.addFont(rootBundle.load('assets/fonts/Cairo-400.ttf'));
    loader.addFont(rootBundle.load('assets/fonts/Cairo-600.ttf'));
    loader.addFont(rootBundle.load('assets/fonts/Cairo-700.ttf'));
    await loader.load();
    final String root = Platform.environment['FLUTTER_ROOT'] ?? '/tmp/flutter';
    final File f = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (f.existsSync()) {
      final FontLoader icons = FontLoader('MaterialIcons');
      icons.addFont(Future<ByteData>.value(ByteData.view(f.readAsBytesSync().buffer)));
      await icons.load();
    }
  });

  testWidgets('شيت الحساب: زرار الأدمن ظاهر فوق', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2100);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    ContentService.demoVideos = <VideoItem>[
      VideoItem(
        id: 'v1',
        title: 'فيديو تجريبي',
        description: '',
        durationSec: 120,
        isFree: true,
        thumb: '',
        views: 10,
        likes: 1,
        category: 'dance',
        isNew: true,
        createdAt: DateTime(2026, 12, 20),
      ),
    ];

    final AppUser admin = AppUser(
      uid: kAdminUid,
      email: 'admin@example.com',
      subscriptionEnd: DateTime.now().add(const Duration(days: 20)),
    );

    await tester.pumpWidget(MaterialApp(
      theme: appTheme(),
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: HomeScreen(user: admin, onOpenTab: (_) {})),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.byIcon(Icons.person_rounded).first);
    await tester.pumpAndSettle();

    expect(find.text('لوحة الأدمن'), findsOneWidget);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/account_sheet.png'));
  });
}

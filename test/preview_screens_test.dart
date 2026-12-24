import 'dart:io';
import 'dart:typed_data';

import 'package:ehtewa/models.dart';
import 'package:ehtewa/screens/auth_screen.dart';
import 'package:ehtewa/screens/home_screen.dart';
import 'package:ehtewa/screens/photos_screen.dart';
import 'package:ehtewa/screens/videos_screen.dart';
import 'package:ehtewa/services/content_service.dart';
import 'package:ehtewa/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFont(String family, List<String> assets) async {
  final FontLoader loader = FontLoader(family);
  for (final String a in assets) {
    loader.addFont(rootBundle.load(a));
  }
  await loader.load();
}

final AppUser _user = AppUser(
  uid: 'preview',
  email: 'ahmed@example.com',
  subscriptionEnd: DateTime.now().add(const Duration(days: 12)),
);

List<VideoItem> _videos() => <VideoItem>[
      VideoItem(
        id: 'v1',
        title: 'رقص شرقي — أساسيات للمبتدئين',
        description: 'حركات الأساس خطوة بخطوة',
        durationSec: 412,
        isFree: true,
        thumb: '',
        views: 3120,
        likes: 210,
        category: 'dance',
        isNew: true,
        createdAt: DateTime.now().subtract(const Duration(days: 4)),
      ),
      VideoItem(
        id: 'v2',
        title: 'كارديو سريع ٢٠ دقيقة',
        description: 'تمرين كامل في البيت',
        durationSec: 1210,
        isFree: false,
        thumb: '',
        views: 1870,
        likes: 145,
        category: 'gym',
        isNew: false,
        createdAt: DateTime.now().subtract(const Duration(days: 5)),
      ),
      VideoItem(
        id: 'v3',
        title: 'زومبا لشد البطن',
        description: '٪١٢ تمرين مركز',
        durationSec: 934,
        isFree: false,
        thumb: '',
        views: 2640,
        likes: 198,
        category: 'dance',
        isNew: false,
        createdAt: DateTime.now().subtract(const Duration(days: 6)),
      ),
      VideoItem(
        id: 'v4',
        title: 'إطالة بعد التمرين',
        description: '٨ دقايق تهدية للعضلات',
        durationSec: 496,
        isFree: true,
        thumb: '',
        views: 980,
        likes: 64,
        category: 'gym',
        isNew: false,
        createdAt: DateTime.now().subtract(const Duration(days: 7)),
      ),
      VideoItem(
        id: 'v5',
        title: 'رقص سلو — خطوات سهلة',
        description: 'خطوات بسيطة على مزيكا هادية',
        durationSec: 605,
        isFree: false,
        thumb: '',
        views: 1450,
        likes: 121,
        category: 'dance',
        isNew: true,
        createdAt: DateTime.now().subtract(const Duration(days: 8)),
      ),
      VideoItem(
        id: 'v6',
        title: 'تمارين مقاومة بدون أوزان',
        description: 'استخدم وزن جسمك',
        durationSec: 1105,
        isFree: false,
        thumb: '',
        views: 730,
        likes: 52,
        category: 'gym',
        isNew: false,
        createdAt: DateTime.now().subtract(const Duration(days: 9)),
      ),
    ];

List<PhotoItem> _photos() => <PhotoItem>[
      for (int i = 1; i <= 6; i++)
        PhotoItem(
          id: 'p$i',
          isFree: i <= 2,
          thumb: 'https://preview.invalid/$i.jpg',
          createdAt: DateTime(2026, 12, 20 - i),
        ),
    ];

void main() {
  setUpAll(() async {
    await _loadFont('Cairo', <String>[
      'assets/fonts/Cairo-400.ttf',
      'assets/fonts/Cairo-600.ttf',
      'assets/fonts/Cairo-700.ttf',
    ]);
    final String root = Platform.environment['FLUTTER_ROOT'] ?? '/tmp/flutter';
    final File f = File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (f.existsSync()) {
      final FontLoader icons = FontLoader('MaterialIcons');
      icons.addFont(Future<ByteData>.value(ByteData.view(f.readAsBytesSync().buffer)));
      await icons.load();
    }
    ContentService.demoVideos = _videos();
    ContentService.demoPhotos = _photos();
  });

  Future<void> shoot(WidgetTester tester, Widget child, String name) async {
    tester.view.physicalSize = const Size(1080, 2160);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: appTheme(),
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: child,
      ),
    ));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('home', (WidgetTester tester) async {
    await shoot(tester, Scaffold(body: HomeScreen(user: _user, onOpenTab: (_) {})), 'home');
  });

  testWidgets('videos', (WidgetTester tester) async {
    await shoot(tester, Scaffold(body: VideosScreen(user: _user)), 'videos');
  });

  testWidgets('auth', (WidgetTester tester) async {
    await shoot(tester, const AuthScreen(), 'auth');
  });

  testWidgets('home_free', (WidgetTester tester) async {
    final AppUser free = AppUser(uid: 'preview2', email: 'guest@example.com', subscriptionEnd: null);
    await shoot(tester, Scaffold(body: HomeScreen(user: free, onOpenTab: (_) {})), 'home_free');
  });

}

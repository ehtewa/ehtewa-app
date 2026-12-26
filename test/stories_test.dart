import 'dart:io';
import 'dart:typed_data';

import 'package:ehtewa/models.dart';
import 'package:ehtewa/screens/admin_stories_tab.dart';
import 'package:ehtewa/screens/stories_screen.dart';
import 'package:ehtewa/services/story_service.dart';
import 'package:ehtewa/theme.dart';
import 'package:flutter/material.dart';
import 'dart:ui' as ui;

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
  uid: 'preview',
  email: 'ahmed@example.com',
  subscriptionEnd: DateTime.now().add(const Duration(days: 12)),
);

List<StoryItem> _stories() => <StoryItem>[
      StoryItem(
        id: 's1',
        url: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        videoId: 'dQw4w9WgXcQ',
        title: 'الحشاشين — الطايفة اللي رعبت السلاطين',
        thumb: 'https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg',
        channel: 'حكايات من التاريخ',
        createdAt: DateTime.now().subtract(const Duration(hours: 3)),
      ),
      StoryItem(
        id: 's2',
        url: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
        videoId: 'jNQXAC9IVRw',
        title: 'مانسا موسى — أغنى رجل مشى على الأرض',
        thumb: 'https://i.ytimg.com/vi/jNQXAC9IVRw/hqdefault.jpg',
        channel: 'حكايات من التاريخ',
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
    ];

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
    StoryService.demoStories = _stories();
    for (final MapEntry<String, String> e in <String, String>{
      'dQw4w9WgXcQ': 'test/assets/yt1.jpg',
      'jNQXAC9IVRw': 'test/assets/yt2.jpg',
    }.entries) {
      final Uint8List bytes = File(e.value).readAsBytesSync();
      final ui.Image image = await decodeImageFromList(bytes);
      StoryService.demoThumbs[e.key] = image;
    }
  });

  group('youtubeId', () {
    test('accepts the usual youtube link shapes', () {
      expect(StoryService.youtubeId('https://www.youtube.com/watch?v=dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
      expect(StoryService.youtubeId('https://youtu.be/dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
      expect(StoryService.youtubeId('https://www.youtube.com/shorts/dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
      expect(StoryService.youtubeId('https://m.youtube.com/watch?v=dQw4w9WgXcQ&t=30s'), 'dQw4w9WgXcQ');
      expect(StoryService.youtubeId('youtube.com/watch?v=dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
      expect(StoryService.youtubeId('https://www.youtube.com/embed/dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
    });

    test('rejects anything that is not a youtube video link', () {
      expect(StoryService.youtubeId('https://www.instagram.com/reel/abc'), isNull);
      expect(StoryService.youtubeId('https://vimeo.com/12345'), isNull);
      expect(StoryService.youtubeId('https://www.youtube.com/@somchannel'), isNull);
      expect(StoryService.youtubeId('https://www.youtube.com/watch?v=short'), isNull);
      expect(StoryService.youtubeId(''), isNull);
      expect(StoryService.youtubeId('مش لينك'), isNull);
    });
  });

  Future<void> shoot(WidgetTester tester, Widget child, String name) async {
    tester.view.physicalSize = const Size(1080, 2160);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final Widget app = MaterialApp(
      theme: appTheme(),
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: child,
      ),
    );
    await tester.pumpWidget(app);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('stories list', (WidgetTester tester) async {
    await shoot(
      tester,
      Scaffold(
        appBar: AppBar(
          backgroundColor: C.bg,
          elevation: 0,
          title: const Text('قصص تاريخية', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ),
        body: StoriesList(user: _user),
      ),
      'stories_list',
    );
  });

  testWidgets('admin stories tab', (WidgetTester tester) async {
    await shoot(
      tester,
      Scaffold(
        appBar: AppBar(
          backgroundColor: C.bg,
          elevation: 0,
          title: const Text('لوحة الأدمن', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ),
        body: const AdminStoriesTab(),
      ),
      'stories_admin',
    );
  });
}

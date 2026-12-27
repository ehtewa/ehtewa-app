import 'dart:io';
import 'dart:typed_data';

import 'package:ehtewa/models.dart';
import 'package:ehtewa/theme.dart';
import 'package:ehtewa/widgets/ui.dart';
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

VideoItem _v({required bool free, required String id, required String title}) => VideoItem(
      id: id,
      title: title,
      description: '',
      durationSec: 18,
      isFree: free,
      thumb: 'https://preview.invalid/$id.jpg',
      views: 120,
      likes: 24,
      commentCount: 6,
      category: 'dance',
      isNew: true,
      createdAt: DateTime.now().subtract(const Duration(hours: 5)),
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
  });

  Future<void> shoot(WidgetTester tester, List<VideoItem> items, String name) async {
    tester.view.physicalSize = const Size(1080, 900);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: appTheme(),
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: C.bg,
          body: Column(
            children: <Widget>[
              for (final VideoItem v in items)
                VideoRow(video: v, locked: !v.isFree, onTap: () {}),
            ],
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('free vs locked video rows', (WidgetTester tester) async {
    await shoot(
      tester,
      <VideoItem>[
        _v(free: true, id: 'free1', title: 'فيديو مجاني — فيه تحميل وشير'),
        _v(free: false, id: 'paid1', title: 'فيديو للمشتركين — من غير تحميل ولا شير'),
      ],
      'video_access',
    );
  });
}

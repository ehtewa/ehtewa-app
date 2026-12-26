import 'dart:io';
import 'dart:typed_data';

import 'package:ehtewa/models.dart';
import 'package:ehtewa/screens/admin_posts_tab.dart';
import 'package:ehtewa/screens/feed_screen.dart';
import 'package:ehtewa/screens/post_composer_screen.dart';
import 'package:ehtewa/screens/post_detail_screen.dart';
import 'package:ehtewa/screens/profile_screen.dart';
import 'package:ehtewa/screens/root_shell.dart';
import 'package:ehtewa/screens/settings_screen.dart';
import 'package:ehtewa/services/social_service.dart';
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
  uid: 'preview',
  email: 'ahmed@example.com',
  subscriptionEnd: DateTime.now().add(const Duration(days: 12)),
);

List<PostItem> _posts() => <PostItem>[
      PostItem(
        id: 'post-demo-1',
        uid: kAdminUid,
        name: 'احتواء',
        text: 'رقص شرقي — أساسيات للمبتدئين. الفيديو كامل في تاب الفيديوهات.',
        type: 'video',
        thumb: 'https://preview.invalid/v1.jpg',
        videoId: 'v1',
        likeCount: 42,
        commentCount: 7,
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
      PostItem(
        id: 'post-demo-2',
        uid: 'u-sara',
        name: 'سارة',
        text: 'أول مرة أجرّب الرقصة دي، رأيكم؟',
        type: 'image',
        thumb: 'https://preview.invalid/p2.jpg',
        likeCount: 18,
        commentCount: 3,
        createdAt: DateTime.now().subtract(const Duration(hours: 6)),
      ),
      PostItem(
        id: 'post-demo-3',
        uid: 'u-mona',
        name: 'منة',
        text: 'مين جاهز لتمرين بكرة الصبح؟ أنا بدأت أظبط مواعيدي.',
        type: 'text',
        likeCount: 5,
        commentCount: 1,
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
      PostItem(
        id: 'post-demo-4',
        uid: 'u-nour',
        name: 'نور',
        text: 'فيديو من تمرين النهاردة',
        type: 'video',
        likeCount: 9,
        commentCount: 0,
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
    ];

List<PostComment> _comments() => <PostComment>[
      PostComment(
        id: 'c1',
        uid: 'u-sara',
        name: 'سارة',
        text: 'جامد جدًا ❤️',
        createdAt: DateTime.now().subtract(const Duration(hours: 1)),
      ),
      PostComment(
        id: 'c2',
        uid: 'u-mona',
        name: 'منة',
        text: 'استمري 👏',
        createdAt: DateTime.now().subtract(const Duration(minutes: 40)),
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
    SocialService.demoPosts = _posts();
    SocialService.demoComments = _comments();
    SocialService.demoFollowers = 128;
    SocialService.demoFollowing = 34;
    SocialService.demoProfile = UserProfile(
      uid: 'preview',
      name: 'أحمد جلال',
      bio: 'بحب الرقص والموسيقى. شاركنا شغلك هنا.',
    );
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
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('feed', (WidgetTester tester) async {
    await shoot(tester, Scaffold(body: FeedScreen(user: _user, onOpenTab: (_) {})), 'social_feed');
  });

  testWidgets('bottom bar', (WidgetTester tester) async {
    await shoot(
      tester,
      Scaffold(
        body: const SizedBox.shrink(),
        bottomNavigationBar: BottomNavBar(index: 0, onTap: (_) {}, unread: 3),
      ),
      'social_bottom_bar',
    );
  });

  testWidgets('profile mine', (WidgetTester tester) async {
    await shoot(tester, ProfileScreen(user: _user), 'social_profile');
  });

  testWidgets('profile other', (WidgetTester tester) async {
    await shoot(tester, ProfileScreen(user: _user, uid: 'u-sara'), 'social_profile_other');
  });

  testWidgets('composer', (WidgetTester tester) async {
    await shoot(tester, PostComposerScreen(user: _user), 'social_composer');
  });

  testWidgets('post detail', (WidgetTester tester) async {
    await shoot(
      tester,
      PostDetailScreen(user: _user, post: _posts().first),
      'social_post_detail',
    );
  });

  testWidgets('admin posts', (WidgetTester tester) async {
    await shoot(
      tester,
      Scaffold(
        appBar: AppBar(
          backgroundColor: C.bg,
          elevation: 0,
          title: const Text('لوحة الأدمن', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ),
        body: const AdminPostsTab(),
      ),
      'social_admin_posts',
    );
  });

  testWidgets('settings', (WidgetTester tester) async {
    await shoot(tester, SettingsScreen(user: _user), 'social_settings');
  });
}

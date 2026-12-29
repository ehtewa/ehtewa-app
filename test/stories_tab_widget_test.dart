import 'package:ehtewa/models.dart';
import 'package:ehtewa/screens/stories_tab_screen.dart';
import 'package:ehtewa/screens/video_detail_screen.dart';
import 'package:ehtewa/services/content_service.dart';
import 'package:ehtewa/services/story_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// فحص آلي لشاشة «قصص تاريخية»: بتترسم، وبتعرض القصص المرفوعة،
/// وبيفتح منها الفيديو.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'test-key',
          appId: '1:1:android:1',
          messagingSenderId: '1',
          projectId: 'ehtewa-test',
        ),
      );
    } catch (_) {}
  });

  testWidgets('شاشة القصص بتعرض القصة المرفوعة', (WidgetTester tester) async {
    ContentService.demoVideos = <VideoItem>[
      VideoItem.fromMap('story1', <String, dynamic>{
        'title': 'قصة صلاح الدين',
        'isStory': true,
        'isFree': true,
        'durationSec': 90,
        'thumb': '',
      }),
      VideoItem.fromMap('vid1', <String, dynamic>{'title': 'فيديو عادي', 'isFree': true}),
    ];
    StoryService.demoStories = <StoryItem>[];
    final AppUser user = AppUser(uid: 'u1', email: 'u@example.com', subscriptionEnd: null);

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: StoriesTabScreen(user: user))));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('قصص تاريخية'), findsOneWidget);
    expect(find.text('قصة صلاح الدين'), findsOneWidget);
    expect(find.text('فيديو عادي'), findsNothing);
  });

  testWidgets('معاينة الفيديو المقفول بتقفل بعد المقطع وبتعرض زرار الاشتراك', (WidgetTester tester) async {
    bool tapped = false;
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(0.5)),
        child: Scaffold(
        body: LockedPreview(
          url: 'https://ehtewa.github.io/ehtewa-app/previews/x.mp4',
          thumb: '',
          onSubscribe: () => tapped = true,
        ),
        ),
      ),
    ));
    // في بيئة الاختبار مفيش مشغل فيديو، فالمعاينة بتفشل بأمان وبتظهر شاشة القفل.
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('كمل المشاهدة بالاشتراك'), findsOneWidget);
    await tester.tap(find.text('اشترك وشوف كامل'));
    expect(tapped, isTrue);
  });
}

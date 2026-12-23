import 'package:ehtewa/screens/admin_screen.dart';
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
  });

  testWidgets('users tab preview', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2100);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final UsersData data = UsersData(
      total: 16,
      today: 0,
      subs: 1,
      recent: <UserRow>[
        UserRow(
            uid: 'u1',
            email: 'solygalal30@gmail.com',
            createdAt: DateTime(2026, 12, 22, 23, 6),
            subscriptionEnd: DateTime(2026, 12, 29, 19, 10)),
        UserRow(uid: 'u2', email: 'mfree105@gmail.com', createdAt: DateTime(2026, 12, 22, 22, 41)),
        UserRow(uid: 'u3', email: 'sub-1797959477@example.com', createdAt: DateTime(2026, 12, 22, 21, 55)),
        UserRow(uid: 'u4', email: 'non-1797959478@example.com', createdAt: DateTime(2026, 12, 22, 21, 55)),
        UserRow(uid: 'u5', email: 'test-1797957482@example.com', createdAt: DateTime(2026, 12, 22, 21, 30)),
        UserRow(uid: 'u6', email: 'probe-17154@example.com', createdAt: DateTime(2026, 12, 22, 20, 12)),
      ],
    );

    await tester.pumpWidget(MaterialApp(
      theme: appTheme(),
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: DefaultTabController(
          length: 8,
          child: Scaffold(
            appBar: AppBar(
              backgroundColor: C.bg,
              elevation: 0,
              title: const Text('لوحة الأدمن',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              bottom: const TabBar(
                isScrollable: true,
                labelColor: C.orange,
                unselectedLabelColor: C.muted,
                indicatorColor: C.orange,
                tabs: <Widget>[
                  Tab(text: 'المستخدمين'),
                  Tab(text: 'فيديوهات'),
                  Tab(text: 'صور'),
                  Tab(text: 'المدفوعات'),
                  Tab(text: 'الرسائل'),
                  Tab(text: 'أكواد الدعوة'),
                  Tab(text: 'البلاغات'),
                  Tab(text: 'إعدادات'),
                ],
              ),
            ),
            body: UsersTab(fetch: () async => data),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await expectLater(find.byType(Scaffold), matchesGoldenFile('goldens/users_tab.png'));
  });
}

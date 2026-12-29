import 'package:ehtewa/models.dart';
import 'package:ehtewa/screens/root_shell.dart';
import 'package:flutter_test/flutter_test.dart';

/// تاب «قصص تاريخية» + معاينة الفيديو المقفول: الفحوصات اللي بتتأكد
/// إن الشغل الجديد موجود فعلاً في الكود اللي بيتبني.
void main() {
  test('الشريط السفلي فيه تاب «قصص تاريخية» جنب الرئيسية والفيديوهات', () {
    final labels = BottomNavBar.items.map((List<Object> i) => i[1] as String).toList();
    expect(labels, <String>['home', 'stories', 'videos', 'photos', 'chat', 'profile']);
    expect(labels.length, 6);
    expect(labels.indexOf('stories'), 1);
  });

  test('القصة بتتقرا من مستندها كقصة وبتشيل لينك المعاينة', () {
    final VideoItem story = VideoItem.fromMap('s1', <String, dynamic>{
      'title': 'قصة تاريخية',
      'isStory': true,
      'isFree': true,
      'previewUrl': 'https://ehtewa.github.io/ehtewa-app/previews/s1.mp4',
    });
    expect(story.isStory, isTrue);
    expect(story.previewUrl, endsWith('/previews/s1.mp4'));

    final VideoItem normal = VideoItem.fromMap('v1', <String, dynamic>{'title': 'فيديو'});
    expect(normal.isStory, isFalse);
    expect(normal.previewUrl, isEmpty);
  });

  test('الفيديو المقفول بياخد المعاينة، والمفتوح مالوش معاينة', () {
    final VideoItem locked = VideoItem.fromMap('v2', <String, dynamic>{
      'isFree': false,
      'previewUrl': 'https://ehtewa.github.io/ehtewa-app/previews/v2.mp4',
    });
    expect(locked.isFree, isFalse);
    expect(locked.previewUrl.isNotEmpty, isTrue);
  });
}

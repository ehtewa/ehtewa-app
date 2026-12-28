import 'package:ehtewa/services/deep_link_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// سلسلة الشير: اللينك اللي التطبيق بيبعته لازم يكون صفحة ثابتة للمحتوى
/// نفسه (مش صفحة ?id= العامة) وبباراميتر فريد في كل مرة عشان الكاش.
void main() {
  test('لينك الفيديو = صفحة الفيديو الثابتة + باراميتر فريد', () {
    final String a = DeepLinkService.linkFor('abc123');
    final String b = DeepLinkService.linkFor('abc123');
    expect(a.startsWith('https://ehtewa.github.io/ehtewa-app/v/abc123.html?s='), isTrue, reason: a);
    expect(a, isNot(equals(b)), reason: 'كل شير لازم يطلع بلينك مختلف');
  });

  test('لينك الصورة = صفحة الصورة الثابتة + باراميتر فريد', () {
    final String a = DeepLinkService.photoLinkFor('p1');
    final String b = DeepLinkService.photoLinkFor('p1');
    expect(a.startsWith('https://ehtewa.github.io/ehtewa-app/p/p1.html?s='), isTrue, reason: a);
    expect(a, isNot(equals(b)));
  });
}

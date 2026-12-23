import 'package:ehtewa/services/net.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('netCall بيعيد المحاولة وبينجح في التالتة', () async {
    int calls = 0;
    final String r = await netCall<String>(() async {
      calls++;
      if (calls < 3) throw Exception('network error');
      return 'ok';
    }, gap: const Duration(milliseconds: 5));
    expect(r, 'ok');
    expect(calls, 3);
  });

  test('netCall بيرمي بعد استنفاد المحاولات', () async {
    int calls = 0;
    await expectLater(
      netCall<String>(() async {
        calls++;
        throw Exception('socket closed');
      }, gap: const Duration(milliseconds: 5)),
      throwsA(isA<Exception>()),
    );
    expect(calls, 3);
  });

  test('رسالة الخطأ عربية وواضحة', () {
    expect(netErrorText(Exception('SocketException: Failed host lookup')), contains('نت'));
    expect(netErrorText(Exception('permission-denied')), contains('مشكلة'));
  });
}

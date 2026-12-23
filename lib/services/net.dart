import 'dart:async';

import 'package:flutter/foundation.dart';

import '../l10n.dart';

/// حالة الاتصال اللي بتظهر في البانر فوق الشاشات.
class NetStatus {
  NetStatus._();

  static final ValueNotifier<bool> offline = ValueNotifier<bool>(false);

  static void markOffline() {
    if (!offline.value) offline.value = true;
  }

  static void markOnline() {
    if (offline.value) offline.value = false;
  }
}

/// أقصى وقت نستنى فيه رد من السيرفر قبل ما نعتبره فشل.
const Duration kNetTimeout = Duration(seconds: 12);

/// بتنفذ عملية شبكة بمهلة، ولو فشلت بتعيد المحاولة (٣ محاولات بفاصل قصير).
Future<T> netCall<T>(
  Future<T> Function() op, {
  int tries = 3,
  Duration gap = const Duration(milliseconds: 600),
}) async {
  Object? last;
  for (int i = 0; i < tries; i++) {
    try {
      final T v = await op().timeout(kNetTimeout);
      NetStatus.markOnline();
      return v;
    } catch (e) {
      last = e;
      if (i < tries - 1) {
        await Future<void>.delayed(gap);
      }
    }
  }
  NetStatus.markOffline();
  throw last ?? Exception('net_failed');
}

/// رسالة عربية واضحة بدل أي خطأ تقني.
String netErrorText(Object? e) {
  final String s = (e ?? '').toString().toLowerCase();
  const List<String> netSigns = <String>[
    'network',
    'unavailable',
    'timeout',
    'timed out',
    'socket',
    'connection',
    'failed host lookup',
    'internet',
  ];
  for (final String sign in netSigns) {
    if (s.contains(sign)) return tr('مفيش نت، جرّب تاني');
  }
  return tr('حصلت مشكلة، جرّب تاني');
}

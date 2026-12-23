import 'dart:convert';

import 'package:http/http.dart' as http;

/// بتبعت طلب إشعار لدالة السيرفر (FCM).
class NotifyTransport {
  static const String url =
      'https://cilnxrycztmjzqypynmu.supabase.co/functions/v1/notify-chat';

  Future<void> send({
    required String toUid,
    required String body,
    required String kind,
    required String idToken,
  }) async {
    try {
      await http
          .post(
            Uri.parse(url),
            headers: <String, String>{'Content-Type': 'application/json'},
            body: jsonEncode(<String, String>{
              'toUid': toUid,
              'body': body,
              'kind': kind,
              'idToken': idToken,
            }),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {}
  }
}

import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import '../models.dart';
import 'net.dart';

/// قسم «قصص تاريخية»: لينكات يوتيوب بس، بتشتغل ببلاير يوتيوب الرسمي.
class StoryService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  /// بيانات معاينة للاختبارات ولقطات الشاشة فقط.
  static List<StoryItem>? demoStories;

  /// صور معاينة للاختبارات (الاختبار مش بيعمل شبكة).
  static Map<String, ui.Image> demoThumbs = <String, ui.Image>{};

  static bool get _demo => demoStories != null;

  /// بتطلع الـid من أي شكل لينك يوتيوب. بترجع null لو مش يوتيوب.
  static String? youtubeId(String raw) {
    final String url = raw.trim();
    if (url.isEmpty) return null;
    Uri? uri = Uri.tryParse(url.startsWith('http') ? url : 'https://$url');
    if (uri == null) return null;
    final String host = uri.host.toLowerCase().replaceFirst('www.', '').replaceFirst('m.', '');
    String? id;
    if (host == 'youtu.be') {
      if (uri.pathSegments.isNotEmpty) id = uri.pathSegments.first;
    } else if (host == 'youtube.com' || host == 'music.youtube.com' || host == 'youtube-nocookie.com') {
      if (uri.pathSegments.length >= 2 &&
          <String>['shorts', 'embed', 'live', 'v'].contains(uri.pathSegments.first)) {
        id = uri.pathSegments[1];
      } else {
        id = uri.queryParameters['v'];
      }
    } else {
      return null;
    }
    if (id == null) return null;
    final String clean = id.split('&').first.split('?').first.trim();
    // الـid في يوتيوب ١١ حرف (حروف وأرقام و- و_)
    if (!RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(clean)) return null;
    return clean;
  }

  static String watchUrl(String videoId) => 'https://www.youtube.com/watch?v=$videoId';
  static String thumbFallback(String videoId) => 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

  /// العنوان والصورة من يوتيوب نفسه (oEmbed).
  static Future<StoryItem> add(String rawUrl) async {
    final String? id = youtubeId(rawUrl);
    if (id == null) throw const StoryError('not_youtube');
    String title = '';
    String thumb = '';
    String channel = '';
    try {
      final http.Response res = await http
          .get(Uri.parse(
              'https://www.youtube.com/oembed?url=${Uri.encodeComponent(watchUrl(id))}&format=json'))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(res.body) as Map<String, dynamic>;
        title = (data['title'] ?? '').toString().trim();
        thumb = (data['thumbnail_url'] ?? '').toString();
        channel = (data['author_name'] ?? '').toString();
      }
    } catch (_) {}
    if (thumb.isEmpty) thumb = thumbFallback(id);
    final DocumentReference<Map<String, dynamic>> ref = _db.collection('stories').doc();
    await ref.set(<String, dynamic>{
      'url': watchUrl(id),
      'videoId': id,
      'title': title.isEmpty ? 'قصة من يوتيوب' : title,
      'thumb': thumb,
      'channel': channel,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return StoryItem(
      id: ref.id,
      url: watchUrl(id),
      videoId: id,
      title: title,
      thumb: thumb,
      channel: channel,
      createdAt: DateTime.now(),
    );
  }

  static Stream<List<StoryItem>> stories() {
    if (_demo) return Stream<List<StoryItem>>.value(demoStories!);
    return _db
        .collection('stories')
        .orderBy('createdAt', descending: true)
        .limit(200)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> s) =>
            s.docs.map(StoryItem.fromDoc).toList());
  }

  static Future<void> delete(String id) async {
    await _db.collection('stories').doc(id).delete();
  }

  static Future<int> count() async {
    if (_demo) return demoStories!.length;
    try {
      final AggregateQuerySnapshot s = await netCall(() => _db.collection('stories').count().get());
      return s.count ?? 0;
    } catch (_) {
      return 0;
    }
  }
}

class StoryError implements Exception {
  final String code;
  const StoryError(this.code);
  @override
  String toString() => code;
}

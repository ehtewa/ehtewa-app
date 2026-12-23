import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:path_provider/path_provider.dart';

import 'net.dart';

/// بيانات المستخدم الشخصية: المفضلة، مكان الوقوف، والتحميلات.
class UserDataService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  // ---------- المفضلة ----------
  static Stream<bool> isFavorite(String uid, String videoId) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('favorites')
        .doc(videoId)
        .snapshots()
        .map((d) => d.exists);
  }

  static Stream<List<String>> favoriteIds(String uid) {
    return _db.collection('users').doc(uid).collection('favorites').snapshots().map(
          (s) => s.docs.map((d) => d.id).toList(),
        );
  }

  static Future<void> toggleFavorite(String uid, String videoId, bool value) async {
    final ref = _db.collection('users').doc(uid).collection('favorites').doc(videoId);
    if (value) {
      await ref.set({'videoId': videoId, 'createdAt': FieldValue.serverTimestamp()});
    } else {
      await ref.delete();
    }
  }

  // ---------- مكان الوقوف ----------
  static Future<void> saveProgress(String uid, String videoId, int positionMs, int durationMs) async {
    try {
      await _db.collection('users').doc(uid).collection('progress').doc(videoId).set({
        'positionMs': positionMs,
        'durationMs': durationMs,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  static Future<int> progress(String uid, String videoId) async {
    try {
      final d = await netCall(
          () => _db.collection('users').doc(uid).collection('progress').doc(videoId).get());
      return (d.data()?['positionMs'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static Stream<Set<String>> startedIds(String uid) {
    return _db.collection('users').doc(uid).collection('progress').snapshots().map(
          (s) => s.docs.map((d) => d.id).toSet(),
        );
  }

  // ---------- التحميل للأوفلاين ----------
  static Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/downloads');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static Future<File> downloadedFile(String videoId) async {
    final dir = await _dir();
    return File('${dir.path}/$videoId.mp4');
  }

  static Future<bool> isDownloaded(String videoId) async {
    final f = await downloadedFile(videoId);
    return f.exists();
  }

  static Stream<Set<String>> downloadedIds() async* {
    yield await _scan();
    yield* Stream.periodic(const Duration(seconds: 3), (_) => null).asyncMap((_) => _scan());
  }

  static Future<Set<String>> _scan() async {
    final dir = await _dir();
    final out = <String>{};
    await for (final e in dir.list()) {
      if (e is File && e.path.endsWith('.mp4')) {
        out.add(e.uri.pathSegments.last.replaceAll('.mp4', ''));
      }
    }
    return out;
  }

  static Future<void> saveDownloadMeta(
    String uid,
    String videoId, {
    required String title,
    required String thumb,
    required int durationSec,
  }) async {
    try {
      await _db.collection('users').doc(uid).collection('downloads').doc(videoId).set({
        'videoId': videoId,
        'title': title,
        'thumb': thumb,
        'durationSec': durationSec,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  static Stream<List<Map<String, dynamic>>> downloads(String uid) {
    return _db.collection('users').doc(uid).collection('downloads').snapshots().map(
          (s) => s.docs.map((d) => {...d.data(), 'id': d.id}).toList(),
        );
  }

  static Future<void> deleteDownload(String uid, String videoId) async {
    final f = await downloadedFile(videoId);
    if (await f.exists()) await f.delete();
    try {
      await _db.collection('users').doc(uid).collection('downloads').doc(videoId).delete();
    } catch (_) {}
  }
}

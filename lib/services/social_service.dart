import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../l10n.dart';
import '../models.dart';
import 'chat_service.dart';
import 'net.dart';
import 'notification_service.dart';

/// كل حاجة اجتماعية: الصفحة الشخصية، المنشورات، اللايكات، التعليقات،
/// المتابعة، وأدوات الأدمن على المنشورات والمستخدمين.
class SocialService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  /// بيانات معاينة للاختبارات ولقطات الشاشة فقط — null في الإنتاج.
  static List<PostItem>? demoPosts;
  static UserProfile? demoProfile;
  static List<PostComment>? demoComments;
  static int demoFollowers = 0;
  static int demoFollowing = 0;

  static bool get _demo => demoPosts != null;

  static String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';
  static String get _email => FirebaseAuth.instance.currentUser?.email ?? '';

  // ---------------- الصفحة الشخصية ----------------

  static Stream<UserProfile?> profileStream(String uid) {
    if (_demo) return Stream<UserProfile?>.value(demoProfile);
    if (uid.isEmpty) return Stream<UserProfile?>.value(null);
    return _db.collection('profiles').doc(uid).snapshots().map(
          (DocumentSnapshot<Map<String, dynamic>> d) =>
              d.exists ? UserProfile.fromDoc(d) : null,
        );
  }

  static Future<UserProfile?> profileOnce(String uid) async {
    if (uid.isEmpty) return null;
    try {
      final DocumentSnapshot<Map<String, dynamic>> d =
          await netCall(() => _db.collection('profiles').doc(uid).get());
      return d.exists ? UserProfile.fromDoc(d) : null;
    } catch (_) {
      return null;
    }
  }

  /// بيحفظ بيانات الصفحة الشخصية، وبيخلي اسم الشات متزامن معاها.
  static Future<void> saveProfile({
    String? name,
    String? bio,
    String? avatarPath,
    String? coverPath,
  }) async {
    final String uid = _uid;
    if (uid.isEmpty) return;
    final Map<String, dynamic> data = <String, dynamic>{
      'uid': uid,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (name != null) data['name'] = name.trim();
    if (bio != null) data['bio'] = bio.trim();
    if (avatarPath != null) data['avatarPath'] = avatarPath;
    if (coverPath != null) data['coverPath'] = coverPath;
    await _db.collection('profiles').doc(uid).set(data, SetOptions(merge: true));
    final String n = (name ?? '').trim();
    if (n.isNotEmpty) {
      try {
        await ChatService.setMyName(n);
      } catch (_) {}
    }
  }

  /// بتتأكد إن للمستخدم مستند صفحة، وبتاخد الاسم من الشات لو الصفحة فاضية.
  static Future<void> ensureProfile() async {
    if (_demo) return;
    String uid = '';
    try {
      uid = _uid;
    } catch (_) {
      return;
    }
    if (uid.isEmpty) return;
    try {
      final DocumentSnapshot<Map<String, dynamic>> d =
          await _db.collection('profiles').doc(uid).get();
      if (d.exists) return;
      final String name = await ChatService.myName();
      await _db.collection('profiles').doc(uid).set(<String, dynamic>{
        'uid': uid,
        'name': name,
        'bio': '',
        'avatarPath': '',
        'coverPath': '',
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  // ---------------- المنشورات ----------------

  /// كل المنشورات، الأحدث الأول. المخفي بيتشال عند العرض (بدون فلتر سيرفر
  /// عشان ما نطلبش فهرس مركّب).
  static Stream<List<PostItem>> feed({int limit = 60}) {
    if (_demo) return Stream<List<PostItem>>.value(demoPosts!);
    return _db
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> s) {
      final List<PostItem> list = s.docs
          .map(PostItem.fromDoc)
          .where((PostItem p) => !p.hidden)
          .toList();
      return list;
    });
  }

  /// منشورات مستخدم واحد.
  static Stream<List<PostItem>> userPosts(String uid) {
    if (_demo) {
      return Stream<List<PostItem>>.value(
        demoPosts!.where((PostItem p) => p.uid == uid && !p.hidden).toList(),
      );
    }
    if (uid.isEmpty) return Stream<List<PostItem>>.value(const <PostItem>[]);
    return _db
        .collection('posts')
        .where('uid', isEqualTo: uid)
        .limit(120)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> s) {
      final List<PostItem> list = s.docs
          .map(PostItem.fromDoc)
          .where((PostItem p) => !p.hidden)
          .toList();
      list.sort((PostItem a, PostItem b) {
        final DateTime ad = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final DateTime bd = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bd.compareTo(ad);
      });
      return list;
    });
  }

  /// منشور واحد (لشاشة التفاصيل).
  static Stream<PostItem?> postStream(String id) {
    if (_demo) {
      return Stream<PostItem?>.value(
        demoPosts!.where((PostItem p) => p.id == id).isEmpty ? null : demoPosts!.firstWhere((PostItem p) => p.id == id),
      );
    }
    if (id.isEmpty) return Stream<PostItem?>.value(null);
    return _db.collection('posts').doc(id).snapshots().map(
          (DocumentSnapshot<Map<String, dynamic>> d) =>
              d.exists ? PostItem.fromDoc(d) : null,
        );
  }

  static Future<String> createPost({
    required String text,
    String type = 'text',
    String mediaPath = '',
    String thumb = '',
    String videoId = '',
    String photoId = '',
    bool isFree = false,
  }) async {
    final String uid = _uid;
    if (uid.isEmpty) throw Exception('not_signed_in');
    final String name = await ChatService.myName();
    final String avatar = await _avatarPath(uid);
    final DocumentReference<Map<String, dynamic>> ref = _db.collection('posts').doc();
    await ref.set(<String, dynamic>{
      'uid': uid,
      'name': name,
      'avatarPath': avatar,
      'text': text.trim(),
      'type': type,
      'mediaPath': mediaPath,
      'thumb': thumb,
      'videoId': videoId,
      'photoId': photoId,
      'likeCount': 0,
      'commentCount': 0,
      'hidden': false,
      'isFree': isFree,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// منشور تلقائي لما الأدمن يرفع فيديو أو صورة — عشان المحتوى يظهر في الفيد.
  static Future<void> createContentPost({
    required String text,
    required String type,
    String thumb = '',
    String videoId = '',
    String photoId = '',
    bool isFree = false,
    String name = kAdminDisplayName,
  }) async {
    final String uid = _uid;
    if (uid.isEmpty) return;
    try {
      await _db.collection('posts').add(<String, dynamic>{
        'uid': uid,
        'name': name,
        'avatarPath': await _avatarPath(uid),
        'text': text.trim(),
        'type': type,
        'mediaPath': '',
        'thumb': thumb,
        'videoId': videoId,
        'photoId': photoId,
        'likeCount': 0,
        'commentCount': 0,
        'hidden': false,
        'isFree': isFree,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  static Future<void> deletePost(String id) async {
    await _db.collection('posts').doc(id).delete();
  }

  static Future<void> setPostHidden(String id, bool hidden) async {
    await _db.collection('posts').doc(id).update(<String, dynamic>{'hidden': hidden});
  }

  /// الأدمن بيغيّر المنشور بين مجاني وللمشتركين بعد الرفع.
  static Future<void> setPostFree(String id, bool isFree) async {
    await _db.collection('posts').doc(id).update(<String, dynamic>{'isFree': isFree});
  }

  /// كل المنشورات للأدمن — بما فيها المخفي.
  static Stream<List<PostItem>> allPosts({int limit = 100}) {
    if (_demo) return Stream<List<PostItem>>.value(demoPosts!);
    return _db
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> s) =>
            s.docs.map(PostItem.fromDoc).toList());
  }

  // ---------------- اللايك ----------------

  static Stream<bool> liked(String postId, String uid) {
    if (_demo) return Stream<bool>.value(postId == 'post-demo-1');
    if (Firebase.apps.isEmpty) return Stream<bool>.value(false);
    if (uid.isEmpty || postId.isEmpty) return Stream<bool>.value(false);
    return _db
        .collection('posts')
        .doc(postId)
        .collection('likes')
        .doc(uid)
        .snapshots()
        .map((DocumentSnapshot<Map<String, dynamic>> d) => d.exists);
  }

  static Future<PostItem?> postById(String id) async {
    if (id.isEmpty) return null;
    try {
      final DocumentSnapshot<Map<String, dynamic>> d =
          await _db.collection('posts').doc(id).get();
      if (!d.exists) return null;
      return PostItem.fromDoc(d);
    } catch (_) {
      return null;
    }
  }

  static Future<void> setLike(String postId, bool like) async {
    final String uid = _uid;
    if (uid.isEmpty || postId.isEmpty) return;
    final DocumentReference<Map<String, dynamic>> post =
        _db.collection('posts').doc(postId);
    final DocumentReference<Map<String, dynamic>> likeRef =
        post.collection('likes').doc(uid);
    if (like) {
      await likeRef.set(<String, dynamic>{'createdAt': FieldValue.serverTimestamp()});
      await post.update(<String, dynamic>{'likeCount': FieldValue.increment(1)});
      try {
        final Map<String, dynamic>? pd = (await post.get()).data();
        final String owner = (pd?['uid'] ?? '').toString();
        unawaited(NotificationService.push(
          toUid: owner,
          type: 'like',
          text: tr('عمل لايك على منشورك'),
          targetType: 'post',
          targetId: postId,
          targetTitle: (pd?['text'] ?? '').toString(),
        ));
      } catch (_) {}
    } else {
      await likeRef.delete();
      await post.update(<String, dynamic>{'likeCount': FieldValue.increment(-1)});
    }
  }

  // ---------------- التعليقات ----------------

  static Stream<List<PostComment>> comments(String postId) {
    if (_demo) return Stream<List<PostComment>>.value(demoComments ?? const <PostComment>[]);
    if (postId.isEmpty) return Stream<List<PostComment>>.value(const <PostComment>[]);
    return _db
        .collection('posts')
        .doc(postId)
        .collection('comments')
        .orderBy('createdAt', descending: true)
        .limit(200)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> s) =>
            s.docs.map(PostComment.fromDoc).toList());
  }

  static Future<void> addComment(String postId, String text) async {
    final String trimmed = text.trim();
    final String uid = _uid;
    if (trimmed.isEmpty || uid.isEmpty || postId.isEmpty) return;
    final DocumentReference<Map<String, dynamic>> post =
        _db.collection('posts').doc(postId);
    await post.collection('comments').add(<String, dynamic>{
      'uid': uid,
      'name': await ChatService.myName(),
      'text': trimmed,
      'createdAt': FieldValue.serverTimestamp(),
    });
    try {
      await post.update(<String, dynamic>{'commentCount': FieldValue.increment(1)});
    } catch (_) {}
    try {
      final Map<String, dynamic>? pd = (await post.get()).data();
      final String owner = (pd?['uid'] ?? '').toString();
      unawaited(NotificationService.push(
        toUid: owner,
        type: 'comment',
        text: '${tr('علّق على منشورك')}: $trimmed',
        targetType: 'post',
        targetId: postId,
        targetTitle: (pd?['text'] ?? '').toString(),
      ));
    } catch (_) {}
  }

  static Future<void> deleteComment(String postId, String commentId) async {
    final DocumentReference<Map<String, dynamic>> post =
        _db.collection('posts').doc(postId);
    await post.collection('comments').doc(commentId).delete();
    try {
      await post.update(<String, dynamic>{'commentCount': FieldValue.increment(-1)});
    } catch (_) {}
  }

  // ---------------- المتابعة ----------------

  static String followId(String follower, String followee) => '${follower}_$followee';

  static Stream<bool> isFollowing(String me, String them) {
    if (_demo) return Stream<bool>.value(false);
    if (me.isEmpty || them.isEmpty || me == them) return Stream<bool>.value(false);
    return _db
        .collection('follows')
        .doc(followId(me, them))
        .snapshots()
        .map((DocumentSnapshot<Map<String, dynamic>> d) => d.exists);
  }

  static Future<void> setFollow(String them, bool follow) async {
    final String me = _uid;
    if (me.isEmpty || them.isEmpty || me == them) return;
    final DocumentReference<Map<String, dynamic>> ref =
        _db.collection('follows').doc(followId(me, them));
    if (follow) {
      await ref.set(<String, dynamic>{
        'follower': me,
        'followee': them,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      await ref.delete();
    }
  }

  static Stream<int> followersCount(String uid) => _countWhere('followee', uid);

  static Stream<int> followingCount(String uid) => _countWhere('follower', uid);

  static Stream<int> postsCount(String uid) {
    if (_demo) {
      return Stream<int>.value(demoPosts!.where((PostItem p) => p.uid == uid && !p.hidden).length);
    }
    if (uid.isEmpty) return Stream<int>.value(0);
    return _db
        .collection('posts')
        .where('uid', isEqualTo: uid)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> s) =>
            s.docs.where((QueryDocumentSnapshot<Map<String, dynamic>> d) => d.data()['hidden'] != true).length);
  }

  static Stream<int> _countWhere(String field, String uid) {
    if (_demo) {
      return Stream<int>.value(field == 'followee' ? demoFollowers : demoFollowing);
    }
    if (uid.isEmpty) return Stream<int>.value(0);
    return _db
        .collection('follows')
        .where(field, isEqualTo: uid)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> s) => s.docs.length);
  }

  // ---------------- أدوات الأدمن ----------------

  static Future<void> banUser(String uid, {String email = ''}) async {
    if (uid.isEmpty) return;
    await _db.collection('bans').doc(uid).set(<String, dynamic>{
      'uid': uid,
      'email': email,
      'at': FieldValue.serverTimestamp(),
      'by': _uid,
    });
  }

  static Future<void> unbanUser(String uid) async {
    if (uid.isEmpty) return;
    await _db.collection('bans').doc(uid).delete();
  }

  static Stream<bool> isBanned(String uid) {
    if (_demo || Firebase.apps.isEmpty) return Stream<bool>.value(false);
    if (uid.isEmpty) return Stream<bool>.value(false);
    return _db.collection('bans').doc(uid).snapshots().map(
          (DocumentSnapshot<Map<String, dynamic>> d) => d.exists,
        );
  }

  static Future<bool> iAmBanned() async {
    final String uid = _uid;
    if (uid.isEmpty) return false;
    try {
      final DocumentSnapshot<Map<String, dynamic>> d =
          await netCall(() => _db.collection('bans').doc(uid).get());
      return d.exists;
    } catch (_) {
      return false;
    }
  }

  /// حذف مستخدم من التطبيق: منشوراته وصفحته ومستنده وحظره.
  /// حساب الدخول نفسه (Firebase Auth) مش بيتحذف من التطبيق — محتاج مفتاح سيرفر.
  static Future<void> deleteUserData(String uid) async {
    if (uid.isEmpty) return;
    try {
      final QuerySnapshot<Map<String, dynamic>> posts =
          await _db.collection('posts').where('uid', isEqualTo: uid).get();
      for (final QueryDocumentSnapshot<Map<String, dynamic>> p in posts.docs) {
        await p.reference.delete();
      }
    } catch (_) {}
    for (final String col in <String>['profiles', 'users']) {
      try {
        await _db.collection(col).doc(uid).delete();
      } catch (_) {}
    }
    await banUser(uid);
  }

  static Future<String> _avatarPath(String uid) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> d =
          await _db.collection('profiles').doc(uid).get();
      return ((d.data() ?? <String, dynamic>{})['avatarPath'] ?? '').toString();
    } catch (_) {
      return '';
    }
  }

  static String get myUid => _uid;
  static String get myEmail => _email;
}

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models.dart';
import 'net.dart';
import 'notify_transport.dart';

/// رسالة في الشات العام أو في محادثة خاصة.
class ChatMsg {
  final String id;
  final String uid;
  final String email;
  final String name;
  final Map<String, String> reactions;
  final String text;
  final String type; // text | image | video
  final String mediaUrl;
  final String mediaPath;
  final DateTime? createdAt;

  ChatMsg({
    required this.id,
    required this.uid,
    required this.email,
    this.name = '',
    this.reactions = const <String, String>{},
    required this.text,
    required this.type,
    required this.mediaUrl,
    this.mediaPath = '',
    required this.createdAt,
  });

  factory ChatMsg.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return ChatMsg(
      id: doc.id,
      uid: (d['uid'] ?? '') as String,
      email: (d['email'] ?? '') as String,
      name: (d['name'] ?? '') as String,
      text: (d['text'] ?? '') as String,
      type: (d['type'] ?? 'text') as String,
      mediaUrl: (d['mediaUrl'] ?? '') as String,
      mediaPath: (d['mediaPath'] ?? '') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  /// الاسم اللي بيتعرض في الشات — الاسم اللي المستخدم اختاره، أو اسم افتراضي.
  String get displayName {
    if (name.trim().isNotEmpty) return name.trim();
    if (uid == kAdminUid) return kAdminDisplayName;
    return defaultNameFor(uid);
  }

  static String defaultNameFor(String uid) {
    if (uid.isEmpty) return 'مستخدم';
    int h = 0;
    for (final int c in uid.codeUnits) {
      h = (h * 31 + c) % 9000;
    }
    return 'مستخدم ${h + 1000}';
  }

  bool get isMedia => type == 'image' || type == 'video';

  ChatMsg withReactions(Map<String, String> r) {
    return ChatMsg(
      id: id,
      uid: uid,
      email: email,
      name: name,
      reactions: r,
      text: text,
      type: type,
      mediaUrl: mediaUrl,
      mediaPath: mediaPath,
      createdAt: createdAt,
    );
  }

  /// عدد كل إيموجي (للشكل اللي تحت الرسالة).
  Map<String, int> get reactionCounts {
    final Map<String, int> out = <String, int>{};
    for (final String e in reactions.values) {
      if (e.isEmpty) continue;
      out[e] = (out[e] ?? 0) + 1;
    }
    return out;
  }

  ChatMsg withName(String? n) {
    final String nn = (n ?? '').trim();
    return ChatMsg(
      id: id,
      uid: uid,
      email: email,
      name: nn.isNotEmpty ? nn : name,
      reactions: reactions,
      text: text,
      type: type,
      mediaUrl: mediaUrl,
      mediaPath: mediaPath,
      createdAt: createdAt,
    );
  }
}

/// الرسائل المخفية لمستخدم معين (حذف «عندي أنا» بس).
class HiddenMsgs {
  final Set<String> ids;
  final DateTime? since;
  const HiddenMsgs({this.ids = const <String>{}, this.since});

  bool hides(ChatMsg m) {
    if (ids.contains(m.id)) return true;
    final DateTime? at = m.createdAt;
    return since != null && at != null && at.isBefore(since!);
  }

  static HiddenMsgs fromMap(Map<String, dynamic> d) {
    final Set<String> ids = <String>{};
    final Object? raw = d['hiddenIds'];
    if (raw is List) ids.addAll(raw.map((Object? e) => e.toString()));
    final Object? rawSince = d['hiddenSince'];
    return HiddenMsgs(
      ids: ids,
      since: rawSince is Timestamp ? rawSince.toDate() : null,
    );
  }
}

class DmThread {
  final String id;
  final List<String> members;
  final String lastMessage;
  final DateTime? updatedAt;
  final int unread;

  DmThread({
    required this.id,
    required this.members,
    required this.lastMessage,
    required this.updatedAt,
    required this.unread,
  });

  String other(String me) => members.firstWhere((String m) => m != me, orElse: () => '');
}

class ChatService {
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  /// للتستات بس: لو متحددين بياخدوا مكان المستخدم الحالي.
  static String? debugUid;
  static String? debugEmail;

  static Map<String, String>? _namesCache;
  static Map<String, Map<String, String>> _reactCache = <String, Map<String, String>>{};
  static DateTime _namesAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// أسماء المستخدمين من مستندات publicReads (مقروءة لأي مستخدم داخل).
  static Future<Map<String, String>> _namesOnce() async {
    if (_namesCache != null && DateTime.now().difference(_namesAt).inSeconds < 60) {
      return _namesCache!;
    }
    try {
      final QuerySnapshot<Map<String, dynamic>> s =
          await netCall(() => _db.collection('publicReads').limit(300).get());
      final Map<String, String> map = <String, String>{};
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in s.docs) {
        final String n = (d.data()['name'] ?? '').toString().trim();
        if (n.isNotEmpty) map[d.id] = n;
      }
      _namesCache = map;
      _namesAt = DateTime.now();
      return map;
    } catch (_) {
      return _namesCache ?? <String, String>{};
    }
  }

  static String? _cachedName;

  /// اسم المستخدم اللي بيتعرض في الشات (مش الإيميل).
  static Future<String> myName() async {
    if (_cachedName != null) return _cachedName!;
    if (_uid.isEmpty) return 'مستخدم';
    try {
      final DocumentSnapshot<Map<String, dynamic>> d =
          await netCall(() => _db.collection('publicReads').doc(_uid).get());
      final String n = ((d.data() ?? <String, dynamic>{})['name'] ?? '').toString().trim();
      if (n.isNotEmpty) return _cachedName = n;
    } catch (_) {}
    if (_uid == kAdminUid) return _cachedName = kAdminDisplayName;
    return _cachedName = ChatMsg.defaultNameFor(_uid);
  }

  /// بيحفظ اسم المستخدم — بيتخزن في مستند publicReads بتاعه (مقروء لأي مستخدم داخل).
  static Future<void> setMyName(String name) async {
    final String n = name.trim();
    if (n.isEmpty || _uid.isEmpty) return;
    _cachedName = n;
    await _db.collection('publicReads').doc(_uid).set(<String, dynamic>{
      'name': n,
      'email': _email,
    }, SetOptions(merge: true));
  }

  static String get _uid => debugUid ?? FirebaseAuth.instance.currentUser?.uid ?? '';
  static String get _email => debugEmail ?? FirebaseAuth.instance.currentUser?.email ?? '';

  // ---------------- الشات العام ----------------

  static Map<String, String> _namesFrom(QuerySnapshot<Map<String, dynamic>>? reads) {
    final Map<String, String> names = <String, String>{};
    if (reads == null) return names;
    for (final QueryDocumentSnapshot<Map<String, dynamic>> d in reads.docs) {
      final String n = (d.data()['name'] ?? '').toString().trim();
      if (n.isNotEmpty) names[d.id] = n;
    }
    return names;
  }

  static Map<String, Map<String, String>> _reactsFrom(QuerySnapshot<Map<String, dynamic>>? reads) {
    final Map<String, Map<String, String>> out = <String, Map<String, String>>{};
    if (reads == null) return out;
    for (final QueryDocumentSnapshot<Map<String, dynamic>> d in reads.docs) {
      final Object? r = d.data()['reactions'];
      if (r is Map) {
        for (final MapEntry<Object?, Object?> e in r.entries) {
          final String emoji = (e.value ?? '').toString();
          if (emoji.isEmpty) continue;
          out.putIfAbsent(e.key.toString(), () => <String, String>{})[d.id] = emoji;
        }
      }
    }
    return out;
  }

  static HiddenMsgs _myHiddenFrom(QuerySnapshot<Map<String, dynamic>>? reads) {
    if (reads == null) return const HiddenMsgs();
    for (final QueryDocumentSnapshot<Map<String, dynamic>> d in reads.docs) {
      if (d.id == _uid) return HiddenMsgs.fromMap(d.data());
    }
    return const HiddenMsgs();
  }

  /// الشات العام: بيتحدث مع الرسائل الجديدة **ومع أي رياكشن أو مسح**.
  static Stream<List<ChatMsg>> publicMessages() {
    final StreamController<List<ChatMsg>> out = StreamController<List<ChatMsg>>();
    QuerySnapshot<Map<String, dynamic>>? msgs;
    QuerySnapshot<Map<String, dynamic>>? reads;

    void emit() {
      if (out.isClosed || msgs == null || reads == null) return;
      final Map<String, String> names = _namesFrom(reads);
      final Map<String, Map<String, String>> reacts = _reactsFrom(reads);
      final HiddenMsgs hidden = _myHiddenFrom(reads);
      final List<ChatMsg> list = msgs!.docs
          .map((QueryDocumentSnapshot<Map<String, dynamic>> d) => ChatMsg.fromDoc(d)
              .withName(names[(d.data()['uid'] ?? '').toString()])
              .withReactions(reacts[d.id] ?? const <String, String>{}))
          .where((ChatMsg m) => !hidden.hides(m))
          .toList()
          .reversed
          .toList();
      out.add(list);
    }

    final StreamSubscription<QuerySnapshot<Map<String, dynamic>>> a = _db
        .collection('publicMessages')
        .orderBy('createdAt', descending: true)
        .limit(150)
        .snapshots()
        .listen((QuerySnapshot<Map<String, dynamic>> s) {
      msgs = s;
      emit();
    }, onError: out.addError);
    final StreamSubscription<QuerySnapshot<Map<String, dynamic>>> b =
        _db.collection('publicReads').limit(300).snapshots().listen((QuerySnapshot<Map<String, dynamic>> s) {
      reads = s;
      emit();
    }, onError: out.addError);
    out.onCancel = () async {
      await a.cancel();
      await b.cancel();
    };
    return out.stream;
  }

  static Future<void> sendPublic({
    String text = '',
    String type = 'text',
    String mediaPath = '',
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty && mediaPath.isEmpty) return;
    await _db.collection('publicMessages').add(<String, dynamic>{
      'uid': _uid,
      'email': _email,
      'name': await myName(),
      'text': trimmed,
      'type': type,
      'mediaUrl': '',
      'mediaPath': mediaPath,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await markPublicRead();
  }

  static HiddenMsgs _pubHiddenCache = const HiddenMsgs();
  static DateTime _pubHiddenAt = DateTime.fromMillisecondsSinceEpoch(0);

  static Future<HiddenMsgs> _publicHidden() async {
    if (_uid.isEmpty) return const HiddenMsgs();
    if (DateTime.now().difference(_pubHiddenAt).inSeconds < 2) return _pubHiddenCache;
    try {
      final DocumentSnapshot<Map<String, dynamic>> d =
          await _db.collection('publicReads').doc(_uid).get();
      _pubHiddenCache = HiddenMsgs.fromMap(d.data() ?? <String, dynamic>{});
      _pubHiddenAt = DateTime.now();
    } catch (_) {}
    return _pubHiddenCache;
  }

  static Future<HiddenMsgs> _dmHidden(String dmId) async {
    if (_uid.isEmpty) return const HiddenMsgs();
    try {
      final DocumentSnapshot<Map<String, dynamic>> d = await _db.collection('dms').doc(dmId).get();
      final Map<String, dynamic> data = d.data() ?? <String, dynamic>{};
      final Map<String, dynamic> ids = (data['hiddenIds'] ?? <String, dynamic>{}) as Map<String, dynamic>;
      final Map<String, dynamic> since = (data['hiddenSince'] ?? <String, dynamic>{}) as Map<String, dynamic>;
      return HiddenMsgs.fromMap(<String, dynamic>{
        'hiddenIds': ids[_uid] ?? <String>[],
        'hiddenSince': since[_uid],
      });
    } catch (_) {
      return const HiddenMsgs();
    }
  }

  static Future<Map<String, Map<String, String>>> _dmReactions(String dmId) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> d = await _db.collection('dms').doc(dmId).get();
      final Map<String, dynamic> raw = (d.data()?['react'] ?? <String, dynamic>{}) as Map<String, dynamic>;
      final Map<String, Map<String, String>> out = <String, Map<String, String>>{};
      raw.forEach((String msgId, Object? v) {
        if (v is Map) {
          final Map<String, String> m = <String, String>{};
          v.forEach((Object? uid, Object? e) {
            final String emoji = (e ?? '').toString();
            if (emoji.isNotEmpty) m[uid.toString()] = emoji;
          });
          if (m.isNotEmpty) out[msgId] = m;
        }
      });
      return out;
    } catch (_) {
      return <String, Map<String, String>>{};
    }
  }

  /// رياكشن على رسالة في الشات العام (إيموجي، أو فاضي عشان يتشال).
  static Future<void> setPublicReaction(String messageId, String emoji, {String toUid = ''}) async {
    if (_uid.isEmpty) return;
    await _db.collection('publicReads').doc(_uid).set(<String, dynamic>{
      'reactions.$messageId': emoji.isEmpty ? FieldValue.delete() : emoji,
    }, SetOptions(merge: true));
    _namesAt = DateTime.fromMillisecondsSinceEpoch(0);
    if (emoji.isNotEmpty && toUid.isNotEmpty && toUid != _uid) {
      unawaited(notifyUser(toUid, 'عمل $emoji على رسالتك', 'reaction'));
    }
  }

  /// رياكشن على رسالة في محادثة خاصة.
  static Future<void> setDmReaction(String dmId, String messageId, String emoji, {String toUid = ''}) async {
    if (_uid.isEmpty) return;
    await _db.collection('dms').doc(dmId).set(<String, dynamic>{
      'react.$messageId.$_uid': emoji.isEmpty ? FieldValue.delete() : emoji,
    }, SetOptions(merge: true));
    if (emoji.isNotEmpty && toUid.isNotEmpty && toUid != _uid) {
      unawaited(notifyUser(toUid, 'عمل $emoji على رسالتك', 'reaction'));
    }
  }

  static final Map<String, String> _nameByUid = <String, String>{};

  /// اسم أي مستخدم من الـuid — من غير ما يبان إيميله.
  static Future<String> nameForUid(String uid) async {
    if (uid.isEmpty) return 'مستخدم';
    final String? cached = _nameByUid[uid];
    if (cached != null) return cached;
    try {
      final DocumentSnapshot<Map<String, dynamic>> d =
          await _db.collection('publicReads').doc(uid).get();
      final String n = ((d.data() ?? <String, dynamic>{})['name'] ?? '').toString().trim();
      if (n.isNotEmpty) return _nameByUid[uid] = n;
    } catch (_) {}
    if (uid == kAdminUid) return _nameByUid[uid] = kAdminDisplayName;
    return _nameByUid[uid] = ChatMsg.defaultNameFor(uid);
  }

  /// مسح رسالة من الشات العام عندي أنا بس.
  static Future<void> hidePublicMessage(String messageId) async {
    if (_uid.isEmpty) return;
    await _db.collection('publicReads').doc(_uid).set(<String, dynamic>{
      'hiddenIds': FieldValue.arrayUnion(<String>[messageId]),
    }, SetOptions(merge: true));
    _pubHiddenAt = DateTime.fromMillisecondsSinceEpoch(0);
  }

  /// مسح كل الشات العام عندي أنا بس.
  static Future<void> clearPublicChat() async {
    if (_uid.isEmpty) return;
    await _db.collection('publicReads').doc(_uid).set(<String, dynamic>{
      'hiddenSince': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    _pubHiddenAt = DateTime.fromMillisecondsSinceEpoch(0);
  }

  /// مسح رسالة من محادثة خاصة عندي أنا بس.
  static Future<void> hideDmMessage(String dmId, String messageId) async {
    if (_uid.isEmpty) return;
    await _db.collection('dms').doc(dmId).set(<String, dynamic>{
      'hiddenIds.$_uid': FieldValue.arrayUnion(<String>[messageId]),
    }, SetOptions(merge: true));
  }

  /// مسح المحادثة الخاصة كلها عندي أنا بس.
  static Future<void> clearDm(String dmId) async {
    if (_uid.isEmpty) return;
    await _db.collection('dms').doc(dmId).set(<String, dynamic>{
      'hiddenSince.$_uid': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> markPublicRead() async {
    if (_uid.isEmpty) return;
    try {
      await _db.collection('publicReads').doc(_uid).set(<String, dynamic>{
        'lastRead': FieldValue.serverTimestamp(),
        'email': _email,
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  static Stream<int> publicUnread() {
    if (_uid.isEmpty) return Stream<int>.value(0);
    return _db.collection('publicReads').doc(_uid).snapshots().asyncExpand((DocumentSnapshot<Map<String, dynamic>> readDoc) {
      final DateTime? last = (readDoc.data()?['lastRead'] as Timestamp?)?.toDate();
      return _db
          .collection('publicMessages')
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots()
          .map((QuerySnapshot<Map<String, dynamic>> s) {
        if (last == null) return s.docs.length;
        return s.docs.where((QueryDocumentSnapshot<Map<String, dynamic>> d) {
          final DateTime? t = (d.data()['createdAt'] as Timestamp?)?.toDate();
          return t != null && t.isAfter(last) && d.data()['uid'] != _uid;
        }).length;
      });
    });
  }

  static Future<void> setPublicTyping() async {
    if (_uid.isEmpty) return;
    try {
      await _db.collection('publicTyping').doc(_uid).set(<String, dynamic>{
        'at': FieldValue.serverTimestamp(),
        'email': _email,
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  static Stream<List<String>> publicTyping() {
    return _db.collection('publicTyping').limit(200).snapshots().map(
          (QuerySnapshot<Map<String, dynamic>> s) => s.docs
              .where((QueryDocumentSnapshot<Map<String, dynamic>> d) {
                final DateTime? at = (d.data()['at'] as Timestamp?)?.toDate();
                return d.id != _uid &&
                    at != null &&
                    DateTime.now().difference(at).inSeconds < 6;
              })
              .map((QueryDocumentSnapshot<Map<String, dynamic>> d) {
                final String email = (d.data()['email'] ?? '') as String;
                final int at = email.indexOf('@');
                return at > 0 ? email.substring(0, at) : email;
              })
              .toList(),
        );
  }

  // ---------------- المحادثات الخاصة ----------------

  static String dmIdFor(String a, String b) {
    final List<String> parts = <String>[a, b]..sort();
    return '${parts[0]}_${parts[1]}';
  }

  static Future<String> ensureDm(String otherUid, {String otherEmail = ''}) async {
    final String id = dmIdFor(_uid, otherUid);
    final DocumentReference<Map<String, dynamic>> ref = _db.collection('dms').doc(id);
    // قاعدة القراءة بترفض المستند اللي لسه مش موجود (members مش موجودة)،
    // فبنعتبر أي فشل في القراءة إن المحادثة لسه مش متعملة ونعملها.
    bool exists = false;
    try {
      exists = (await ref.get()).exists;
    } catch (_) {
      exists = false;
    }
    if (!exists) {
      await ref.set(<String, dynamic>{
        'members': <String>[_uid, otherUid],
        'emails': <String, String>{_uid: _email, otherUid: otherEmail},
        'lastMessage': '',
        'unread': <String, int>{_uid: 0, otherUid: 0},
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    return id;
  }

  static Stream<List<ChatMsg>> dmMessages(String dmId) {
    final StreamController<List<ChatMsg>> out = StreamController<List<ChatMsg>>();
    QuerySnapshot<Map<String, dynamic>>? msgs;
    DocumentSnapshot<Map<String, dynamic>>? thread;
    QuerySnapshot<Map<String, dynamic>>? reads;

    void emit() {
      if (out.isClosed || msgs == null || thread == null || reads == null) return;
      final Map<String, String> names = _namesFrom(reads);
      final Map<String, dynamic> data = thread!.data() ?? <String, dynamic>{};
      final Map<String, dynamic> ids = (data['hiddenIds'] ?? <String, dynamic>{}) as Map<String, dynamic>;
      final Map<String, dynamic> since = (data['hiddenSince'] ?? <String, dynamic>{}) as Map<String, dynamic>;
      final Map<String, dynamic> rawReact = (data['react'] ?? <String, dynamic>{}) as Map<String, dynamic>;
      final HiddenMsgs hidden = HiddenMsgs.fromMap(<String, dynamic>{
        'hiddenIds': ids[_uid] ?? <String>[],
        'hiddenSince': since[_uid],
      });
      final Map<String, Map<String, String>> reacts = <String, Map<String, String>>{};
      rawReact.forEach((String msgId, Object? v) {
        if (v is Map) {
          final Map<String, String> m = <String, String>{};
          v.forEach((Object? uid, Object? e) {
            final String emoji = (e ?? '').toString();
            if (emoji.isNotEmpty) m[uid.toString()] = emoji;
          });
          if (m.isNotEmpty) reacts[msgId] = m;
        }
      });
      final List<ChatMsg> list = msgs!.docs
          .map((QueryDocumentSnapshot<Map<String, dynamic>> d) => ChatMsg.fromDoc(d)
              .withName(names[(d.data()['uid'] ?? '').toString()])
              .withReactions(reacts[d.id] ?? const <String, String>{}))
          .where((ChatMsg m) => !hidden.hides(m))
          .toList()
          .reversed
          .toList();
      out.add(list);
    }

    final StreamSubscription<QuerySnapshot<Map<String, dynamic>>> a = _db
        .collection('dms')
        .doc(dmId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(200)
        .snapshots()
        .listen((QuerySnapshot<Map<String, dynamic>> s) {
      msgs = s;
      emit();
    }, onError: out.addError);
    final StreamSubscription<DocumentSnapshot<Map<String, dynamic>>> b =
        _db.collection('dms').doc(dmId).snapshots().listen((DocumentSnapshot<Map<String, dynamic>> s) {
      thread = s;
      emit();
    }, onError: out.addError);
    final StreamSubscription<QuerySnapshot<Map<String, dynamic>>> c =
        _db.collection('publicReads').limit(300).snapshots().listen((QuerySnapshot<Map<String, dynamic>> s) {
      reads = s;
      emit();
    }, onError: out.addError);
    out.onCancel = () async {
      await a.cancel();
      await b.cancel();
      await c.cancel();
    };
    return out.stream;
  }

  static Future<void> sendDm(
    String dmId, {
    String text = '',
    String type = 'text',
    String mediaPath = '',
    String toUid = '',
    String toEmail = '',
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty && mediaPath.isEmpty) return;
    // الحجب بيمنع الرسايل في الاتجاهين
    if (toUid.isNotEmpty) {
      final bool blocked = await iBlocked(toUid) || await isBlockedBy(toUid);
      if (blocked) return;
    }
    final DocumentReference<Map<String, dynamic>> ref = _db.collection('dms').doc(dmId);
    await ref.collection('messages').add(<String, dynamic>{
      'uid': _uid,
      'email': _email,
      'name': await myName(),
      'text': trimmed,
      'type': type,
      'mediaUrl': '',
      'mediaPath': mediaPath,
      'createdAt': FieldValue.serverTimestamp(),
    });
    final Map<String, dynamic> thread = <String, dynamic>{
      'members': <String>[_uid, toUid],
      'emails.$_uid': _email,
      'lastMessage': trimmed.isEmpty ? '📎 مرفق' : trimmed,
      'updatedAt': FieldValue.serverTimestamp(),
      'unread.$toUid': FieldValue.increment(1),
      'unread.$_uid': 0,
    };
    if (toEmail.isNotEmpty) thread['emails.$toUid'] = toEmail;
    await ref.set(thread, SetOptions(merge: true));
    if (toUid.isNotEmpty) {
      unawaited(notifyUser(toUid, trimmed.isEmpty ? '📎 مرفق' : trimmed, 'dm'));
    }
  }

  static Stream<List<DmThread>> dmThreads() {
    if (_uid.isEmpty) return Stream<List<DmThread>>.value(const <DmThread>[]);
    return _db
        .collection('dms')
        .where('members', arrayContains: _uid)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> s) {
      final List<DmThread> list = s.docs.map((QueryDocumentSnapshot<Map<String, dynamic>> d) {
        final Map<String, dynamic> data = d.data();
        final Map<String, dynamic> unread = (data['unread'] ?? <String, dynamic>{}) as Map<String, dynamic>;
        return DmThread(
          id: d.id,
          members: List<String>.from((data['members'] ?? <String>[]) as List<dynamic>),
          lastMessage: (data['lastMessage'] ?? '') as String,
          updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
          unread: (unread[_uid] as num?)?.toInt() ?? 0,
        );
      }).toList();
      list.sort((DmThread a, DmThread b) {
        final DateTime ad = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final DateTime bd = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bd.compareTo(ad);
      });
      return list;
    });
  }

  static Stream<int> dmUnreadTotal() {
    return dmThreads().map((List<DmThread> l) => l.fold<int>(0, (int a, DmThread t) => a + t.unread));
  }

  static Future<void> markDmRead(String dmId) async {
    try {
      await _db.collection('dms').doc(dmId).set(<String, dynamic>{
        'unread.$_uid': 0,
        'reads.$_uid': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  static Future<void> setDmTyping(String dmId) async {
    try {
      await _db.collection('dms').doc(dmId).set(<String, dynamic>{
        'typing.$_uid': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  static Stream<bool> dmOtherTyping(String dmId, String otherUid) {
    return _db.collection('dms').doc(dmId).snapshots().map((DocumentSnapshot<Map<String, dynamic>> d) {
      final Map<String, dynamic> typing = (d.data()?['typing'] ?? <String, dynamic>{}) as Map<String, dynamic>;
      final DateTime? at = (typing[otherUid] as Timestamp?)?.toDate();
      return at != null && DateTime.now().difference(at).inSeconds < 6;
    });
  }

  static Stream<DateTime?> dmOtherRead(String dmId, String otherUid) {
    return _db.collection('dms').doc(dmId).snapshots().map((DocumentSnapshot<Map<String, dynamic>> d) {
      final Map<String, dynamic> reads = (d.data()?['reads'] ?? <String, dynamic>{}) as Map<String, dynamic>;
      return (reads[otherUid] as Timestamp?)?.toDate();
    });
  }

  // ---------------- حظر وإبلاغ ----------------

  static Future<void> blockUser(String targetUid) async {
    await _db.collection('users').doc(_uid).collection('blocks').doc(targetUid).set(<String, dynamic>{
      'createdAt': FieldValue.serverTimestamp(),
      'email': _email,
    });
  }

  static Future<void> unblockUser(String targetUid) async {
    await _db.collection('users').doc(_uid).collection('blocks').doc(targetUid).delete();
  }

  static Stream<bool> hasBlocked(String targetUid) {
    return _db
        .collection('users')
        .doc(_uid)
        .collection('blocks')
        .doc(targetUid)
        .snapshots()
        .map((DocumentSnapshot<Map<String, dynamic>> d) => d.exists);
  }

  /// أنا حاجب المستخدم ده؟
  static Future<bool> iBlocked(String targetUid) async {
    if (_uid.isEmpty || targetUid.isEmpty) return false;
    try {
      final DocumentSnapshot<Map<String, dynamic>> d =
          await _db.collection('users').doc(_uid).collection('blocks').doc(targetUid).get();
      return d.exists;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isBlockedBy(String targetUid) async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> d =
          await _db.collection('users').doc(targetUid).collection('blocks').doc(_uid).get();
      return d.exists;
    } catch (_) {
      return false;
    }
  }

  static Future<void> reportUser({
    required String reportedUid,
    required String reportedEmail,
    String messageId = '',
    String text = '',
    String reason = '',
  }) async {
    await _db.collection('reports').add(<String, dynamic>{
      'reporterUid': _uid,
      'reporterEmail': _email,
      'reportedUid': reportedUid,
      'reportedEmail': reportedEmail,
      'messageId': messageId,
      'text': text,
      'reason': reason,
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------------- إشعار ----------------

  static Future<void> notifyUser(String toUid, String body, String kind) async {
    try {
      final User? u = FirebaseAuth.instance.currentUser;
      if (u == null) return;
      final String? idToken = await u.getIdToken();
      if (idToken == null) return;
      await _postNotify(toUid, body, kind, idToken);
      // نسخة داخل التطبيق عشان تفضل موجودة بعد ما الـpush يختفي.
      if (kind != 'comment') {
        try {
          await _db.collection('notifications').add(<String, dynamic>{
            'toUid': toUid,
            'type': kind == 'dm' ? 'message' : 'comment',
            'fromUid': _uid,
            'fromName': await myName(),
            'text': body,
            'targetType': 'none',
            'targetId': '',
            'targetTitle': '',
            'read': false,
            'createdAt': FieldValue.serverTimestamp(),
          });
        } catch (_) {}
      }
    } catch (_) {}
  }

  static Future<void> _postNotify(String toUid, String body, String kind, String idToken) async {
    final NotifyTransport transport = NotifyTransport();
    await transport.send(toUid: toUid, body: body, kind: kind, idToken: idToken);
  }

  // ---------------- دعم الإدارة (الشات القديم) ----------------

  static Stream<List<ChatMessage>> messages(String uid) {
    return _db
        .collection('chats')
        .doc(uid)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .limit(200)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> s) =>
            s.docs.map(ChatMessage.fromDoc).toList());
  }

  static Future<void> send({
    required String uid,
    required String email,
    required String text,
    bool fromAdmin = false,
  }) async {
    final DocumentReference<Map<String, dynamic>> chatRef = _db.collection('chats').doc(uid);
    await chatRef.collection('messages').add(<String, dynamic>{
      'text': text,
      'fromAdmin': fromAdmin,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await chatRef.set(<String, dynamic>{
      'email': email,
      'lastMessage': text,
      'updatedAt': FieldValue.serverTimestamp(),
      'lastFromAdmin': fromAdmin,
    }, SetOptions(merge: true));
    if (fromAdmin) {
      unawaited(notifyUser(uid, text, 'admin'));
    }
  }

  static Stream<List<ChatThread>> threads() {
    return _db.collection('chats').snapshots().map((QuerySnapshot<Map<String, dynamic>> s) {
      final List<ChatThread> list = s.docs.map(ChatThread.fromDoc).toList();
      list.sort((ChatThread a, ChatThread b) {
        final DateTime ad = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final DateTime bd = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bd.compareTo(ad);
      });
      return list;
    });
  }

  static Future<void> submitPayment({
    required String uid,
    required String email,
    required Plan plan,
    required String screenshotBase64,
  }) async {
    await _db.collection('payments').add(<String, dynamic>{
      'uid': uid,
      'email': email,
      'planId': plan.id,
      'amount': plan.amount,
      'days': plan.days,
      'screenshot': screenshotBase64,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// وضع معاينة للاختبارات ولقطات الشاشة — من غير Firebase.
  static bool demoMode = false;

  static Stream<PaymentRequest?> myLatestPayment(String uid) {
    if (demoMode) return Stream<PaymentRequest?>.value(null);
    return _db
        .collection('payments')
        .where('uid', isEqualTo: uid)
        .limit(20)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> s) {
      if (s.docs.isEmpty) return null;
      final list = s.docs.map(PaymentRequest.fromDoc).toList();
      list.sort((a, b) {
        final ad = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bd = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bd.compareTo(ad);
      });
      return list.first;
    });
  }}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/comment_service.dart';
import '../services/content_service.dart';
import '../services/social_service.dart';
import '../theme.dart';

/// تبويب الأدمن: كل التعليقات من كل الفيديوهات والمنشورات،
/// باسم صاحب التعليق واسم المحتوى، مع حذف وعلامة «جديد».
class AdminCommentsTab extends StatefulWidget {
  const AdminCommentsTab({super.key});

  @override
  State<AdminCommentsTab> createState() => _AdminCommentsTabState();
}

class _Row {
  final String id;
  final String parentType; // video | post
  final String parentId;
  final String uid;
  final String name;
  final String text;
  final DateTime? createdAt;
  const _Row({
    required this.id,
    required this.parentType,
    required this.parentId,
    required this.uid,
    required this.name,
    required this.text,
    required this.createdAt,
  });
}

class _AdminCommentsTabState extends State<AdminCommentsTab> {
  DateTime _seenUntil = DateTime.fromMillisecondsSinceEpoch(0);
  bool _loadedMarker = false;
  final Map<String, String> _titles = <String, String>{};
  List<_Row> _rows = const <_Row>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _loadMarker() async {
    try {
      final DocumentSnapshot<Map<String, dynamic>> d = await FirebaseFirestore.instance
          .collection('users')
          .doc(kAdminUid)
          .collection('meta')
          .doc('commentsSeen')
          .get();
      final Timestamp? ts = d.data()?['at'] as Timestamp?;
      if (ts != null) _seenUntil = ts.toDate();
    } catch (_) {}
  }

  Future<void> _saveMarker() async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(kAdminUid)
          .collection('meta')
          .doc('commentsSeen')
          .set(<String, dynamic>{'at': FieldValue.serverTimestamp()}, SetOptions(merge: true));
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (!_loadedMarker) {
        await _loadMarker();
        _loadedMarker = true;
      }
      final QuerySnapshot<Map<String, dynamic>> snap =
          await FirebaseFirestore.instance.collectionGroup('comments').limit(300).get();
      final List<_Row> rows = <_Row>[];
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in snap.docs) {
        final Map<String, dynamic> data = d.data();
        final String parentType =
            (d.reference.parent.parent?.parent.id == 'posts') ? 'post' : 'video';
        final String parentId = d.reference.parent.parent?.id ?? '';
        rows.add(_Row(
          id: d.id,
          parentType: parentType,
          parentId: parentId,
          uid: (data['uid'] ?? '').toString(),
          name: (data['name'] ?? '').toString().trim(),
          text: (data['text'] ?? '').toString(),
          createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
        ));
      }
      rows.sort((_Row a, _Row b) => (b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0))
          .compareTo(a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0)));
      for (final _Row r in rows) {
        if (_titles.containsKey(r.parentId)) continue;
        if (r.parentType == 'video') {
          final VideoItem? v = await ContentService.videoById(r.parentId);
          _titles[r.parentId] = v?.title ?? '';
        } else {
          final PostItem? p = await SocialService.postById(r.parentId);
          _titles[r.parentId] = (p?.text.isNotEmpty ?? false)
              ? p!.text
              : tr('منشور');
        }
      }
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _loading = false;
      });
      await _saveMarker();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = tr('مش قادر يجيب التعليقات') + ': $e';
        _loading = false;
      });
    }
  }

  Future<void> _delete(_Row r) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: C.card,
        title: Text(tr('حذف التعليق؟'), style: const TextStyle(color: C.text, fontSize: 16)),
        content: Text(r.text, style: const TextStyle(color: C.muted, fontSize: 13)),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('إلغاء'))),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tr('حذف'), style: const TextStyle(color: Color(0xFFFF5A5A))),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      if (r.parentType == 'video') {
        await CommentService.delete(r.parentId, r.id);
      } else {
        await SocialService.deleteComment(r.parentId, r.id);
      }
      if (!mounted) return;
      setState(() => _rows = _rows.where((_Row x) => x.id != r.id).toList());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${tr('مش قادر يحذف')}: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: C.orange));
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
              const SizedBox(height: 12),
              TextButton(onPressed: _load, child: Text(tr('جرّب تاني'))),
            ],
          ),
        ),
      );
    }
    if (_rows.isEmpty) {
      return Center(child: Text(tr('مفيش تعليقات لسه'), style: const TextStyle(color: C.muted)));
    }
    return RefreshIndicator(
      color: C.orange,
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        itemCount: _rows.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (BuildContext context, int i) {
          final _Row r = _rows[i];
          final bool isNew = r.createdAt != null && r.createdAt!.isAfter(_seenUntil);
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isNew ? C.card2 : C.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: isNew ? C.orange.withValues(alpha: 0.5) : C.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        r.name.isEmpty ? tr('مستخدم') : r.name,
                        style: const TextStyle(
                          color: C.text,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (isNew)
                      Container(
                        margin: const EdgeInsets.only(left: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: C.orange,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          tr('جديد'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    IconButton(
                      onPressed: () => _delete(r),
                      icon: const Icon(Icons.delete_outline_rounded,
                          color: Color(0xFFFF5A5A), size: 19),
                      tooltip: tr('حذف'),
                    ),
                  ],
                ),
                Text(r.text, style: const TextStyle(color: C.text, fontSize: 13.5)),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    Icon(
                      r.parentType == 'video' ? Icons.play_circle_outline : Icons.article_outlined,
                      size: 14,
                      color: C.muted,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        _titles[r.parentId] ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: C.muted, fontSize: 11.5),
                      ),
                    ),
                    Text(timeAgo(r.createdAt),
                        style: const TextStyle(color: C.muted, fontSize: 11)),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../l10n.dart';
import '../services/chat_service.dart';
import '../theme.dart';

/// مين عمل لايك على فيديو أو صورة — قايمة أسماء زي فيسبوك/انستجرام.
Future<void> showLikesSheet(
  BuildContext context, {
  required String contentId,
  required String title,
  required String meUid,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: C.card,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (BuildContext ctx) => _LikesSheet(contentId: contentId, title: title, meUid: meUid),
  );
}

class _LikesSheet extends StatefulWidget {
  final String contentId;
  final String title;
  final String meUid;
  const _LikesSheet({required this.contentId, required this.title, required this.meUid});

  @override
  State<_LikesSheet> createState() => _LikesSheetState();
}

class _LikesSheetState extends State<_LikesSheet> {
  bool _loading = true;
  List<MapEntry<String, DateTime?>> _likers = <MapEntry<String, DateTime?>>[];
  final Map<String, String> _names = <String, String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final QuerySnapshot<Map<String, dynamic>> q = await FirebaseFirestore.instance
          .collection('likes')
          .where('videoId', isEqualTo: widget.contentId)
          .limit(200)
          .get();
      final List<MapEntry<String, DateTime?>> rows = q.docs.map((DocumentSnapshot<Map<String, dynamic>> d) {
        final Map<String, dynamic> data = d.data() ?? <String, dynamic>{};
        final String uid = (data['uid'] ?? '').toString();
        final DateTime? at = (data['createdAt'] as Timestamp?)?.toDate();
        return MapEntry<String, DateTime?>(uid, at);
      }).where((MapEntry<String, DateTime?> e) => e.key.isNotEmpty).toList();
      rows.sort((MapEntry<String, DateTime?> a, MapEntry<String, DateTime?> b) =>
          (b.value ?? DateTime.fromMillisecondsSinceEpoch(0))
              .compareTo(a.value ?? DateTime.fromMillisecondsSinceEpoch(0)));
      await Future.wait(rows.map((MapEntry<String, DateTime?> e) async {
        if (_names.containsKey(e.key)) return;
        try {
          final DocumentSnapshot<Map<String, dynamic>> doc =
              await FirebaseFirestore.instance.collection('publicReads').doc(e.key).get();
          final String name = (doc.data()?['name'] ?? '').toString().trim();
          _names[e.key] = name.isNotEmpty ? name : ChatMsg.defaultNameFor(e.key);
        } catch (_) {
          _names[e.key] = ChatMsg.defaultNameFor(e.key);
        }
      }));
      if (!mounted) return;
      setState(() {
        _likers = rows;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.favorite_rounded, color: Color(0xFFFF4B6B), size: 20),
                const SizedBox(width: 8),
                Text(
                  _loading ? tr('اللايكات') : '${tr('عملوا لايك')} (${_likers.length})',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: C.muted, size: 20),
                ),
              ],
            ),
            if (widget.title.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  widget.title.trim(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: C.muted, fontSize: 12.5),
                ),
              ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator(color: C.orange)),
              )
            else if (_likers.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 26),
                child: Column(
                  children: <Widget>[
                    const Icon(Icons.favorite_border_rounded, size: 40, color: C.muted),
                    const SizedBox(height: 8),
                    Text(tr('مفيش لايكات لسه — كن أول واحد'),
                        style: const TextStyle(color: C.muted, fontSize: 13)),
                  ],
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 380),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _likers.length,
                  separatorBuilder: (BuildContext c, int i) => const Divider(color: C.line, height: 1),
                  itemBuilder: (BuildContext context, int i) {
                    final String uid = _likers[i].key;
                    final String name = _names[uid] ?? ChatMsg.defaultNameFor(uid);
                    final bool mine = uid == widget.meUid;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        radius: 16,
                        backgroundColor: C.card2,
                        child: Text(
                          name.isNotEmpty ? name.substring(0, 1) : '?',
                          style: const TextStyle(fontSize: 13, color: C.text),
                        ),
                      ),
                      title: Text(
                        mine ? '$name (${tr('أنت')})' : name,
                        style: const TextStyle(fontSize: 13.5, color: C.text),
                      ),
                      trailing: mine
                          ? Text(tr('أنت'), style: const TextStyle(fontSize: 11, color: C.orange))
                          : null,
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/chat_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'dm_screen.dart';

/// دليل الأعضاء — من هنا أي مشترك يفتح محادثة خاصة مع مشترك تاني.
class MembersScreen extends StatefulWidget {
  final AppUser user;
  const MembersScreen({super.key, required this.user});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _Member {
  final String uid;
  final String name;
  final String email;
  const _Member(this.uid, this.name, this.email);
}

class _MembersScreenState extends State<MembersScreen> {
  final TextEditingController _q = TextEditingController();
  String _filter = '';
  bool _opening = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _open(_Member m) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final String dmId = await ChatService.ensureDm(m.uid, otherEmail: m.email);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DmScreen(
            user: widget.user,
            dmId: dmId,
            otherUid: m.uid,
            otherEmail: m.email,
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('مش قادر أفتح المحادثة — جرّب تاني'))),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(tr('الأعضاء'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _q,
              onChanged: (String v) => setState(() => _filter = v.trim()),
              style: const TextStyle(fontSize: 13.5),
              decoration: InputDecoration(
                hintText: tr('دوّر على اسم'),
                hintStyle: const TextStyle(fontSize: 13, color: C.muted),
                prefixIcon: const Icon(Icons.search_rounded, size: 19, color: C.muted),
                filled: true,
                fillColor: C.card,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('publicReads')
                  .limit(300)
                  .snapshots(),
              builder: (BuildContext context, AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> snap) {
                if (snap.hasError) {
                  return Center(child: Text(tr('مش قادر أجيب الأعضاء'), style: const TextStyle(color: C.muted)));
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator(color: C.orange));
                }
                final List<_Member> all = snap.data!.docs
                    .map((QueryDocumentSnapshot<Map<String, dynamic>> d) {
                      final Map<String, dynamic> data = d.data();
                      final String n = (data['name'] ?? '').toString().trim();
                      return _Member(
                        d.id,
                        n.isEmpty ? ChatMsg.defaultNameFor(d.id) : n,
                        (data['email'] ?? '').toString(),
                      );
                    })
                    .where((_Member m) => m.uid != widget.user.uid)
                    .toList();
                all.sort((_Member a, _Member b) => a.name.compareTo(b.name));
                final List<_Member> list = _filter.isEmpty
                    ? all
                    : all.where((_Member m) => m.name.toLowerCase().contains(_filter.toLowerCase())).toList();
                if (list.isEmpty) {
                  return Center(
                    child: Text(tr('مفيش أعضاء لسه'), style: const TextStyle(color: C.muted, fontSize: 13)),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, color: C.line),
                  itemBuilder: (BuildContext context, int i) {
                    final _Member m = list[i];
                    return ListTile(
                      onTap: () => _open(m),
                      leading: CircleAvatar(
                        backgroundColor: C.card,
                        child: Text(
                          (m.name.isNotEmpty ? m.name.substring(0, 1) : '؟').toUpperCase(),
                          style: const TextStyle(fontSize: 13, color: C.orange),
                        ),
                      ),
                      title: Text(m.name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      subtitle: Text(tr('عضو في احتواء'), style: const TextStyle(fontSize: 11, color: C.muted)),
                      trailing: const Icon(Icons.chat_bubble_outline_rounded, size: 19, color: C.orange),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

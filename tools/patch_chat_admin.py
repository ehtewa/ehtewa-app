import os
os.chdir('/workspace/ehtewa')

# ---------- admin: reports tab + private chat toggle ----------
p = 'lib/screens/admin_screen.dart'
s = open(p).read()

if '_ReportsTab' not in s:
    s = s.replace("late final TabController _tab = TabController(length: 6, vsync: this);",
                  "late final TabController _tab = TabController(length: 7, vsync: this);")
    s = s.replace("""            Tab(text: L.of(context).t('admin_invites')),""",
"""            Tab(text: L.of(context).t('admin_invites')),
            Tab(text: tr('البلاغات')),""")
    s = s.replace("""          _InvitesTab(),
          _SettingsTab(),""","""          _InvitesTab(),
          _ReportsTab(),
          _SettingsTab(),""")

    s += '''

class _ReportsTab extends StatelessWidget {
  const _ReportsTab();

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('reports')
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots(),
      builder: (BuildContext context, AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> snap) {
        final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs =
            snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Text(tr('بلاغات المستخدمين'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            if (snap.connectionState == ConnectionState.waiting)
              const Center(child: CircularProgressIndicator(color: C.orange))
            else if (docs.isEmpty)
              EmptyState(title: tr('مفيش بلاغات'), subtitle: tr('أي بلاغ من المستخدمين هيظهر هنا'), icon: Icons.flag_outlined)
            else
              for (final QueryDocumentSnapshot<Map<String, dynamic>> d in docs)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: C.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: C.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${d.data()['reporterEmail'] ?? ''} → ${d.data()['reportedEmail'] ?? ''}',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                      if ((d.data()['text'] ?? '') != '')
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '«${d.data()['text']}»',
                            style: const TextStyle(fontSize: 12, color: C.muted, height: 1.6),
                          ),
                        ),
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          Text(
                            (d.data()['status'] ?? 'open') == 'open' ? tr('مفتوح') : tr('اتقفل'),
                            style: TextStyle(fontSize: 11, color: (d.data()['status'] ?? 'open') == 'open' ? C.orange : C.muted),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () => d.reference.update(<String, dynamic>{'status': 'closed'}),
                            child: Text(tr('إغلاق البلاغ'), style: const TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
          ],
        );
      },
    );
  }
}
'''
    s = s.replace("import '../services/share_service.dart';",
                  "import 'package:cloud_firestore/cloud_firestore.dart';\n\nimport '../services/share_service.dart';")
    open(p, 'w').write(s)
    print('admin reports ok')

# ---------- settings: private chat toggle ----------
s = open(p).read()
if 'privateChatEnabled' not in s:
    s = s.replace("  final _shareMessage = TextEditingController();",
                  "  bool _privateChat = true;\n  final _shareMessage = TextEditingController();")
    s = s.replace("        _shareMessage.text = ((v['shareMessage'] ?? '') as String).trim().isEmpty",
                  "        _privateChat = (v['privateChatEnabled'] ?? true) as bool;\n        _shareMessage.text = ((v['shareMessage'] ?? '') as String).trim().isEmpty")
    s = s.replace("        'shareMessage': _shareMessage.text.trim(),",
                  "        'privateChatEnabled': _privateChat,\n        'shareMessage': _shareMessage.text.trim(),")
    s = s.replace("""        const SizedBox(height: 12),
        AppField(
          label: tr('نص رسالة المشاركة'),""",
"""        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: C.orange,
          value: _privateChat,
          onChanged: (bool v) => setState(() => _privateChat = v),
          title: Text(tr('الشات الخاص مفعّل'), style: const TextStyle(fontSize: 13)),
          subtitle: Text(
            tr('لو قفلته، المستخدمين مش هيقدروا يبعتوا رسايل خاصة لبعض'),
            style: const TextStyle(fontSize: 11, color: C.muted),
          ),
        ),
        const SizedBox(height: 12),
        AppField(
          label: tr('نص رسالة المشاركة'),""")
    open(p, 'w').write(s)
    print('settings toggle ok')

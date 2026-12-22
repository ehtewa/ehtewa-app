import os
os.chdir('/workspace/ehtewa')

# ---------- 1) l10n: add entries into _ar2en ----------
p = 'lib/l10n.dart'
s = open(p).read()
if "'شارك التطبيق'" not in s:
    marker = "};\n\nconst Map<String, Map<String, String>> _table = {"
    assert marker in s
    adds = {
        'شارك التطبيق': 'Share the app',
        'شارك احتواء مع صحابك': 'Share Ehtewa with friends',
        'شارك': 'Share',
        'نص رسالة المشاركة': 'Share message',
        'لينك تحميل التطبيق': 'App download link',
    }
    block = ''.join("  '%s': '%s',\n" % (k, v) for k, v in adds.items())
    s = s.replace(marker, block + marker, 1)
    open(p, 'w').write(s)
    print('l10n ok')
else:
    print('l10n already')

# ---------- 2) home screen: share ----------
p = 'lib/screens/home_screen.dart'
s = open(p).read()
if '_shareApp' not in s:
    s = s.replace("import '../services/invite_service.dart';",
                  "import '../services/invite_service.dart';\nimport '../services/share_service.dart';")
    s = s.replace("import 'package:flutter/material.dart';",
                  "import 'package:flutter/material.dart';\nimport 'package:flutter/services.dart';\nimport 'package:share_plus/share_plus.dart';")
    # add method before build
    idx = s.index("  @override\n  Widget build(BuildContext context) {")
    method = """  Future<void> _shareApp(BuildContext context) async {
    final L t = L.of(context);
    final String text = await ShareService.shareText(user.uid);
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t.t('share_app'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: C.card2,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: C.line),
                  ),
                  child: Text(text, style: const TextStyle(fontSize: 12.5, height: 1.7)),
                ),
                const SizedBox(height: 14),
                PrimaryButton(
                  label: t.t('share'),
                  icon: Icons.share_rounded,
                  onPressed: () async {
                    await SharePlus.instance.share(ShareParams(text: text));
                  },
                ),
                const SizedBox(height: 8),
                GhostButton(
                  label: t.t('copy'),
                  icon: Icons.copy_rounded,
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: text));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(t.t('copied'))),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

"""
    s = s[:idx] + method + s[idx:]

    # profile sheet button
    s = s.replace("""                GhostButton(
                  label: t.t('invite_code'),""",
"""                GhostButton(
                  label: t.t('share_app'),
                  icon: Icons.share_rounded,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _shareApp(context);
                  },
                ),
                const SizedBox(height: 10),
                GhostButton(
                  label: t.t('invite_code'),""")

    # home card before the New section
    s = s.replace("""              SectionHeader(title: tr('الجديد')""",
"""              GestureDetector(
                onTap: () => _shareApp(context),
                child: Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: C.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: C.line),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: C.card2,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.share_rounded, color: C.orange, size: 18),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          tr('شارك احتواء مع صحابك'),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        tr('شارك'),
                        style: const TextStyle(fontSize: 12.5, color: C.orange, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
              SectionHeader(title: tr('الجديد')""")
    open(p, 'w').write(s)
    print('home ok')
else:
    print('home already')

# ---------- 3) admin settings: share message + apk url ----------
p = 'lib/screens/admin_screen.dart'
s = open(p).read()
if 'shareMessage' not in s:
    s = s.replace("""  final _instapay = TextEditingController();
  final _whatsapp = TextEditingController();""",
"""  final _instapay = TextEditingController();
  final _whatsapp = TextEditingController();
  final _shareMessage = TextEditingController();
  final _apkUrl = TextEditingController();""")
    s = s.replace("""        _whatsapp.text = (v['whatsapp'] ?? '') as String;
        _loaded = true;""",
"""        _whatsapp.text = (v['whatsapp'] ?? '') as String;
        _shareMessage.text = ((v['shareMessage'] ?? '') as String).trim().isEmpty
            ? ShareService.defaultMessage
            : (v['shareMessage'] as String);
        _apkUrl.text = ((v['apkUrl'] ?? '') as String).trim().isEmpty
            ? ShareService.defaultApkUrl
            : (v['apkUrl'] as String);
        _loaded = true;""")
    s = s.replace("""    _instapay.dispose();
    _whatsapp.dispose();""",
"""    _instapay.dispose();
    _whatsapp.dispose();
    _shareMessage.dispose();
    _apkUrl.dispose();""")
    s = s.replace("""        'instapay': _instapay.text.trim(),
        'whatsapp': _whatsapp.text.trim(),""",
"""        'instapay': _instapay.text.trim(),
        'whatsapp': _whatsapp.text.trim(),
        'shareMessage': _shareMessage.text.trim(),
        'apkUrl': _apkUrl.text.trim(),""")
    s = s.replace("""        const SizedBox(height: 18),
        PrimaryButton(label: 'حفظ', loading: _saving, onPressed: _save),
        const SizedBox(height: 24),
        const Text(
          'ملاحظة: الفيديوهات بتتضاف بلينك مباشر (mp4) لحد ما نركب رفع الملفات.',
          style: TextStyle(fontSize: 11.5, color: C.muted, height: 1.7),
        ),""",
"""        const SizedBox(height: 12),
        AppField(
          label: L.of(context).t('share_message_label'),
          controller: _shareMessage,
          maxLines: 3,
        ),
        const SizedBox(height: 12),
        AppField(
          label: L.of(context).t('apk_link_label'),
          controller: _apkUrl,
        ),
        const SizedBox(height: 18),
        PrimaryButton(label: 'حفظ', loading: _saving, onPressed: _save),""")
    s = s.replace("import '../services/storage_service.dart';",
                  "import '../services/share_service.dart';\nimport '../services/storage_service.dart';")
    open(p, 'w').write(s)
    print('settings ok')
else:
    print('settings already')

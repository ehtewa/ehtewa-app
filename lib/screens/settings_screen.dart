
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/auth_service.dart';
import '../services/update_service.dart';
import '../services/chat_service.dart';
import '../services/invite_service.dart';
import '../services/share_service.dart';
import '../theme.dart';
import '../version.dart';
import '../widgets/ui.dart';
import 'admin_screen.dart';
import 'downloads_screen.dart';
import 'favorites_screen.dart';
import 'subscribe_screen.dart';

/// الإعدادات والحساب — مكان كل حاجة كانت في شيت الحساب.
class SettingsScreen extends StatelessWidget {
  final AppUser user;
  const SettingsScreen({super.key, required this.user});

  /// بيقارن رقم النسخة المثبتة بأحدث نسخة على صفحة التحميل.
  Future<void> _checkUpdate(BuildContext context) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) => const Center(child: CircularProgressIndicator(color: C.orange)),
    );
    final UpdateInfo? info = await UpdateService.check();
    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: C.card,
        title: Text(tr('تحديث التطبيق'), style: const TextStyle(fontSize: 16, color: C.text)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                info == null
                    ? tr('انت على أحدث نسخة')
                    : '${tr('فيه نسخة جديدة')}: ${info.version} (${info.build})',
                style: const TextStyle(color: C.muted, fontSize: 13.5),
              ),
              if (info != null && info.notes.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Text(tr('الجديد في النسخة دي'),
                    style: const TextStyle(fontSize: 12.5, color: C.text, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                ...info.notes.map((String n) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('• $n',
                          style: const TextStyle(fontSize: 12, color: C.muted, height: 1.6)),
                    )),
              ],
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(tr('إغلاق'))),
          if (info != null)
            TextButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await launchUrl(Uri.parse(info.url), mode: LaunchMode.externalApplication);
              },
              child: Text(tr('تحميل'), style: const TextStyle(color: C.orange)),
            ),
        ],
      ),
    );
  }


  Future<void> _editName(BuildContext ctx, String current) async {
    final TextEditingController ctrl = TextEditingController(text: current);
    final String? value = await showDialog<String>(
      context: ctx,
      builder: (BuildContext d) => AlertDialog(
        backgroundColor: C.card,
        title: Text(tr('اسمك في الشات'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 24,
          decoration: InputDecoration(hintText: tr('اكتب اسمك')),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(d).pop(), child: Text(tr('إلغاء'))),
          TextButton(
            onPressed: () => Navigator.of(d).pop(ctrl.text.trim()),
            child: Text(tr('حفظ'), style: const TextStyle(color: C.orange)),
          ),
        ],
      ),
    );
    if (value == null || value.isEmpty) return;
    try {
      await ChatService.setMyName(value);
    } catch (_) {}
  }

  Future<void> _redeemInvite(BuildContext context) async {
    final L t = L.of(context);
    final TextEditingController ctrl = TextEditingController();
    final String? code = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: C.card,
        title: Text(t.t('invite_code'), style: const TextStyle(fontSize: 16)),
        content: TextField(
          controller: ctrl,
          textCapitalization: TextCapitalization.characters,
          style: const TextStyle(fontSize: 16, letterSpacing: 2),
          decoration: const InputDecoration(hintText: 'ABC123'),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(t.t('cancel'))),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: Text(t.t('redeem')),
          ),
        ],
      ),
    );
    if (code == null || code.isEmpty) return;
    try {
      final int days = await InviteService.redeem(code);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${t.t('invite_ok')} ($days)')),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t.t('invite_bad'))),
      );
    }
  }

  Future<void> _shareApp(BuildContext context) async {
    final L t = L.of(context);
    final String text = await ShareService.shareText(user.uid);
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(tr('شارك التطبيق'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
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

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    final bool isAr = LangScope.codeOf(context) == 'ar';
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(tr('الإعدادات'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: C.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                FutureBuilder<String>(
                  future: ChatService.myName(),
                  builder: (BuildContext c, AsyncSnapshot<String> snap) {
                    final String nm = snap.data ?? tr('مستخدم');
                    return Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(nm, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        ),
                        TextButton(
                          onPressed: () => _editName(context, nm),
                          child: Text(tr('تعديل'), style: const TextStyle(fontSize: 12, color: C.orange)),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 4),
                Text(
                  user.isSubscriber
                      ? '${t.t('active_until')} ${user.daysLeft} ${t.t('days')}'
                      : t.t('not_subscribed'),
                  style: TextStyle(fontSize: 12.5, color: user.isSubscriber ? C.orange : C.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (!user.isSubscriber) ...<Widget>[
            PrimaryButton(
              label: t.t('subscribe_cta'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => SubscribeScreen(user: user)),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (user.isAdmin) ...<Widget>[
            PrimaryButton(
              label: t.t('admin_panel'),
              icon: Icons.admin_panel_settings_outlined,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => AdminScreen()),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: <Widget>[
              Text(t.t('language'), style: const TextStyle(fontSize: 12.5, color: C.muted)),
              const Spacer(),
              Pill(
                label: t.t('arabic'),
                selected: isAr,
                onTap: () => LangScope.controllerOf(context)?.set('ar'),
              ),
              const SizedBox(width: 8),
              Pill(
                label: t.t('english'),
                selected: !isAr,
                onTap: () => LangScope.controllerOf(context)?.set('en'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          GhostButton(
            label: t.t('favorites'),
            icon: Icons.bookmark_border_rounded,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => FavoritesScreen(user: user)),
            ),
          ),
          const SizedBox(height: 10),
          GhostButton(
            label: t.t('download'),
            icon: Icons.download_rounded,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => DownloadsScreen(user: user)),
            ),
          ),
          const SizedBox(height: 10),
          GhostButton(
            label: tr('شارك التطبيق'),
            icon: Icons.share_rounded,
            onPressed: () => _shareApp(context),
          ),
          const SizedBox(height: 10),
          GhostButton(
            label: t.t('invite_code'),
            icon: Icons.confirmation_number_outlined,
            onPressed: () => _redeemInvite(context),
          ),
          const SizedBox(height: 10),
          GhostButton(
            label: tr('تحقق من التحديث'),
            icon: Icons.system_update_alt_rounded,
            onPressed: () => _checkUpdate(context),
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              '${tr('الإصدار')} $kAppVersion ($kAppBuild)',
              style: const TextStyle(color: C.muted, fontSize: 11.5),
            ),
          ),
          const SizedBox(height: 10),
          GhostButton(
            label: t.t('sign_out'),
            icon: Icons.logout_rounded,
            onPressed: () async {
              await AuthService.signOut();
              if (context.mounted) Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
            },
          ),
        ],
      ),
    );
  }
}

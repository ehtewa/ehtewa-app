import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../services/invite_service.dart';
import '../services/share_service.dart';
import '../services/content_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'admin_screen.dart';
import 'downloads_screen.dart';
import 'favorites_screen.dart';
import 'subscribe_screen.dart';
import 'video_detail_screen.dart';

class HomeScreen extends StatelessWidget {
  final AppUser user;
  final ValueChanged<int> onOpenTab;
  const HomeScreen({super.key, required this.user, required this.onOpenTab});

  void _openVideo(BuildContext context, VideoItem v) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => VideoDetailScreen(user: user, video: v)),
    );
  }

  void _openSubscribe(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => SubscribeScreen(user: user)),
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

  void _openAccount(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        final L t = L.of(ctx);
        final bool isAr = LangScope.codeOf(ctx) == 'ar';
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.82),
            child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(color: C.line, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                SizedBox(height: 18),
                FutureBuilder<String>(
                  future: ChatService.myName(),
                  builder: (BuildContext c, AsyncSnapshot<String> snap) {
                    final String nm = snap.data ?? tr('مستخدم');
                    return Row(
                      children: [
                        Expanded(
                          child: Text(nm, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                        ),
                        TextButton(
                          onPressed: () => _editName(ctx, nm),
                          child: Text(tr('تعديل'), style: const TextStyle(fontSize: 12, color: C.orange)),
                        ),
                      ],
                    );
                  },
                ),
                SizedBox(height: 6),
                Text(
                  user.isSubscriber
                      ? '${t.t('active_until')} ${user.daysLeft} ${t.t('days')}'
                      : t.t('not_subscribed'),
                  style: TextStyle(fontSize: 12.5, color: user.isSubscriber ? C.orange : C.muted),
                ),
                if (user.isAdmin) ...[
                  SizedBox(height: 10),
                  PrimaryButton(
                    label: t.t('admin_panel'),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => AdminScreen()),
                      );
                    },
                  ),
                ],
                SizedBox(height: 18),
                if (!user.isSubscriber)
                  PrimaryButton(
                    label: t.t('subscribe_cta'),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _openSubscribe(context);
                    },
                  ),
                SizedBox(height: 12),
                Row(
                  children: [
                    Text(t.t('language'), style: TextStyle(fontSize: 12.5, color: C.muted)),
                    Spacer(),
                    Pill(
                      label: t.t('arabic'),
                      selected: isAr,
                      onTap: () => LangScope.controllerOf(ctx)?.set('ar'),
                    ),
                    SizedBox(width: 8),
                    Pill(
                      label: t.t('english'),
                      selected: !isAr,
                      onTap: () => LangScope.controllerOf(ctx)?.set('en'),
                    ),
                  ],
                ),
                SizedBox(height: 12),
                GhostButton(
                  label: t.t('favorites'),
                  icon: Icons.bookmark_border_rounded,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => FavoritesScreen(user: user)),
                    );
                  },
                ),
                SizedBox(height: 10),
                GhostButton(
                  label: t.t('download'),
                  icon: Icons.download_rounded,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => DownloadsScreen(user: user)),
                    );
                  },
                ),
                SizedBox(height: 10),
                GhostButton(
                  label: tr('شارك التطبيق'),
                  icon: Icons.share_rounded,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _shareApp(context);
                  },
                ),
                const SizedBox(height: 10),
                GhostButton(
                  label: t.t('invite_code'),
                  icon: Icons.confirmation_number_outlined,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _redeemInvite(context);
                  },
                ),
                SizedBox(height: 10),
                GhostButton(
                  label: t.t('sign_out'),
                  icon: Icons.logout_rounded,
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    await AuthService.signOut();
                  },
                ),
              ],
            ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _redeemInvite(BuildContext context) async {
    final L t = L.of(context);
    final TextEditingController ctrl = TextEditingController();
    final String? code = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: C.card,
        title: Text(t.t('invite_code'), style: TextStyle(fontSize: 16)),
        content: TextField(
          controller: ctrl,
          textCapitalization: TextCapitalization.characters,
          style: TextStyle(fontSize: 16, letterSpacing: 2),
          decoration: InputDecoration(hintText: 'ABC123'),
        ),
        actions: [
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
    return StreamBuilder<List<VideoItem>>(
      stream: ContentService.videos(),
      builder: (BuildContext context, AsyncSnapshot<List<VideoItem>> snap) {
        final videos = snap.data ?? <VideoItem>[];
        final fresh = videos.take(2).toList();
        final popular = <VideoItem>[...videos]..sort((VideoItem a, VideoItem b) => b.views.compareTo(a.views));
        return RefreshIndicator(
          color: C.orange,
          backgroundColor: C.card,
          onRefresh: () async {},
          child: ListView(
            padding: EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(tr('الإشعارات هتتضاف في التحديث الجاي.'))),
                        );
                      },
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: C.card,
                          shape: BoxShape.circle,
                          border: Border.all(color: C.line),
                        ),
                        child: Icon(Icons.notifications_none_rounded, color: C.text, size: 20),
                      ),
                    ),
                    SizedBox(width: 10),
                    GestureDetector(
                      onTap: () => _openAccount(context),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: C.card2,
                          shape: BoxShape.circle,
                          border: Border.all(color: C.line),
                        ),
                        child: Center(
                          child: Text(
                            user.email.isEmpty ? tr('؟') : user.email.substring(0, 1).toUpperCase(),
                            style: TextStyle(color: C.orange, fontWeight: FontWeight.w700, fontSize: 16),
                          ),
                        ),
                      ),
                    ),
                    Spacer(),
                    Row(
                      children: [
                        Text(tr('احتواء'), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                        SizedBox(width: 5),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(color: C.orange, shape: BoxShape.circle),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 18, 16, 2),
                child: Text(tr('أهلًا بيك في احتواء'), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 2, 16, 8),
                child: Text(
                  tr('جديد النهاردة جاهز... ابدأ من هنا'),
                  style: TextStyle(color: C.muted, fontSize: 12.5),
                ),
              ),
              GestureDetector(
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
              SectionHeader(title: tr('الجديد'), actionLabel: tr('الكل'), onAction: () => onOpenTab(1)),
              if (snap.connectionState == ConnectionState.waiting)
                Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator(color: C.orange)),
                )
              else if (fresh.isEmpty)
                EmptyState(
                  title: tr('مفيش فيديوهات لسه'),
                  subtitle: tr('أول ما محتوى ينزل هيظهر هنا.'),
                )
              else
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (int i = 0; i < fresh.length; i++) ...[
                        if (i > 0) SizedBox(width: 12),
                        Expanded(
                          child: VideoTile(
                            video: fresh[i],
                            locked: !fresh[i].isFree && !user.isSubscriber && !user.isAdmin,
                            onTap: () => _openVideo(context, fresh[i]),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              SizedBox(height: 16),
              SizedBox(height: 10),
              SectionHeader(title: tr('الأكثر مشاهدة'), actionLabel: tr('الكل'), onAction: () => onOpenTab(1)),
              for (final VideoItem v in popular.take(6))
                VideoRow(
                  video: v,
                  locked: !v.isFree && !user.isSubscriber && !user.isAdmin,
                  onTap: () => _openVideo(context, v),
                ),
            ],
          ),
        );
      },
    );
  }
}

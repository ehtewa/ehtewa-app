import 'package:flutter/material.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/auth_service.dart';
import '../services/invite_service.dart';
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

  void _openAccount(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        final L t = L.of(ctx);
        final bool isAr = LangScope.codeOf(ctx) == 'ar';
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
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
                const SizedBox(height: 18),
                Text(user.email, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(
                  user.isSubscriber
                      ? '${t.t('active_until')} ${user.daysLeft} ${t.t('days')}'
                      : t.t('not_subscribed'),
                  style: TextStyle(fontSize: 12.5, color: user.isSubscriber ? C.orange : C.muted),
                ),
                const SizedBox(height: 18),
                if (!user.isSubscriber)
                  PrimaryButton(
                    label: t.t('subscribe_cta'),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _openSubscribe(context);
                    },
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(t.t('language'), style: const TextStyle(fontSize: 12.5, color: C.muted)),
                    const Spacer(),
                    Pill(
                      label: t.t('arabic'),
                      selected: isAr,
                      onTap: () => LangScope.controllerOf(ctx)?.set('ar'),
                    ),
                    const SizedBox(width: 8),
                    Pill(
                      label: t.t('english'),
                      selected: !isAr,
                      onTap: () => LangScope.controllerOf(ctx)?.set('en'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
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
                const SizedBox(height: 10),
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
                const SizedBox(height: 10),
                GhostButton(
                  label: t.t('invite_code'),
                  icon: Icons.confirmation_number_outlined,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _redeemInvite(context);
                  },
                ),
                if (user.isAdmin) ...[
                  const SizedBox(height: 10),
                  GhostButton(
                    label: t.t('admin_panel'),
                    icon: Icons.admin_panel_settings_outlined,
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const AdminScreen()),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 10),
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
        title: Text(t.t('invite_code'), style: const TextStyle(fontSize: 16)),
        content: TextField(
          controller: ctrl,
          textCapitalization: TextCapitalization.characters,
          style: const TextStyle(fontSize: 16, letterSpacing: 2),
          decoration: const InputDecoration(hintText: 'ABC123'),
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

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<VideoItem>>(
      stream: ContentService.videos(),
      builder: (BuildContext context, AsyncSnapshot<List<VideoItem>> snap) {
        final videos = snap.data ?? const <VideoItem>[];
        final fresh = videos.take(2).toList();
        final popular = <VideoItem>[...videos]..sort((VideoItem a, VideoItem b) => b.views.compareTo(a.views));
        return RefreshIndicator(
          color: C.orange,
          backgroundColor: C.card,
          onRefresh: () async {},
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('الإشعارات هتتضاف في التحديث الجاي.')),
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
                        child: const Icon(Icons.notifications_none_rounded, color: C.text, size: 20),
                      ),
                    ),
                    const SizedBox(width: 10),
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
                            user.email.isEmpty ? '؟' : user.email.substring(0, 1).toUpperCase(),
                            style: const TextStyle(color: C.orange, fontWeight: FontWeight.w700, fontSize: 16),
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        const Text('احتواء', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                        const SizedBox(width: 5),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(color: C.orange, shape: BoxShape.circle),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 18, 16, 2),
                child: Text('أهلًا بيك في احتواء', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 2, 16, 8),
                child: Text(
                  'جديد النهاردة جاهز... ابدأ من هنا',
                  style: TextStyle(color: C.muted, fontSize: 12.5),
                ),
              ),
              SectionHeader(title: 'الجديد', actionLabel: 'الكل', onAction: () => onOpenTab(1)),
              if (snap.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator(color: C.orange)),
                )
              else if (fresh.isEmpty)
                const EmptyState(
                  title: 'مفيش فيديوهات لسه',
                  subtitle: 'أول ما محتوى ينزل هيظهر هنا.',
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (int i = 0; i < fresh.length; i++) ...[
                        if (i > 0) const SizedBox(width: 12),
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
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () => onOpenTab(3),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16),
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
                  decoration: BoxDecoration(
                    gradient: kGradient,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('الچيم مع احتواء', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
                            const SizedBox(height: 4),
                            Text(
                              'برنامج ٧ أيام للمبتدئين، فيديو كل يوم',
                              style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.9)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: const Text('ابدأ', style: TextStyle(color: C.orange, fontWeight: FontWeight.w700, fontSize: 14)),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SectionHeader(title: 'الأكثر مشاهدة', actionLabel: 'الكل', onAction: () => onOpenTab(1)),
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

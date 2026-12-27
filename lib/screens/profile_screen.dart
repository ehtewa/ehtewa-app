import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/chat_media_service.dart';
import '../services/chat_service.dart';
import '../services/social_service.dart';
import '../theme.dart';
import '../widgets/social_ui.dart';
import '../widgets/ui.dart';
import 'dm_screen.dart';
import 'post_detail_screen.dart';
import 'settings_screen.dart';
import 'subscribe_screen.dart';

/// الصفحة الشخصية لأي مشترك: غلاف، صورة، بايو، متابعين، ومنشوراته.
class ProfileScreen extends StatefulWidget {
  final AppUser user;
  final String? uid; // null = صفحتي أنا

  const ProfileScreen({super.key, required this.user, this.uid});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _busy = false;

  String get _uid => widget.uid ?? widget.user.uid;
  bool get _mine => _uid == widget.user.uid;

  @override
  void initState() {
    super.initState();
    if (_mine) SocialService.ensureProfile();
  }

  Future<void> _edit(UserProfile? p) async {
    final TextEditingController name = TextEditingController(text: p?.name ?? '');
    final TextEditingController bio = TextEditingController(text: p?.bio ?? '');
    String avatar = p?.avatarPath ?? '';
    String cover = p?.coverPath ?? '';
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (BuildContext ctx) {
        return StatefulBuilder(builder: (BuildContext ctx, StateSetter setSheet) {
          Future<void> pickAvatar() async {
            final XFile? f = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 900, imageQuality: 85);
            if (f == null) return;
            setSheet(() => saving = true);
            try {
              avatar = await ChatMediaService.uploadImage(File(f.path));
            } catch (_) {}
            setSheet(() => saving = false);
          }

          Future<void> pickCover() async {
            final XFile? f = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 1400, imageQuality: 85);
            if (f == null) return;
            setSheet(() => saving = true);
            try {
              cover = await ChatMediaService.uploadImage(File(f.path));
            } catch (_) {}
            setSheet(() => saving = false);
          }

          Future<void> save() async {
            setSheet(() => saving = true);
            try {
              await SocialService.saveProfile(
                name: name.text,
                bio: bio.text,
                avatarPath: avatar,
                coverPath: cover,
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
            } catch (_) {
              setSheet(() => saving = false);
            }
          }

          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Center(
                      child: Text(tr('تعديل الصفحة'),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: <Widget>[
                        UserAvatar(avatarPath: avatar, name: name.text, size: 58),
                        const SizedBox(width: 12),
                        Expanded(
                          child: GhostButton(
                            label: tr('تغيير الصورة'),
                            icon: Icons.photo_camera_outlined,
                            onPressed: saving ? null : pickAvatar,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    GhostButton(
                      label: cover.isEmpty ? tr('إضافة غلاف') : tr('تغيير الغلاف'),
                      icon: Icons.image_outlined,
                      onPressed: saving ? null : pickCover,
                    ),
                    const SizedBox(height: 14),
                    AppField(label: tr('الاسم'), controller: name, hint: tr('اسمك اللي هيظهر')),
                    const SizedBox(height: 10),
                    AppField(label: tr('نبذة'), controller: bio, hint: tr('اكتب عن نفسك'), maxLines: 3),
                    const SizedBox(height: 16),
                    PrimaryButton(label: tr('حفظ'), loading: saving, onPressed: save),
                  ],
                ),
              ),
            ),
          );
        });
      },
    );
  }

  Future<void> _message(UserProfile? p) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final String dmId = await ChatService.ensureDm(_uid);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DmScreen(user: widget.user, dmId: dmId, otherUid: _uid),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('مش قادر أفتح المحادثة — جرّب تاني'))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openPost(PostItem p) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PostDetailScreen(user: widget.user, post: p)),
    );
  }

  Widget _stat(String label, Stream<int> value) {
    return Expanded(
      child: Column(
        children: <Widget>[
          StreamBuilder<int>(
            stream: value,
            builder: (BuildContext c, AsyncSnapshot<int> s) => Text(
              '${s.data ?? 0}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 11, color: C.muted)),
        ],
      ),
    );
  }

  Widget _tile(PostItem p) {
    return GestureDetector(
      onTap: () => _openPost(p),
      child: Container(
        color: C.card2,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (p.thumb.isNotEmpty)
              CachedNetworkImage(
                imageUrl: p.thumb,
                fit: BoxFit.cover,
                errorWidget: (BuildContext c, String u, Object e) =>
                    Container(decoration: BoxDecoration(gradient: thumbGradient(p.id.hashCode))),
              )
            else if (p.mediaPath.isNotEmpty && p.type != 'video')
              SignedImage(path: p.mediaPath, seed: p.id.hashCode)
            else
              Container(
                decoration: BoxDecoration(gradient: thumbGradient(p.id.hashCode)),
                padding: const EdgeInsets.all(8),
                child: Text(
                  p.text,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10.5, height: 1.4),
                ),
              ),
            if (p.type == 'video' || p.videoId.isNotEmpty)
              const Center(child: Icon(Icons.play_circle_fill_rounded, color: Colors.white70, size: 30)),
            Positioned(
              bottom: 4,
              right: 6,
              child: Row(
                children: <Widget>[
                  const Icon(Icons.favorite_rounded, size: 11, color: Colors.white70),
                  const SizedBox(width: 2),
                  Text('${p.likeCount}', style: const TextStyle(fontSize: 10, color: Colors.white70)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }


  /// حالة الاشتراك: باقي كام يوم، وتنبيه قبل ما يخلص.
  Widget _subscriptionCard() {
    final AppUser u = widget.user;
    final bool active = u.isSubscriber;
    final int days = u.daysLeft;
    final bool endingSoon = active && days <= 3;
    final Color accent = !active
        ? C.orange
        : (endingSoon ? const Color(0xFFFFC24B) : const Color(0xFF3DD68C));
    final String title;
    final String subtitle;
    if (!active) {
      title = tr('مش مشترك');
      subtitle = tr('اشترك عشان تشوف الفيديوهات والصور المخصصة للمشتركين.');
    } else if (endingSoon) {
      title = tr('اشتراكك هينتهي قريب');
      subtitle = '${tr('باقي')} $days ${tr('يوم')}';
    } else {
      title = tr('اشتراكك فعّال');
      subtitle = '${tr('باقي')} $days ${tr('يوم')}';
    }
    final DateTime? end = u.subscriptionEnd;
    final String endText = end == null
        ? ''
        : '${tr('بينتهي')} ${end.day}/${end.month}/${end.year}';
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 4, 18, 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: endingSoon || !active ? accent.withValues(alpha: 0.5) : C.line),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            !active
                ? Icons.lock_outline_rounded
                : (endingSoon ? Icons.warning_amber_rounded : Icons.verified_rounded),
            color: accent,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title,
                    style: TextStyle(color: accent, fontSize: 13.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  endText.isEmpty ? subtitle : '$subtitle · $endText',
                  style: const TextStyle(color: C.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          if (!active)
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => SubscribeScreen(user: widget.user)),
              ),
              child: Text(tr('اشترك'), style: const TextStyle(color: C.orange, fontSize: 13)),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(_mine ? tr('صفحتي') : tr('الصفحة الشخصية'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        actions: <Widget>[
          if (_mine)
            IconButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => SettingsScreen(user: widget.user)),
              ),
              icon: const Icon(Icons.menu_rounded, color: C.text),
            ),
        ],
      ),
      body: StreamBuilder<UserProfile?>(
        stream: SocialService.profileStream(_uid),
        builder: (BuildContext context, AsyncSnapshot<UserProfile?> psnap) {
          final UserProfile? p = psnap.data;
          final String name = p?.displayName ?? fallbackUserName(_uid);
          return StreamBuilder<List<PostItem>>(
            stream: SocialService.userPosts(_uid),
            builder: (BuildContext context, AsyncSnapshot<List<PostItem>> postsSnap) {
              final List<PostItem> posts = postsSnap.data ?? const <PostItem>[];
              return ListView(
                padding: const EdgeInsets.only(bottom: 30),
                children: <Widget>[
                  Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      Container(
                        height: 130,
                        decoration: BoxDecoration(
                          gradient: (p?.coverPath.isEmpty ?? true) ? kGradient : null,
                          color: (p?.coverPath.isEmpty ?? true) ? null : C.card2,
                        ),
                        child: (p?.coverPath.isEmpty ?? true)
                            ? null
                            : SignedImage(path: p!.coverPath),
                      ),
                      Positioned(
                        bottom: -34,
                        right: 18,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(color: C.bg, shape: BoxShape.circle),
                          child: UserAvatar(avatarPath: p?.avatarPath ?? '', name: name, size: 74),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 42),
                  if (_mine) _subscriptionCard(),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                              ),
                            ),
                            if (_uid == kAdminUid) ...<Widget>[
                              const SizedBox(width: 5),
                              const Icon(Icons.verified_rounded, size: 16, color: C.orange),
                            ],
                          ],
                        ),
                        if ((p?.bio ?? '').trim().isNotEmpty) ...<Widget>[
                          const SizedBox(height: 6),
                          Text(p!.bio, style: const TextStyle(fontSize: 12.5, height: 1.6, color: C.text)),
                        ],
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: C.card,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: C.line),
                          ),
                          child: Row(
                            children: <Widget>[
                              _stat(tr('منشور'), Stream<int>.value(posts.length)),
                              Container(width: 1, height: 26, color: C.line),
                              _stat(tr('متابع'), SocialService.followersCount(_uid)),
                              Container(width: 1, height: 26, color: C.line),
                              _stat(tr('يتابع'), SocialService.followingCount(_uid)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_mine)
                          GhostButton(
                            label: tr('تعديل الصفحة'),
                            icon: Icons.edit_outlined,
                            onPressed: () => _edit(p),
                          )
                        else
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: StreamBuilder<bool>(
                                  stream: SocialService.isFollowing(widget.user.uid, _uid),
                                  builder: (BuildContext c, AsyncSnapshot<bool> s) {
                                    final bool following = s.data ?? false;
                                    return following
                                        ? GhostButton(
                                            label: tr('متابَع'),
                                            icon: Icons.check_rounded,
                                            onPressed: () => SocialService.setFollow(_uid, false),
                                          )
                                        : PrimaryButton(
                                            label: tr('متابعة'),
                                            icon: Icons.person_add_alt_1_rounded,
                                            onPressed: () => SocialService.setFollow(_uid, true),
                                          );
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: GhostButton(
                                  label: tr('رسالة'),
                                  icon: Icons.chat_bubble_outline_rounded,
                                  onPressed: _busy ? null : () => _message(p),
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 16),
                        Row(
                          children: <Widget>[
                            const Icon(Icons.grid_view_rounded, size: 16, color: C.orange),
                            const SizedBox(width: 6),
                            Text(tr('المنشورات'),
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (posts.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
                      child: EmptyState(
                        title: t.t('profile_no_posts'),
                        subtitle: _mine ? t.t('profile_no_posts_me') : t.t('profile_no_posts_other'),
                        icon: Icons.grid_view_rounded,
                      ),
                    )
                  else
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 2,
                      crossAxisSpacing: 2,
                      children: posts.map(_tile).toList(),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

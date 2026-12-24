import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../l10n.dart';
import '../models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/chat_media_service.dart';
import '../services/chat_service.dart';
import '../services/net.dart';
import '../theme.dart';
import '../widgets/chat_media_view.dart';
import '../widgets/ui.dart';
import 'dm_screen.dart';
import 'members_screen.dart';

const List<String> kQuickReplies = <String>[
  'تمام، شكرًا 🙏',
  'ممكن أعرف تفاصيل الاشتراك؟',
  'عايز أتكلم مع الإدارة',
  'استنّى عليّا شوية',
];

class ChatScreen extends StatefulWidget {
  final AppUser user;
  const ChatScreen({super.key, required this.user});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

const List<String> kReactions = <String>['❤️', '😂', '👍', '😮', '😢'];

class _ChatScreenState extends State<ChatScreen> with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 2, vsync: this);

  @override
  void initState() {
    super.initState();
    _tab.addListener(() {
      if (mounted) setState(() {});
    });
  }

  Future<bool> _confirmClear(BuildContext context) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext d) => AlertDialog(
        backgroundColor: C.card,
        title: Text(tr('امسح المحادثة عندي'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        content: Text(
          tr('هتختفي الرسائل من عندك بس. مش هتتمسح عند أي حد تاني.'),
          style: const TextStyle(fontSize: 13, height: 1.7),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: Text(tr('إلغاء'))),
          TextButton(
            onPressed: () => Navigator.of(d).pop(true),
            child: Text(tr('امسح'), style: const TextStyle(color: C.orange)),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 16, 0),
          child: Row(
            children: <Widget>[
              if (_tab.index == 0)
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert_rounded, color: C.muted, size: 20),
                  onSelected: (String v) async {
                    if (v != 'clear') return;
                    final bool ok = await _confirmClear(context);
                    if (!ok) return;
                    try {
                      await ChatService.clearPublicChat();
                    } catch (_) {}
                  },
                  itemBuilder: (BuildContext c) => <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(value: 'clear', child: Text(tr('امسح المحادثة عندي'))),
                  ],
                ),
              const Spacer(),
              Text(t.t('chat'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
              const SizedBox(width: 4),
              IconButton(
                tooltip: tr('الأعضاء'),
                icon: const Icon(Icons.people_alt_outlined, color: C.muted, size: 21),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => MembersScreen(user: widget.user)),
                ),
              ),
            ],
          ),
        ),
        TabBar(
          controller: _tab,
          labelColor: C.orange,
          unselectedLabelColor: C.muted,
          indicatorColor: C.orange,
          tabs: <Widget>[
            Tab(text: tr('العام')),
            Tab(text: tr('الخاص')),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tab,
            children: <Widget>[
              _PublicChat(user: widget.user),
              _DmList(user: widget.user),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- الشات العام

class _PublicChat extends StatefulWidget {
  final AppUser user;
  const _PublicChat({required this.user});

  @override
  State<_PublicChat> createState() => _PublicChatState();
}

class _PublicChatState extends State<_PublicChat> {
  final TextEditingController _ctrl = TextEditingController();
  final ScrollController _scroll = ScrollController();
  Timer? _typingTimer;
  bool _sending = false;
  DateTime _lastMark = DateTime.fromMillisecondsSinceEpoch(0);

  void _markReadThrottled() {
    final DateTime now = DateTime.now();
    if (now.difference(_lastMark).inSeconds < 4) return;
    _lastMark = now;
    ChatService.markPublicRead();
  }

  @override
  void initState() {
    super.initState();
    ChatService.markPublicRead();
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onType(String _) {
    ChatService.setPublicTyping();
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 3), () {});
  }

  Future<void> _send({String? text, String type = 'text', String media = ''}) async {
    final String value = text ?? _ctrl.text;
    if (value.trim().isEmpty && media.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ChatService.sendPublic(text: value, type: type, mediaPath: media);
      _ctrl.clear();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(netErrorText(e))));
      }
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _attach() async {
    final String? choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: C.card,
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.image_outlined, color: C.orange),
              title: Text(tr('صورة')),
              onTap: () => Navigator.of(ctx).pop('image'),
            ),
            ListTile(
              leading: const Icon(Icons.videocam_outlined, color: C.orange),
              title: Text(tr('فيديو')),
              onTap: () => Navigator.of(ctx).pop('video'),
            ),
          ],
        ),
      ),
    );
    if (choice == null) return;
    final ImagePicker picker = ImagePicker();
    final XFile? file = choice == 'image'
        ? await picker.pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85)
        : await picker.pickVideo(source: ImageSource.gallery);
    if (file == null) return;
    setState(() => _sending = true);
    try {
      final String url = choice == 'image'
          ? await ChatMediaService.uploadImage(File(file.path))
          : await ChatMediaService.uploadVideo(File(file.path));
      await _send(text: '', type: choice, media: url);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(L.of(context).t('upload_failed'))));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _hideMessage(ChatMsg m) async {
    final String? action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: <Widget>[
                  for (final String e in kReactions)
                    GestureDetector(
                      onTap: () => Navigator.of(ctx).pop('r:$e'),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: m.reactions[widget.user.uid] == e ? C.orange.withValues(alpha: 0.25) : C.card2,
                        ),
                        child: Text(e, style: const TextStyle(fontSize: 20)),
                      ),
                    ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: C.orange),
              title: Text(tr('امسح الرسالة عندي')),
              subtitle: Text(
                tr('هتختفي من عندك بس، ومش هتتأثر عند الطرف التاني'),
                style: const TextStyle(fontSize: 11),
              ),
              onTap: () => Navigator.of(ctx).pop('del'),
            ),
          ],
        ),
      ),
    );
    if (action == null) return;
    try {
      if (action == 'del') {
        await ChatService.hidePublicMessage(m.id);
      } else if (action.startsWith('r:')) {
        final String emoji = action.substring(2);
        final String mine = m.reactions[widget.user.uid] ?? '';
        await ChatService.setPublicReaction(m.id, mine == emoji ? '' : emoji, toUid: m.uid);
      }
    } catch (_) {}
  }

  void _openUser(ChatMsg m) {
    if (m.uid == widget.user.uid) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
              child: Text(m.displayName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(tr('عضو في احتواء'), style: const TextStyle(fontSize: 11.5, color: C.muted)),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline_rounded, color: C.orange),
              title: Text(tr('ابعت رسالة خاصة')),
              onTap: () async {
                Navigator.of(ctx).pop();
                try {
                  final String dmId = await ChatService.ensureDm(m.uid, otherEmail: m.email);
                  if (!mounted) return;
                  Navigator.of(context).push(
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
                      SnackBar(content: Text(tr('مش قادر أفتح المحادثة الخاصة — جرّب تاني'))),
                    );
                  }
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.block_rounded, color: C.muted),
              title: Text(tr('حظر')),
              onTap: () async {
                Navigator.of(ctx).pop();
                await ChatService.blockUser(m.uid);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('اتحظر'))));
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.flag_outlined, color: C.muted),
              title: Text(tr('إبلاغ')),
              onTap: () async {
                Navigator.of(ctx).pop();
                await ChatService.reportUser(
                  reportedUid: m.uid,
                  reportedEmail: m.email,
                  messageId: m.id,
                  text: m.text,
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('اتبلّغ'))));
                }
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Expanded(
          child: StreamBuilder<List<ChatMsg>>(
            stream: ChatService.publicMessages(),
            builder: (BuildContext context, AsyncSnapshot<List<ChatMsg>> snap) {
              final List<ChatMsg> list = snap.data ?? const <ChatMsg>[];
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator(color: C.orange));
              }
              _markReadThrottled();
              if (list.isEmpty) {
                return EmptyState(
                  title: tr('مفيش رسايل لسه'),
                  subtitle: tr('ابدأ الكلام'),
                  icon: Icons.forum_outlined,
                );
              }
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_scroll.hasClients) {
                  _scroll.jumpTo(_scroll.position.maxScrollExtent);
                }
              });
              return ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.all(12),
                itemCount: list.length,
                itemBuilder: (BuildContext context, int i) {
                  final ChatMsg m = list[i];
                  return _Bubble(
                    msg: m,
                    mine: m.uid == widget.user.uid,
                    showName: i == 0 || list[i - 1].uid != m.uid,
                    onTapUser: () => _openUser(m),
                    isAdmin: widget.user.isAdmin,
                    onLongPress: () => _hideMessage(m),
                  );
                },
              );
            },
          ),
        ),
        StreamBuilder<List<String>>(
          stream: ChatService.publicTyping(),
          builder: (BuildContext context, AsyncSnapshot<List<String>> snap) {
            final List<String> typing = snap.data ?? const <String>[];
            if (typing.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  '${typing.take(2).join('، ')} ${tr('بيكتب')}...',
                  style: const TextStyle(fontSize: 11, color: C.orange),
                ),
              ),
            );
          },
        ),
        _Composer(
          controller: _ctrl,
          sending: _sending,
          onChanged: _onType,
          onSend: () => _send(),
          onAttach: _attach,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- قائمة الخاص

class _DmList extends StatelessWidget {
  final AppUser user;
  const _DmList({required this.user});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, dynamic>>(
      stream: FirebaseFirestore.instance.collection('config').doc('app').snapshots().map(
            (DocumentSnapshot<Map<String, dynamic>> d) => d.data() ?? <String, dynamic>{},
          ),
      builder: (BuildContext context, AsyncSnapshot<Map<String, dynamic>> cfgSnap) {
        final bool enabled = (cfgSnap.data?['privateChatEnabled'] ?? true) as bool;
        if (!enabled) {
          return EmptyState(
            title: tr('الشات الخاص متوقف حاليًا'),
            subtitle: tr('تقدر تتكلم مع الإدارة من المحادثة اللي تحت'),
            icon: Icons.lock_outline_rounded,
          );
        }
        return _dmListBody(context);
      },
    );
  }

  Widget _dmListBody(BuildContext context) {
    return StreamBuilder<List<DmThread>>(
      stream: ChatService.dmThreads(),
      builder: (BuildContext context, AsyncSnapshot<List<DmThread>> snap) {
        final List<DmThread> list = snap.data ?? const <DmThread>[];
        return ListView(
          padding: const EdgeInsets.all(12),
          children: <Widget>[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: C.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: C.line),
              ),
              child: ListTile(
                leading: const CircleAvatar(backgroundColor: C.card2, child: Icon(Icons.support_agent_rounded, color: C.orange, size: 18)),
                title: Text(tr('إدارة احتواء'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                subtitle: Text(tr('بترد عليك في أقرب وقت'), style: const TextStyle(fontSize: 11, color: C.muted)),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => SupportChatScreen(user: user)),
                ),
              ),
            ),
            if (snap.connectionState == ConnectionState.waiting)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator(color: C.orange)),
              )
            else if (list.isEmpty)
              EmptyState(
                title: tr('مفيش محادثات خاصة'),
                subtitle: tr('دوس على اسم أي حد في الشات العام وابعتله رسالة خاصة'),
                icon: Icons.person_outline_rounded,
              )
            else
              for (final DmThread d in list)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: C.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: C.line),
                  ),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: C.card2,
                      child: Text(
                        d.other(user.uid).isEmpty ? '?' : d.other(user.uid)[0].toUpperCase(),
                        style: const TextStyle(fontSize: 13, color: C.orange, fontWeight: FontWeight.w700),
                      ),
                    ),
                    title: Text(tr('محادثة خاصة'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      d.lastMessage.isEmpty ? tr('ابدأ الكلام') : d.lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: C.muted),
                    ),
                    trailing: d.unread > 0
                        ? Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(color: C.orange, borderRadius: BorderRadius.circular(10)),
                            child: Text('${d.unread}', style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w700)),
                          )
                        : null,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => DmScreen(
                          user: user,
                          dmId: d.id,
                          otherUid: d.other(user.uid),
                          otherEmail: '',
                        ),
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------- أجزاء مشتركة

class _Composer extends StatelessWidget {
  final TextEditingController controller;
  final bool sending;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;
  final VoidCallback onAttach;
  const _Composer({
    required this.controller,
    required this.sending,
    required this.onChanged,
    required this.onSend,
    required this.onAttach,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
        child: Row(
          children: <Widget>[
            IconButton(
              icon: const Icon(Icons.attach_file_rounded, color: C.muted),
              onPressed: sending ? null : onAttach,
            ),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: tr('اكتب رسالتك...'),
                  hintStyle: const TextStyle(color: C.muted, fontSize: 12.5),
                  filled: true,
                  fillColor: C.card,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
                onSubmitted: (_) => onSend(),
              ),
            ),
            const SizedBox(width: 6),
            GestureDetector(
              onTap: sending ? null : onSend,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: C.orange, borderRadius: BorderRadius.circular(12)),
                child: sending
                    ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMsg msg;
  final bool mine;
  final bool showName;
  final VoidCallback onTapUser;
  final bool isAdmin;
  final VoidCallback? onLongPress;
  const _Bubble({
    required this.msg,
    required this.mine,
    required this.showName,
    required this.onTapUser,
    required this.isAdmin,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: onLongPress,
      child: Align(
      alignment: mine ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: mine ? C.orange.withValues(alpha: 0.16) : C.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: mine ? C.orange.withValues(alpha: 0.35) : C.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (showName && !mine)
              GestureDetector(
                onTap: onTapUser,
                child: Text(
                  msg.displayName,
                  style: const TextStyle(fontSize: 11, color: C.orange, fontWeight: FontWeight.w700),
                ),
              ),
            if (msg.isMedia && msg.mediaPath.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: ChatMediaView(msg: msg),
              ),
            if (msg.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(msg.text, style: const TextStyle(fontSize: 13, height: 1.5)),
              ),
            if (msg.reactions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Wrap(
                  spacing: 4,
                  children: <Widget>[
                    for (final MapEntry<String, int> e in msg.reactionCounts.entries)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: C.card2,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: C.line),
                        ),
                        child: Text(
                          e.value > 1 ? '${e.key} ${e.value}' : e.key,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
      ),
    );
  }
}

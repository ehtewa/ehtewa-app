import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/chat_media_service.dart';
import '../services/chat_service.dart';
import 'chat_screen.dart';
import '../services/net.dart';
import '../theme.dart';
import '../widgets/chat_media_view.dart';
import '../widgets/ui.dart';
import 'chat_screen.dart' show kQuickReplies;

/// محادثة خاصة ١:١.
class DmScreen extends StatefulWidget {
  final AppUser user;
  final String dmId;
  final String otherUid;
  final String otherEmail;
  final String initialText;
  const DmScreen({
    super.key,
    required this.user,
    required this.dmId,
    required this.otherUid,
    this.otherEmail = '',
    this.initialText = '',
  });

  @override
  State<DmScreen> createState() => _DmScreenState();
}

class _DmScreenState extends State<DmScreen> {
  final TextEditingController _ctrl = TextEditingController();
  final ScrollController _scroll = ScrollController();
  Timer? _typing;
  bool _sending = false;
  bool _blockedByThem = false;
  bool _iBlocked = false;
  DateTime _lastMark = DateTime.fromMillisecondsSinceEpoch(0);

  void _markReadThrottled() {
    final DateTime now = DateTime.now();
    if (now.difference(_lastMark).inSeconds < 4) return;
    _lastMark = now;
    ChatService.markDmRead(widget.dmId);
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialText.isNotEmpty) {
      _ctrl.text = widget.initialText;
      _ctrl.selection = TextSelection.collapsed(offset: _ctrl.text.length);
    }
    ChatService.markDmRead(widget.dmId);
    ChatService.iBlocked(widget.otherUid).then((bool v) {
      if (mounted) setState(() => _iBlocked = v);
    });
    ChatService.isBlockedBy(widget.otherUid).then((bool v) {
      if (mounted) setState(() => _blockedByThem = v);
    });
  }

  @override
  void dispose() {
    _typing?.cancel();
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onType(String _) {
    ChatService.setDmTyping(widget.dmId);
    _typing?.cancel();
    _typing = Timer(const Duration(seconds: 3), () {});
  }

  Future<void> _send({String? text, String type = 'text', String media = ''}) async {
    final String value = text ?? _ctrl.text;
    if (value.trim().isEmpty && media.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ChatService.sendDm(
        widget.dmId,
        text: value,
        type: type,
        mediaPath: media,
        toUid: widget.otherUid,
        toEmail: widget.otherEmail,
      );
      _ctrl.clear();
      ChatService.markDmRead(widget.dmId);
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
        await ChatService.hideDmMessage(widget.dmId, m.id);
      } else if (action.startsWith('r:')) {
        final String emoji = action.substring(2);
        final String mine = m.reactions[widget.user.uid] ?? '';
        await ChatService.setDmReaction(widget.dmId, m.id, mine == emoji ? '' : emoji, toUid: m.uid);
      }
    } catch (_) {}
  }

  void _menu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.card,
      builder: (BuildContext ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: C.orange),
              title: Text(tr('امسح المحادثة عندي')),
              subtitle: Text(tr('هتختفي من عندك بس'), style: const TextStyle(fontSize: 11)),
              onTap: () async {
                Navigator.of(ctx).pop();
                try {
                  await ChatService.clearDm(widget.dmId);
                } catch (_) {}
              },
            ),
            ListTile(
              leading: const Icon(Icons.block_rounded, color: C.muted),
              title: Text(tr('حظر')),
              onTap: () async {
                Navigator.of(ctx).pop();
                await ChatService.blockUser(widget.otherUid);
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
                  reportedUid: widget.otherUid,
                  reportedEmail: widget.otherEmail,
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('اتبلّغ'))));
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: StreamBuilder<bool>(
          stream: ChatService.dmOtherTyping(widget.dmId, widget.otherUid),
          builder: (BuildContext context, AsyncSnapshot<bool> snap) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(tr('محادثة خاصة'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                if (snap.data == true)
                  Text(tr('بيكتب دلوقتي...'), style: const TextStyle(fontSize: 10.5, color: C.orange)),
              ],
            );
          },
        ),
        actions: <Widget>[
          IconButton(icon: const Icon(Icons.more_vert_rounded, size: 20), onPressed: _menu),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: StreamBuilder<List<ChatMsg>>(
              stream: ChatService.dmMessages(widget.dmId),
              builder: (BuildContext context, AsyncSnapshot<List<ChatMsg>> snap) {
                final List<ChatMsg> list = snap.data ?? const <ChatMsg>[];
                if (list.isNotEmpty) {
                  _markReadThrottled();
                }
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: C.orange));
                }
                if (list.isEmpty) {
                  return EmptyState(
                    title: tr('ابدأ الكلام'),
                    subtitle: tr('مفيش رسايل في المحادثة دي'),
                    icon: Icons.chat_bubble_outline_rounded,
                  );
                }
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
                });
                return StreamBuilder<DateTime?>(
                  stream: ChatService.dmOtherRead(widget.dmId, widget.otherUid),
                  builder: (BuildContext context, AsyncSnapshot<DateTime?> readSnap) {
                    final DateTime? readAt = readSnap.data;
                    return ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.all(12),
                      itemCount: list.length,
                      itemBuilder: (BuildContext context, int i) {
                        final ChatMsg m = list[i];
                        final bool mine = m.uid == widget.user.uid;
                        final bool seen = mine &&
                            readAt != null &&
                            m.createdAt != null &&
                            readAt.isAfter(m.createdAt!);
                        return Column(
                          crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                          children: <Widget>[
                            _Bubble(
                              msg: m,
                              mine: mine,
                              dmId: widget.dmId,
                              onLongPress: () => _hideMessage(m),
                            ),
                            if (mine)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4, left: 6, right: 6),
                                child: Text(
                                  seen ? '✓✓ ${tr('اتقرأت')}' : '✓',
                                  style: TextStyle(fontSize: 9.5, color: seen ? C.orange : C.muted),
                                ),
                              ),
                          ],
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              children: <Widget>[
                for (final String q in kQuickReplies)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      backgroundColor: C.card,
                      side: const BorderSide(color: C.line),
                      label: Text(q, style: const TextStyle(fontSize: 11)),
                      onPressed: () => _send(text: q),
                    ),
                  ),
              ],
            ),
          ),
          if (!_iBlocked && !_blockedByThem)
            _Composer(
              controller: _ctrl,
              sending: _sending,
              onChanged: _onType,
              onSend: () => _send(),
              onAttach: _attach,
            ),
          if (_iBlocked)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(tr('أنت حاجب المستخدم ده — من القائمة فوق تقدر تلغي الحجب'),
                  style: const TextStyle(fontSize: 11, color: C.muted)),
            )
          else if (_blockedByThem)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(tr('المستخدم ده مش بيستقبل رسايل منك'), style: const TextStyle(fontSize: 11, color: C.muted)),
            ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final ChatMsg msg;
  final bool mine;
  final String dmId;
  final VoidCallback? onLongPress;
  const _Bubble({required this.msg, required this.mine, this.dmId = '', this.onLongPress});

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
            if (msg.isMedia && msg.mediaPath.isNotEmpty)
              ChatMediaView(msg: msg, dmId: dmId),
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

/// محادثة الدعم مع الإدارة (نفس الشات القديم).
class SupportChatScreen extends StatefulWidget {
  final AppUser user;
  const SupportChatScreen({super.key, required this.user});

  @override
  State<SupportChatScreen> createState() => _SupportChatScreenState();
}

class _SupportChatScreenState extends State<SupportChatScreen> {
  final TextEditingController _ctrl = TextEditingController();
  final ScrollController _scroll = ScrollController();
  bool _sending = false;

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send(String text) async {
    if (text.trim().isEmpty) return;
    setState(() => _sending = true);
    try {
      await ChatService.send(uid: widget.user.uid, email: widget.user.email, text: text.trim());
      _ctrl.clear();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(netErrorText(e))));
      }
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(tr('إدارة احتواء'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: ChatService.messages(widget.user.uid),
              builder: (BuildContext context, AsyncSnapshot<List<ChatMessage>> snap) {
                final List<ChatMessage> list = snap.data ?? const <ChatMessage>[];
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: C.orange));
                }
                if (list.isEmpty) {
                  return EmptyState(
                    title: tr('ابدأ الكلام'),
                    subtitle: tr('اسأل عن الاشتراك أو أي حاجة في احتواء.'),
                    icon: Icons.support_agent_rounded,
                  );
                }
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
                });
                return ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.all(12),
                  itemCount: list.length,
                  itemBuilder: (BuildContext context, int i) {
                    final ChatMessage m = list[i];
                    final bool mine = !m.fromAdmin;
                    return Align(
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
                        child: Text(m.text, style: const TextStyle(fontSize: 13, height: 1.5)),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              children: <Widget>[
                for (final String q in kQuickReplies)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      backgroundColor: C.card,
                      side: const BorderSide(color: C.line),
                      label: Text(q, style: const TextStyle(fontSize: 11)),
                      onPressed: () => _send(q),
                    ),
                  ),
              ],
            ),
          ),
          _Composer(
            controller: _ctrl,
            sending: _sending,
            onChanged: (_) {},
            onSend: () => _send(_ctrl.text),
            onAttach: () {},
          ),
        ],
      ),
    );
  }
}

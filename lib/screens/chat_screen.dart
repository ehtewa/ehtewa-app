import '../l10n.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../services/chat_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';

class ChatScreen extends StatefulWidget {
  final AppUser user;
  const ChatScreen({super.key, required this.user});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    _text.clear();
    try {
      await ChatService.send(uid: widget.user.uid, email: widget.user.email, text: body);
      await Future<void>.delayed(Duration(milliseconds: 200));
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('الرسالة مبعتتش — جرّب تاني.'))),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: C.line)),
          ),
          child: Row(
            children: [
              SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('إدارة احتواء'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    SizedBox(height: 2),
                    Text(tr('بترد عليك في أقرب وقت'), style: TextStyle(fontSize: 11, color: C.muted)),
                  ],
                ),
              ),
              SizedBox(width: 10),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: kGradient,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(tr('اح'), style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<ChatMessage>>(
            stream: ChatService.messages(widget.user.uid),
            builder: (BuildContext context, AsyncSnapshot<List<ChatMessage>> snap) {
              final msgs = snap.data ?? <ChatMessage>[];
              if (snap.connectionState == ConnectionState.waiting) {
                return Center(child: CircularProgressIndicator(color: C.orange));
              }
              if (msgs.isEmpty) {
                return EmptyState(
                  title: tr('ابدأ الكلام'),
                  subtitle: tr('اسأل عن الاشتراك أو أي حاجة في احتواء.'),
                  icon: Icons.chat_bubble_outline_rounded,
                );
              }
              return ListView.builder(
                controller: _scroll,
                padding: EdgeInsets.all(14),
                itemCount: msgs.length,
                itemBuilder: (BuildContext context, int i) {
                  final m = msgs[i];
                  final mine = !m.fromAdmin;
                  return Align(
                    alignment: mine ? Alignment.centerLeft : Alignment.centerRight,
                    child: Container(
                      margin: EdgeInsets.symmetric(vertical: 4),
                      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                      decoration: BoxDecoration(
                        color: mine ? C.card : Color(0xFF3A1B13),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: mine ? C.line : C.orange.withValues(alpha: 0.35)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.text, style: TextStyle(fontSize: 13.5, height: 1.6)),
                          SizedBox(height: 4),
                          Text(
                            timeAgo(m.createdAt),
                            style: TextStyle(fontSize: 9.5, color: C.muted),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: C.card,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: C.line),
                    ),
                    child: TextField(
                      controller: _text,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      style: TextStyle(fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: tr('اكتب رسالتك...'),
                        hintStyle: TextStyle(color: C.muted, fontSize: 13),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 8),
                GestureDetector(
                  onTap: _send,
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(gradient: kGradient, shape: BoxShape.circle),
                    child: _sending
                        ? Padding(
                            padding: EdgeInsets.all(14),
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Icon(Icons.send_rounded, color: Colors.white, size: 20),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

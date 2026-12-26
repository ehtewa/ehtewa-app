import 'package:flutter/material.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/chat_service.dart';
import '../services/comment_service.dart';
import '../theme.dart';
import 'social_actions.dart';

/// شيت التعليقات — بيستخدم للصور (ولأي حاجة ليها تعليقات).
class CommentsSheet extends StatefulWidget {
  final String itemId;
  final AppUser user;
  const CommentsSheet({super.key, required this.itemId, required this.user});

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final TextEditingController _ctrl = TextEditingController();
  late final Stream<List<CommentItem>> _commentsStream =
      CommentService.comments(widget.itemId);
  bool _sending = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final String text = _ctrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final String nm = await ChatService.myName();
      await CommentService.add(widget.itemId, widget.user.uid, widget.user.email, text, name: nm);
      _ctrl.clear();
    } catch (_) {}
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.62,
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: Row(
                  children: <Widget>[
                    const Spacer(),
                    Text(t.t('comments'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              Expanded(
                child: StreamBuilder<List<CommentItem>>(
                  stream: _commentsStream,
                  builder: (BuildContext context, AsyncSnapshot<List<CommentItem>> snap) {
                    final List<CommentItem> list = snap.data ?? const <CommentItem>[];
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator(color: C.orange));
                    }
                    if (list.isEmpty) {
                      return Center(
                        child: Text(t.t('no_comments'), style: const TextStyle(fontSize: 12, color: C.muted)),
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      itemCount: list.length,
                      itemBuilder: (BuildContext c, int i) {
                        final CommentItem cm = list[i];
                        return GestureDetector(
                          onLongPress: () => showCommentActions(context, cm),
                          child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              CircleAvatar(
                                radius: 14,
                                backgroundColor: C.card2,
                                child: Text(
                                  cm.name.isEmpty ? '?' : cm.name[0],
                                  style: const TextStyle(fontSize: 11, color: C.orange, fontWeight: FontWeight.w700),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(cm.name,
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 2),
                                    Text(cm.text, style: const TextStyle(fontSize: 12.5, height: 1.5)),
                                  ],
                                ),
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
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        style: const TextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          hintText: t.t('add_comment'),
                          hintStyle: const TextStyle(color: C.muted, fontSize: 12.5),
                          filled: true,
                          fillColor: C.card,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: _sending ? null : _send,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(color: C.orange, borderRadius: BorderRadius.circular(12)),
                        child: _sending
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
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

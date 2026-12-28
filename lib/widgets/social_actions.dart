import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n.dart';
import '../services/chat_service.dart';
import '../services/comment_service.dart';
import '../services/share_service.dart';
import '../theme.dart';

/// شيت المشاركة: واتساب، فيسبوك، أو أي تطبيق تاني.
Future<void> showShareSheet(BuildContext context, String text, String link) async {
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: C.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (BuildContext ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ListTile(
            leading: const Icon(Icons.chat_rounded, color: C.orange),
            title: Text(tr('واتساب')),
            onTap: () async {
              Navigator.of(ctx).pop();
              final bool ok = await ShareService.toWhatsApp('$text\n$link');
              if (!ok) await ShareService.shareSystem('$text\n$link');
            },
          ),
          ListTile(
            leading: const Icon(Icons.facebook_rounded, color: C.orange),
            title: Text(tr('فيسبوك')),
            onTap: () async {
              Navigator.of(ctx).pop();
              final bool ok = await ShareService.toFacebook(link);
              if (!ok) await ShareService.shareSystem('$text\n$link');
            },
          ),
          ListTile(
            leading: const Icon(Icons.ios_share_rounded, color: C.muted),
            title: Text(tr('مشاركة تانية')),
            onTap: () async {
              Navigator.of(ctx).pop();
              await ShareService.shareSystem('$text\n$link');
            },
          ),
        ],
      ),
    ),
  );
}

/// إجراءات على تعليق: إبلاغ أو حظر صاحبه.
Future<void> showCommentActions(BuildContext context, CommentItem c) async {
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: C.card,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (BuildContext ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ListTile(
            leading: const Icon(Icons.flag_outlined, color: C.muted),
            title: Text(tr('إبلاغ عن التعليق')),
            onTap: () async {
              Navigator.of(ctx).pop();
              try {
                await ChatService.reportUser(
                  reportedUid: c.uid,
                  reportedEmail: c.email,
                  text: c.text,
                  reason: 'comment',
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(tr('اتبلّغ'))));
                }
              } catch (_) {}
            },
          ),
          ListTile(
            leading: const Icon(Icons.block_rounded, color: C.orange),
            title: Text(tr('احظر صاحب التعليق')),
            subtitle: Text(tr('تعليقاته هتختفي من عندك'), style: const TextStyle(fontSize: 11)),
            onTap: () async {
              Navigator.of(ctx).pop();
              try {
                await ChatService.blockUser(c.uid);
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(tr('اتحظر'))));
                }
              } catch (_) {}
            },
          ),
        ],
      ),
    ),
  );
}

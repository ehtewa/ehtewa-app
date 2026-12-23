import os
os.chdir('/workspace/ehtewa')

# ---------- public chat screen ----------
p = 'lib/screens/chat_screen.dart'
s = open(p).read()
if 'ChatMediaView' not in s:
    s = s.replace("import '../widgets/ui.dart';", "import '../widgets/chat_media_view.dart';\nimport '../widgets/ui.dart';")
    s = s.replace("""  Future<void> _send({String? text, String type = 'text', String media = ''}) async {
    final String value = text ?? _ctrl.text;
    if (value.trim().isEmpty && media.isEmpty) return;""",
"""  Future<void> _send({String? text, String type = 'text', String media = ''}) async {
    final String value = text ?? _ctrl.text;
    if (value.trim().isEmpty && media.isEmpty) return;""")
    s = s.replace("      await ChatService.sendPublic(text: value, type: type, mediaUrl: media);",
                  "      await ChatService.sendPublic(text: value, type: type, mediaPath: media);")
    # bubble media
    s = s.replace("""            if (msg.type == 'image' && msg.mediaUrl.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(msg.mediaUrl, height: 180, fit: BoxFit.cover),
                ),
              ),
            if (msg.type == 'video' && msg.mediaUrl.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(color: C.card2, borderRadius: BorderRadius.circular(10)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(Icons.play_circle_outline_rounded, size: 18, color: C.orange),
                      const SizedBox(width: 6),
                      Text(tr('فيديو'), style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ),""",
"""            if (msg.isMedia && msg.mediaPath.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: ChatMediaView(msg: msg),
              ),""")
    open(p, 'w').write(s)
    print('chat screen ok')

# ---------- dm screen ----------
p = 'lib/screens/dm_screen.dart'
s = open(p).read()
if 'ChatMediaView' not in s:
    s = s.replace("import '../widgets/ui.dart';", "import '../widgets/chat_media_view.dart';\nimport '../widgets/ui.dart';")
    s = s.replace("""        type: type,
        mediaUrl: media,
        toUid: widget.otherUid,""","""        type: type,
        mediaPath: media,
        toUid: widget.otherUid,""")
    s = s.replace("""            if (msg.type == 'image' && msg.mediaUrl.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(msg.mediaUrl, height: 180, fit: BoxFit.cover),
              ),
            if (msg.type == 'video' && msg.mediaUrl.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(color: C.card2, borderRadius: BorderRadius.circular(10)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(Icons.play_circle_outline_rounded, size: 18, color: C.orange),
                    const SizedBox(width: 6),
                    Text(tr('فيديو'), style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),""",
"""            if (msg.isMedia && msg.mediaPath.isNotEmpty)
              ChatMediaView(msg: msg, dmId: dmId),""")
    s = s.replace("""class _Bubble extends StatelessWidget {
  final ChatMsg msg;
  final bool mine;
  const _Bubble({required this.msg, required this.mine});""",
"""class _Bubble extends StatelessWidget {
  final ChatMsg msg;
  final bool mine;
  final String dmId;
  const _Bubble({required this.msg, required this.mine, this.dmId = ''});""")
    s = s.replace("                            _Bubble(msg: m, mine: mine),",
                  "                            _Bubble(msg: m, mine: mine, dmId: widget.dmId),")
    open(p, 'w').write(s)
    print('dm screen ok')

import os
os.chdir('/workspace/ehtewa')

# ---------- notify service: per-user topic ----------
p = 'lib/services/notify_service.dart'
s = open(p).read()
if 'subscribeUser' not in s:
    s = s.replace("  static Future<void> init() async {",
"""  static Future<void> subscribeUser(String uid) async {
    try {
      await FirebaseMessaging.instance.subscribeToTopic('user_$uid');
    } catch (_) {}
  }

  static Future<void> init() async {""")
    open(p, 'w').write(s)
    print('notify service ok')

# ---------- root shell: unread badge + subscribe ----------
p = 'lib/screens/root_shell.dart'
s = open(p).read()
if '_unread' not in s:
    s = s.replace("import '../services/content_service.dart';",
                  "import '../services/chat_service.dart';\nimport '../services/content_service.dart';\nimport '../services/notify_service.dart';")
    s = s.replace("""  int _index = 0;
  StreamSubscription<String>? _linkSub;""",
"""  int _index = 0;
  int _pubUnread = 0;
  int _dmUnread = 0;
  StreamSubscription<int>? _pubSub;
  StreamSubscription<int>? _dmSub;
  StreamSubscription<String>? _linkSub;""")
    s = s.replace("""    _linkSub = DeepLinkService.ids.listen(_openFromLink);""",
"""    NotifyService.subscribeUser(widget.user.uid);
    _pubSub = ChatService.publicUnread().listen((int v) {
      if (mounted && v != _pubUnread) setState(() => _pubUnread = v);
    }, onError: (Object _) {});
    _dmSub = ChatService.dmUnreadTotal().listen((int v) {
      if (mounted && v != _dmUnread) setState(() => _dmUnread = v);
    }, onError: (Object _) {});
    _linkSub = DeepLinkService.ids.listen(_openFromLink);""")
    s = s.replace("""    _linkSub?.cancel();
    _photoLinkSub?.cancel();""",
"""    _pubSub?.cancel();
    _dmSub?.cancel();
    _linkSub?.cancel();
    _photoLinkSub?.cancel();""")
    s = s.replace("""      bottomNavigationBar: _BottomBar(index: _index, onTap: _go),""",
"""      bottomNavigationBar: _BottomBar(
        index: _index,
        onTap: _go,
        unread: _pubUnread + _dmUnread,
      ),""")
    s = s.replace("""class _BottomBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const _BottomBar({required this.index, required this.onTap});""",
"""class _BottomBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  final int unread;
  const _BottomBar({required this.index, required this.onTap, this.unread = 0});""")
    s = s.replace("""                      Icon(
                        _items[i][0] as IconData,
                        color: selected ? C.orange : C.muted,
                        size: 24,
                      ),""",
"""                      Stack(
                        clipBehavior: Clip.none,
                        children: <Widget>[
                          Icon(
                            _items[i][0] as IconData,
                            color: selected ? C.orange : C.muted,
                            size: 24,
                          ),
                          if (i == 4 && unread > 0)
                            Positioned(
                              top: -4,
                              right: -8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: C.orange,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Text(
                                  unread > 99 ? '99+' : '$unread',
                                  style: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                        ],
                      ),""")
    open(p, 'w').write(s)
    print('root shell ok')

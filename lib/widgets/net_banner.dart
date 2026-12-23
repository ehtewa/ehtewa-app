import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../l10n.dart';
import '../services/net.dart';
import '../theme.dart';

/// بانر «مفيش اتصال» + زرار «جرّب تاني» فوق الشاشات الرئيسية.
class NetBanner extends StatefulWidget {
  final Widget child;
  const NetBanner({super.key, required this.child});

  @override
  State<NetBanner> createState() => _NetBannerState();
}

class _NetBannerState extends State<NetBanner> {
  int _token = 0;
  bool _checking = false;

  Future<void> _retry() async {
    if (_checking) return;
    setState(() => _checking = true);
    try {
      await netCall(() => FirebaseFirestore.instance.collection('config').doc('app').get());
      NetStatus.markOnline();
    } catch (_) {
      NetStatus.markOffline();
    }
    if (!mounted) return;
    setState(() {
      _checking = false;
      _token++;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        ValueListenableBuilder<bool>(
          valueListenable: NetStatus.offline,
          builder: (BuildContext c, bool offline, Widget? _) {
            if (!offline) return const SizedBox.shrink();
            return Material(
              color: C.card2,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                  child: Row(
                    children: <Widget>[
                      const Icon(Icons.wifi_off_rounded, size: 18, color: C.orange),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tr('مفيش اتصال بالإنترنت'),
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton(
                        onPressed: _checking ? null : _retry,
                        child: _checking
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2, color: C.orange),
                              )
                            : Text(tr('جرّب تاني'), style: const TextStyle(fontSize: 12.5, color: C.orange)),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        Expanded(
          key: ValueKey<int>(_token),
          child: widget.child,
        ),
      ],
    );
  }
}

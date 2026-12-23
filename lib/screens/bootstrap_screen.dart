import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../firebase_options.dart';
import '../models.dart';
import '../services/auth_service.dart';
import '../services/notify_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'auth_screen.dart';
import 'root_shell.dart';

class BootstrapScreen extends StatefulWidget {
  const BootstrapScreen({super.key});

  @override
  State<BootstrapScreen> createState() => _BootstrapScreenState();
}

class _BootstrapScreenState extends State<BootstrapScreen> {
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    try {
      if (!DefaultFirebaseOptions.isConfigured) {
        throw Exception('إعدادات السيرفر ناقصة في النسخة دي.');
      }
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: DefaultFirebaseOptions.android);
      }
      await NotifyService.init();
      if (mounted) setState(() => _ready = true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Widget _splash() {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            HeartPlayLogo(size: 110),
            SizedBox(height: 22),
            Text('احتواء', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
            SizedBox(height: 6),
            Text('رقص ومحتوى حصري', style: TextStyle(color: C.muted, fontSize: 13)),
            SizedBox(height: 28),
            SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5, color: C.orange)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_rounded, color: C.orange, size: 56),
                const SizedBox(height: 16),
                const Text('التطبيق مش قادر يوصل للسيرفر', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 12)),
                const SizedBox(height: 22),
                GhostButton(label: 'جرّب تاني', icon: Icons.refresh, onPressed: () {
                  setState(() {
                    _error = null;
                    _ready = false;
                  });
                  _boot();
                }),
              ],
            ),
          ),
        ),
      );
    }
    if (!_ready) return _splash();

    return StreamBuilder<AppUser?>(
      stream: AuthService.userStream(),
      builder: (BuildContext context, AsyncSnapshot<AppUser?> snap) {
        if (snap.connectionState == ConnectionState.waiting) return _splash();
        final user = snap.data;
        if (user == null) return const AuthScreen();
        return RootShell(user: user);
      },
    );
  }
}

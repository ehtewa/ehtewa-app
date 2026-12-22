import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signUp = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final pass = _password.text;
    if (!email.contains('@') || email.length < 5) {
      setState(() => _error = 'اكتب إيميل صح.');
      return;
    }
    if (pass.length < 6) {
      setState(() => _error = 'الباسورد ٦ حروف على الأقل.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_signUp) {
        await AuthService.signUp(email, pass);
      } else {
        await AuthService.signIn(email, pass);
      }
    } catch (e) {
      setState(() => _error = AuthService.errorText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'اكتب إيميلك الأول عشان نبعت رابط تغيير الباسورد.');
      return;
    }
    try {
      await AuthService.sendReset(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('بعتنالك رابط تغيير الباسورد على الإيميل.')),
      );
    } catch (e) {
      setState(() => _error = AuthService.errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 40, 22, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: HeartPlayLogo(size: 96)),
              const SizedBox(height: 18),
              const Center(
                child: Text('احتواء', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 6),
              const Center(
                child: Text(
                  'فيديوهات رقص، جيم، وصور — محتوى مجاني ومحتوى للمشتركين',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: C.muted, fontSize: 12.5, height: 1.6),
                ),
              ),
              const SizedBox(height: 30),
              AppField(
                label: 'الإيميل',
                controller: _email,
                hint: 'example@gmail.com',
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),
              AppField(
                label: 'الباسورد',
                controller: _password,
                hint: '٦ حروف على الأقل',
                obscure: true,
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: C.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: C.orange.withValues(alpha: 0.4)),
                  ),
                  child: Text(_error!, style: const TextStyle(color: C.orange, fontSize: 12.5, height: 1.5)),
                ),
              ],
              const SizedBox(height: 22),
              PrimaryButton(
                label: _signUp ? 'إنشاء الحساب' : 'دخول',
                loading: _loading,
                onPressed: _submit,
              ),
              const SizedBox(height: 14),
              Center(
                child: TextButton(
                  onPressed: _loading
                      ? null
                      : () => setState(() {
                            _signUp = !_signUp;
                            _error = null;
                          }),
                  child: Text(
                    _signUp ? 'عندك حساب؟ ادخل' : 'معندكش حساب؟ اعمل حساب جديد',
                    style: const TextStyle(color: C.orange, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              if (!_signUp)
                Center(
                  child: TextButton(
                    onPressed: _loading ? null : _reset,
                    child: const Text('نسيت الباسورد؟', style: TextStyle(color: C.muted, fontSize: 12)),
                  ),
                ),
              const SizedBox(height: 10),
              const Center(
                child: Text(
                  'بإنشاء حساب أنت موافق على إن المحتوى للمشتركين محمي ومينفعش يتنشر.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: C.muted, fontSize: 10.5, height: 1.6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

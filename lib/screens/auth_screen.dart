import '../l10n.dart';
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
  bool _showPass = false;
  bool _googleBusy = false;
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
      setState(() => _error = tr('اكتب إيميل صح.'));
      return;
    }
    if (pass.length < 6) {
      setState(() => _error = tr('الباسورد ٦ حروف على الأقل.'));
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

  Future<void> _google() async {
    if (_googleBusy) return;
    setState(() {
      _googleBusy = true;
      _error = null;
    });
    try {
      await AuthService.signInWithGoogle();
    } catch (e) {
      if (mounted) setState(() => _error = AuthService.errorText(e));
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = tr('اكتب إيميلك الأول عشان نبعت رابط تغيير الباسورد.'));
      return;
    }
    try {
      await AuthService.sendReset(email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('بعتنالك رابط تغيير الباسورد على الإيميل.'))),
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
          padding: EdgeInsets.fromLTRB(22, 40, 22, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: HeartPlayLogo(size: 96)),
              SizedBox(height: 18),
              Center(
                child: Text(tr('احتواء'), style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
              ),
              SizedBox(height: 6),
              Center(
                child: Text(
                  tr('فيديوهات رقص، جيم، وصور — محتوى مجاني ومحتوى للمشتركين'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: C.muted, fontSize: 12.5, height: 1.6),
                ),
              ),
              SizedBox(height: 30),
              AppField(
                label: tr('الإيميل'),
                controller: _email,
                hint: 'example@gmail.com',
                keyboardType: TextInputType.emailAddress,
              ),
              SizedBox(height: 16),
              AppField(
                label: tr('الباسورد'),
                controller: _password,
                hint: tr('٦ حروف على الأقل'),
                obscure: !_showPass,
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => setState(() => _showPass = !_showPass),
                  child: Text(
                    _showPass ? tr('خفي الباسورد') : tr('شوف الباسورد'),
                    style: const TextStyle(color: C.muted, fontSize: 12),
                  ),
                ),
              ),
              if (_error != null) ...[
                SizedBox(height: 14),
                Container(
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: C.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: C.orange.withValues(alpha: 0.4)),
                  ),
                  child: Text(_error!, style: TextStyle(color: C.orange, fontSize: 12.5, height: 1.5)),
                ),
              ],
              SizedBox(height: 22),
              GhostButton(
                label: tr('الدخول بحساب جوجل (أسهل وأسرع)'),
                icon: Icons.g_mobiledata,
                onPressed: (_loading || _googleBusy) ? null : _google,
              ),
              SizedBox(height: 14),
              PrimaryButton(
                label: _signUp ? tr('إنشاء الحساب') : tr('دخول'),
                loading: _loading,
                onPressed: _submit,
              ),
              if (_googleBusy) ...[
                SizedBox(height: 10),
                Center(
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: C.orange),
                  ),
                ),
              ],
              SizedBox(height: 14),
              Center(
                child: TextButton(
                  onPressed: _loading
                      ? null
                      : () => setState(() {
                            _signUp = !_signUp;
                            _error = null;
                          }),
                  child: Text(
                    _signUp ? tr('عندك حساب؟ ادخل') : tr('معندكش حساب؟ اعمل حساب جديد'),
                    style: TextStyle(color: C.orange, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              if (!_signUp)
                Center(
                  child: TextButton(
                    onPressed: _loading ? null : _reset,
                    child: Text(tr('نسيت الباسورد؟'), style: TextStyle(color: C.muted, fontSize: 12)),
                  ),
                ),
              SizedBox(height: 10),
              Center(
                child: Text(
                  tr('بإنشاء حساب أنت موافق على إن المحتوى للمشتركين محمي ومينفعش يتنشر.'),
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

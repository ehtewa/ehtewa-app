import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models.dart';
import 'chat_service.dart';
import 'notification_service.dart';

class AuthService {
  static FirebaseAuth get _auth => FirebaseAuth.instance;
  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static User? get current => _auth.currentUser;

  static Stream<AppUser?> userStream() {
    return _auth.authStateChanges().asyncExpand((User? u) {
      if (u == null) return Stream<AppUser?>.value(null);
      return _db
          .collection('users')
          .doc(u.uid)
          .snapshots()
          .map((DocumentSnapshot<Map<String, dynamic>> doc) => AppUser.fromDoc(u, doc));
    });
  }

  static Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
  }

  static Future<void> signUp(String email, String password) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final uid = cred.user!.uid;
    final String cleanEmail = email.trim().toLowerCase();
    try {
      await _db.collection('users').doc(uid).set(<String, dynamic>{
        'email': cleanEmail,
        'createdAt': FieldValue.serverTimestamp(),
        'subscriptionEnd': null,
      });
    } catch (_) {}
    // اسم مقروء للشات — من غير ما يبان الإيميل لحد
    final String name = ChatMsg.defaultNameFor(uid);
    await _db.collection('publicReads').doc(uid).set(<String, dynamic>{
      'name': name,
      'email': cleanEmail,
    }, SetOptions(merge: true)).catchError((Object _) {});
    unawaited(NotificationService.push(
      toUid: kAdminUid,
      type: 'signup',
      text: 'مستخدم جديد سجّل: $cleanEmail',
      fromName: name,
    ));
  }

  /// Web client ID من إعدادات Firebase — لازم على أندرويد عشان الـ idToken.
  static const String googleServerClientId =
      '205870176821-2ortca26fldg4j3dih55vk24c7ngunhk.apps.googleusercontent.com';

  /// تسجيل الدخول بحساب جوجل.
  static Future<bool> signInWithGoogle() async {
    final GoogleSignIn gsi = GoogleSignIn.instance;
    try {
      await gsi.initialize(serverClientId: googleServerClientId);
    } catch (_) {}
    final GoogleSignInAccount? acc;
    try {
      acc = await gsi.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    }
    if (acc == null) return false;
    final String? idToken = acc.authentication.idToken;
    if (idToken == null) {
      throw FirebaseAuthException(
        code: 'google-no-token',
        message: 'Google sign-in did not return an ID token.',
      );
    }
    final OAuthCredential cred = GoogleAuthProvider.credential(idToken: idToken);
    final UserCredential uc = await _auth.signInWithCredential(cred);
    final User? u = uc.user;
    if (u == null) return false;
    final String name = (u.displayName ?? '').trim();
    // مبنكتبش subscriptionEnd هنا: المستند ممكن يكون موجود أصلًا (حساب جوجل قديم)
    // والقاعدة بتمنع صاحب الحساب من تعديل الاشتراك، وأي فشل هنا مايقفّلش الدخول.
    try {
      await _db.collection('users').doc(u.uid).set(<String, dynamic>{
        'email': (u.email ?? '').toLowerCase(),
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
    await _db.collection('publicReads').doc(u.uid).set(<String, dynamic>{
      'name': name.isNotEmpty ? name : ChatMsg.defaultNameFor(u.uid),
      'email': (u.email ?? '').toLowerCase(),
    }, SetOptions(merge: true)).catchError((Object _) {});
    unawaited(NotificationService.push(
      toUid: kAdminUid,
      type: 'signup',
      text: 'مستخدم جديد سجّل: ${(u.email ?? '').toLowerCase()}',
      fromName: name,
    ));
    return true;
  }

  static Future<void> signOut() async {
    await _auth.signOut();
  }

  static Future<void> sendReset(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  /// كل رسالة خطأ بتوصل للمستخدم بالعربي — مفيش أي كود أو نص إنجليزي.
  static String errorText(Object e) {
    final s = e.toString().toLowerCase();
    if (s.contains('email-already-in-use')) return 'الإيميل ده متسجل قبل كده. جرّب تدخل.';
    if (s.contains('invalid-email')) return 'الإيميل مش صح.';
    if (s.contains('weak-password')) return 'الباسورد قصير — ٦ حروف على الأقل.';
    if (s.contains('wrong-password') || s.contains('invalid-credential')) {
      return 'الإيميل أو الباسورد غلط.';
    }
    if (s.contains('user-not-found')) return 'مفيش حساب بالإيميل ده.';
    if (s.contains('user-disabled')) return 'الحساب ده متوقف. كلّم الإدارة.';
    if (s.contains('too-many-requests')) return 'محاولات كتير — استنى شوية وجرّب تاني.';
    if (s.contains('operation-not-allowed')) return 'الدخول بالإيميل مش متاح دلوقتي. جرّب الدخول بجوجل.';
    if (s.contains('account-exists-with-different-credential')) {
      return 'الإيميل ده متسجل بطريقة تانية. جرّب الدخول بالإيميل والباسورد.';
    }
    if (s.contains('requires-recent-login')) return 'لأمان الحساب، سجّل خروج وادخل تاني وجرّب.';
    if (s.contains('network') || s.contains('timeout') || s.contains('socket')) {
      return 'النت مش شغال. اتأكد من الاتصال وجرّب تاني.';
    }
    if (s.contains('permission-denied')) return 'مش مسموح بالعملية دي.';
    if (s.contains('google-no-token')) return 'جوجل مدّاش بيانات كاملة. جرّب تدخل بجوجل تاني.';
    if (s.contains('canceled') || s.contains('cancelled')) return 'العملية اتلغت.';
    return 'حصلت مشكلة مؤقتة — جرّب تاني بعد شوية.';
  }
}

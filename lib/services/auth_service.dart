import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models.dart';
import 'chat_service.dart';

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
    await _db.collection('users').doc(uid).set(<String, dynamic>{
      'email': cleanEmail,
      'createdAt': FieldValue.serverTimestamp(),
      'subscriptionEnd': null,
    });
    // اسم مقروء للشات — من غير ما يبان الإيميل لحد
    final String name = ChatMsg.defaultNameFor(uid);
    await _db.collection('publicReads').doc(uid).set(<String, dynamic>{
      'name': name,
      'email': cleanEmail,
    }, SetOptions(merge: true)).catchError((Object _) {});
  }

  static Future<void> signOut() async {
    await _auth.signOut();
  }

  static Future<void> sendReset(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  static String errorText(Object e) {
    final s = e.toString();
    if (s.contains('email-already-in-use')) return 'الإيميل ده متسجل قبل كده. جرّب تدخل.';
    if (s.contains('invalid-email')) return 'الإيميل مش صح.';
    if (s.contains('weak-password')) return 'الباسورد قصير — ٦ حروف على الأقل.';
    if (s.contains('wrong-password') || s.contains('invalid-credential')) {
      return 'الإيميل أو الباسورد غلط.';
    }
    if (s.contains('user-not-found')) return 'مفيش حساب بالإيميل ده.';
    if (s.contains('too-many-requests')) return 'محاولات كتير — استنى شوية وجرّب تاني.';
    if (s.contains('network')) return 'النت مش شغال. اتأكد من الاتصال وجرّب تاني.';
    if (s.contains('permission-denied')) return 'مش مسموح بالعملية دي.';
    return 'حصلت مشكلة: $s';
  }
}

// قيم مشروع Firebase (ehtewa) — مشروع أحمد على جوجل.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static const bool isConfigured = true;

  static FirebaseOptions get android => const FirebaseOptions(
        apiKey: 'AIzaSyDovLKo3djdRbs963vqKdbj-geRWyzMTrg',
        appId: '1:205870176821:android:8d75d25d772621e5e32f7c',
        messagingSenderId: '205870176821',
        projectId: 'ehtewa',
        storageBucket: 'ehtewa.firebasestorage.app',
      );
}

import io, os, re

os.chdir('/workspace/ehtewa')

# A) models: PhotoItem.storagePath
p = 'lib/models.dart'
s = open(p).read()
if "this.storagePath = '',\n    required this.createdAt,\n  });\n}\n\nclass AppUser" not in s:
    s = s.replace("""class PhotoItem {
  final String id;
  final bool isFree;
  final String thumb;
  final DateTime? createdAt;

  PhotoItem({required this.id, required this.isFree, required this.thumb, required this.createdAt});""",
"""class PhotoItem {
  final String id;
  final bool isFree;
  final String thumb;
  final String storagePath;
  final DateTime? createdAt;

  PhotoItem({
    required this.id,
    required this.isFree,
    required this.thumb,
    this.storagePath = '',
    required this.createdAt,
  });""")
    s = s.replace("""      isFree: (d['isFree'] ?? false) as bool,
      thumb: (d['thumb'] ?? '') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),""",
"""      isFree: (d['isFree'] ?? false) as bool,
      thumb: (d['thumb'] ?? '') as String,
      storagePath: (d['storagePath'] ?? '') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),""")
    open(p, 'w').write(s)
    print('models ok')
else:
    print('models already')

# B) storage service
p = 'lib/services/storage_service.dart'
s = open(p).read()
if 'signedPhotoUrl' not in s:
    s = s.replace("  static const String notifyFunction",
"""  /// لينك موقّع لصورة من باكِت الصور الخاص.
  static Future<String> signedPhotoUrl(String path) => _signed(path, 'photos');

  static const String notifyFunction""")
    s = s.replace("  static Future<String> signedVideoUrl(String path) async {",
                  "  static Future<String> signedVideoUrl(String path) => _signed(path, 'videos');\n\n  static Future<String> _signed(String path, String bucket) async {")
    s = s.replace("          body: jsonEncode({'path': path, 'idToken': idToken, 'bucket': 'videos'}),",
                  "          body: jsonEncode({'path': path, 'idToken': idToken, 'bucket': bucket}),")
    open(p, 'w').write(s)
    print('storage ok')
else:
    print('storage already')

# C) upload service
p = 'lib/services/upload_service.dart'
s = open(p).read()
if 'uploadPhoto' not in s:
    s = s.replace("  static Future<int> _durationSeconds(String path) async {",
"""  /// رفع صورة: الملف في باكِت الصور الخاص، وبيتسجّل في Firestore مع علامة مجاني/مقفول.
  static Future<String> uploadPhoto({
    required File image,
    required bool isFree,
    required String adminEmail,
    void Function(String stage)? onStage,
  }) async {
    final docId = _db.collection('photos').doc().id;
    final path = '$docId.jpg';
    onStage?.call('upload_photo');
    await StorageService.uploadFile(
      file: image,
      path: path,
      bucket: 'photos',
      contentType: 'image/jpeg',
    );
    onStage?.call('save');
    await _db.collection('photos').doc(docId).set({
      'isFree': isFree,
      'thumb': '',
      'storagePath': path,
      'createdBy': adminEmail,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _db.collection('photoLinks').doc(docId).set({
      'storagePath': path,
      'bucket': 'photos',
    });
    onStage?.call('done');
    return docId;
  }

  static Future<int> _durationSeconds(String path) async {""")
    open(p, 'w').write(s)
    print('upload ok')
else:
    print('upload already')

# D) admin service
p = 'lib/services/admin_service.dart'
s = open(p).read()
if 'deletePhoto' not in s:
    s = s.replace("  static Future<void> addPhoto({required String url, required bool isFree}) async {",
"""  static Future<void> deletePhoto(String id) async {
    await _db.collection('photos').doc(id).delete();
    await _db.collection('photoLinks').doc(id).delete().catchError((_) {});
  }

  static Future<void> addPhoto({required String url, required bool isFree}) async {""")
    open(p, 'w').write(s)
    print('admin service ok')
else:
    print('admin service already')

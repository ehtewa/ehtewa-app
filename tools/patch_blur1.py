import os
os.chdir('/workspace/ehtewa')

# ---------- models: thumbPath ----------
p = 'lib/models.dart'
s = open(p).read()
if 'thumbPath' not in s:
    s = s.replace("""  final String storagePath;
  final DateTime? createdAt;

  VideoItem({""",
"""  final String storagePath;
  final String thumbPath;
  final DateTime? createdAt;

  VideoItem({""")
    s = s.replace("""    this.storagePath = '',
    required this.createdAt,
  });""",
"""    this.storagePath = '',
    this.thumbPath = '',
    required this.createdAt,
  });""")
    s = s.replace("""      storagePath: (d['storagePath'] ?? '') as String,
      createdAt:""",
"""      storagePath: (d['storagePath'] ?? '') as String,
      thumbPath: (d['thumbPath'] ?? '') as String,
      createdAt:""")
    s = s.replace("""  final String storagePath;
  final DateTime? createdAt;

  PhotoItem({""",
"""  final String storagePath;
  final String thumbPath;
  final DateTime? createdAt;

  PhotoItem({""")
    s = s.replace("""    this.storagePath = '',
    required this.createdAt,
  });""",
"""    this.storagePath = '',
    this.thumbPath = '',
    required this.createdAt,
  });""")
    s = s.replace("""      storagePath: (d['storagePath'] ?? '') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),""",
"""      storagePath: (d['storagePath'] ?? '') as String,
      thumbPath: (d['thumbPath'] ?? '') as String,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),""")
    open(p, 'w').write(s)
    print('models ok')

# ---------- upload service: blurred public + clear private ----------
p = 'lib/services/upload_service.dart'
s = open(p).read()
if 'ImageTools' not in s:
    s = s.replace("import 'media_service.dart';", "import 'image_tools.dart';\nimport 'media_service.dart';")
    old_thumb = """    onStage?.call('upload_thumb');
    var thumbUrl = '';
    if (thumbPath != null) {
      thumbUrl = await StorageService.uploadThumb(File(thumbPath), '$docId.jpg');
    }"""
    new_thumb = """    onStage?.call('upload_thumb');
    var thumbUrl = '';
    var clearThumbPath = '';
    if (thumbPath != null) {
      final File frame = File(thumbPath);
      final File? clear = await ImageTools.clearThumb(frame);
      if (isFree) {
        // المجاني: الصورة الواضحة في الباكِت العام
        if (clear != null) thumbUrl = await StorageService.uploadThumb(clear, '$docId.jpg');
      } else {
        // المقفول: المغبشة في العام، والواضحة في باكِت خاص للمشتركين
        final File? blurred = await ImageTools.blurredThumb(frame);
        if (blurred != null) thumbUrl = await StorageService.uploadThumb(blurred, '$docId.jpg');
        if (clear != null) {
          clearThumbPath = '$docId.jpg';
          await StorageService.uploadFile(
            file: clear,
            path: clearThumbPath,
            bucket: 'thumbs_clear',
            contentType: 'image/jpeg',
          );
        }
      }
    }"""
    assert old_thumb in s
    s = s.replace(old_thumb, new_thumb)
    s = s.replace("""      'storagePath': videoPath,""",
                  """      'storagePath': videoPath,
      'thumbPath': clearThumbPath,""")

    old_photo = """    final docId = _db.collection('photos').doc().id;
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
      'storagePath': path,"""
    new_photo = """    final docId = _db.collection('photos').doc().id;
    final path = '$docId.jpg';
    onStage?.call('upload_photo');
    final File full = await ImageTools.resized(image) ?? image;
    await StorageService.uploadFile(
      file: full,
      path: path,
      bucket: 'photos',
      contentType: 'image/jpeg',
    );
    onStage?.call('thumb');
    var thumbUrl = '';
    var clearThumbPath = '';
    final File? clear = await ImageTools.clearThumb(image);
    if (isFree) {
      if (clear != null) thumbUrl = await StorageService.uploadThumb(clear, 'p_$docId.jpg');
    } else {
      final File? blurred = await ImageTools.blurredThumb(image);
      if (blurred != null) thumbUrl = await StorageService.uploadThumb(blurred, 'p_$docId.jpg');
      if (clear != null) {
        clearThumbPath = 'p_$docId.jpg';
        await StorageService.uploadFile(
          file: clear,
          path: clearThumbPath,
          bucket: 'photos_clear',
          contentType: 'image/jpeg',
        );
      }
    }
    onStage?.call('save');
    await _db.collection('photos').doc(docId).set({
      'isFree': isFree,
      'thumb': thumbUrl,
      'thumbPath': clearThumbPath,
      'storagePath': path,"""
    assert old_photo in s
    s = s.replace(old_photo, new_photo)
    open(p, 'w').write(s)
    print('upload ok')

# ---------- signed-url: collection mapping ----------
p = 'supabase/functions/signed-url/index.ts'
s = open(p).read()
if "bucket.startsWith('photos')" not in s:
    s = s.replace("const collection = bucket === 'photos' ? 'photos' : 'videos';",
                  "const collection = bucket.startsWith('photos') ? 'photos' : 'videos';")
    open(p, 'w').write(s)
    print('fn ok')

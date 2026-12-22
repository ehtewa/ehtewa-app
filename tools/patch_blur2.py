import os
os.chdir('/workspace/ehtewa')

# ---------- ui.dart: clear thumb for unlocked videos ----------
p = 'lib/widgets/ui.dart'
s = open(p).read()
if 'ClearThumb' not in s:
    s = s.replace("import '../models.dart';",
                  "import '../models.dart';\nimport '../services/storage_service.dart';")
    s = s.replace("AppThumb(url: video.thumb, seed: video.id.hashCode),",
                  "ClearThumb(video: video, unlocked: !locked),")
    s += """

/// صورة الفيديو: المغبشة للكل، والواضحة بس للي مفتوح له (مشترك/أدمن/مجاني).
class ClearThumb extends StatelessWidget {
  final VideoItem video;
  final bool unlocked;
  const ClearThumb({super.key, required this.video, required this.unlocked});

  @override
  Widget build(BuildContext context) {
    final String clearPath = video.thumbPath;
    if (!unlocked || clearPath.isEmpty) {
      return AppThumb(url: video.thumb, seed: video.id.hashCode);
    }
    return FutureBuilder<String?>(
      future: StorageService.signedObjectUrl(clearPath, 'thumbs_clear'),
      builder: (BuildContext context, AsyncSnapshot<String?> snap) {
        final String? url = snap.data;
        if (url == null || url.isEmpty) {
          return AppThumb(url: video.thumb, seed: video.id.hashCode);
        }
        return AppThumb(url: url, seed: video.id.hashCode);
      },
    );
  }
}
"""
    open(p, 'w').write(s)
    print('ui ok')

# ---------- storage service: generic signed object ----------
p = 'lib/services/storage_service.dart'
s = open(p).read()
if 'signedObjectUrl' not in s:
    s = s.replace("  /// لينك موقّع لصورة من باكِت الصور الخاص.",
                  "  /// لينك موقّع لأي ملف في باكِت خاص (بيتحقق من الاشتراك على السيرفر).\n  static Future<String> signedObjectUrl(String path, String bucket) => _signed(path, bucket);\n\n  /// لينك موقّع لصورة من باكِت الصور الخاص.")
    open(p, 'w').write(s)
    print('storage ok')

# ---------- photos screen: clear for unlocked ----------
p = 'lib/screens/photos_screen.dart'
s = open(p).read()
if 'signedObjectUrl' not in s:
    s = s.replace("""    if (photo.thumb.isNotEmpty) {
      return AppThumb(url: photo.thumb, seed: photo.id.hashCode);
    }""",
"""    if (!locked && photo.thumbPath.isNotEmpty) {
      return FutureBuilder<String?>(
        future: StorageService.signedObjectUrl(photo.thumbPath, 'photos_clear'),
        builder: (BuildContext context, AsyncSnapshot<String?> snap) {
          final String? url = snap.data;
          if (url == null || url.isEmpty) {
            return photo.thumb.isEmpty
                ? Container(color: C.card2)
                : AppThumb(url: photo.thumb, seed: photo.id.hashCode);
          }
          return AppThumb(url: url, seed: photo.id.hashCode);
        },
      );
    }
    if (photo.thumb.isNotEmpty) {
      return AppThumb(url: photo.thumb, seed: photo.id.hashCode);
    }""")
    open(p, 'w').write(s)
    print('photos ok')

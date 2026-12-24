import '../l10n.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../services/content_service.dart';
import 'package:share_plus/share_plus.dart';

import '../services/deep_link_service.dart';
import '../services/storage_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'subscribe_screen.dart';

class PhotosScreen extends StatelessWidget {
  final AppUser user;
  const PhotosScreen({super.key, required this.user});

  void _open(BuildContext context, PhotoItem p) {
    final locked = !p.isFree && !user.isSubscriber && !user.isAdmin;
    if (locked) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => SubscribeScreen(user: user)),
      );
      return;
    }
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) {
        return FutureBuilder<String?>(
          future: _photoUrl(p),
          builder: (BuildContext c, AsyncSnapshot<String?> snap) {
            final url = snap.data;
            return Dialog(
              backgroundColor: C.card,
              insetPadding: EdgeInsets.all(16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: SizedBox(
                height: 460,
                child: Column(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                        child: url == null
                            ? Center(child: CircularProgressIndicator(color: C.orange))
                            : AppThumb(url: url, seed: p.id.hashCode, fit: BoxFit.contain),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        TextButton.icon(
                          onPressed: () => SharePlus.instance.share(
                            ShareParams(
                              text: '${tr('صورة من احتواء')}\n${DeepLinkService.photoLinkFor(p.id)}',
                            ),
                          ),
                          icon: const Icon(Icons.share_rounded, size: 18, color: C.orange),
                          label: Text(tr('شارك'), style: const TextStyle(color: C.orange)),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: Text(tr('إغلاق'), style: TextStyle(color: C.orange)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<String?> _photoUrl(PhotoItem p) async {
    if (p.storagePath.isNotEmpty) {
      try {
        return await StorageService.signedPhotoUrl(p.storagePath);
      } catch (_) {
        return null;
      }
    }
    return ContentService.photoUrl(p.id);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<PhotoItem>>(
      stream: ContentService.photos(),
      builder: (BuildContext context, AsyncSnapshot<List<PhotoItem>> snap) {
        final photos = snap.data ?? <PhotoItem>[];
        return Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  Spacer(),
                  Text(tr('الصور'), style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Spacer(),
                  Text(
                    '${photos.length} ${currentLang == 'ar' ? 'صورة' : 'photos'}',
                    style: TextStyle(color: C.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            SizedBox(height: 12),
            Expanded(
              child: snap.connectionState == ConnectionState.waiting
                  ? Center(child: CircularProgressIndicator(color: C.orange))
                  : photos.isEmpty
                      ? EmptyState(
                          title: tr('مفيش صور لسه'),
                          subtitle: tr('الصور هتنزل هنا أول ما تتضاف.'),
                          icon: Icons.photo_library_outlined,
                        )
                      : GridView.builder(
                          padding: EdgeInsets.fromLTRB(16, 0, 16, 20),
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 0.72,
                          ),
                          itemCount: photos.length,
                          itemBuilder: (BuildContext context, int i) {
                            final p = photos[i];
                            final locked = !p.isFree && !user.isSubscriber && !user.isAdmin;
                            return GestureDetector(
                              onTap: () => _open(context, p),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    _PhotoThumb(photo: p, locked: locked),
                                    if (p.title.trim().isNotEmpty)
                                      Positioned(
                                        left: 0,
                                        right: 0,
                                        bottom: 0,
                                        child: Container(
                                          padding: const EdgeInsets.fromLTRB(8, 16, 8, 7),
                                          decoration: const BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: <Color>[Colors.transparent, Colors.black87],
                                            ),
                                          ),
                                          child: Text(
                                            p.title.trim(),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 10.5,
                                              height: 1.35,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    Positioned(
                                      top: 4,
                                      left: 4,
                                      child: GestureDetector(
                                        onTap: () => SharePlus.instance.share(
                                          ShareParams(
                                            text: '${tr('صورة من احتواء')}\n${DeepLinkService.photoLinkFor(p.id)}',
                                          ),
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.all(5),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withValues(alpha: 0.55),
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(Icons.share_rounded, size: 14, color: Colors.white),
                                        ),
                                      ),
                                    ),
                                    if (locked)
                                      Container(
                                        color: Colors.black.withValues(alpha: 0.55),
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Container(
                                              width: 34,
                                              height: 34,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: C.card2,
                                                border: Border.all(
                                                  color: C.orange.withValues(alpha: 0.6),
                                                ),
                                              ),
                                              child: Icon(Icons.lock_outline, color: C.orange, size: 16),
                                            ),
                                            SizedBox(height: 6),
                                            Text(tr('مشتركين'), style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        );
      },
    );
  }
}


class _PhotoThumb extends StatelessWidget {
  final PhotoItem photo;
  final bool locked;
  const _PhotoThumb({required this.photo, required this.locked});

  @override
  Widget build(BuildContext context) {
    if (!locked && photo.thumbPath.isNotEmpty) {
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
    }
    if (locked || photo.storagePath.isEmpty) {
      return Container(color: C.card2);
    }
    return FutureBuilder<String?>(
      future: StorageService.signedPhotoUrl(photo.storagePath),
      builder: (BuildContext context, AsyncSnapshot<String?> snap) {
        if (snap.data == null) return Container(color: C.card2);
        return AppThumb(url: snap.data!, seed: photo.id.hashCode);
      },
    );
  }
}

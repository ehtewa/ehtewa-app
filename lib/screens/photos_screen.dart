import '../l10n.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../services/content_service.dart';
import 'package:share_plus/share_plus.dart';

import '../services/deep_link_service.dart';
import '../services/photo_social.dart';
import '../services/storage_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'photo_view_screen.dart';

class PhotosScreen extends StatelessWidget {
  final AppUser user;
  const PhotosScreen({super.key, required this.user});

  void _open(BuildContext context, PhotoItem p) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PhotoViewScreen(user: user, photo: p)),
    );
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
                                    if (p.isFree)
                                    Positioned(
                                      top: 4,
                                      left: 4,
                                      child: GestureDetector(
                                        onTap: () => SharePlus.instance.share(
                                          ShareParams(
                                            text: '${p.title.trim().isNotEmpty ? p.title.trim() : tr('صورة من احتواء')}\n${DeepLinkService.photoLinkFor(p.id)}',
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
                                    Positioned(
                                      bottom: 4,
                                      right: 4,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          StreamBuilder<bool>(
                                            stream: PhotoSocial.liked(p.id, user.uid),
                                            builder: (BuildContext c, AsyncSnapshot<bool> s2) {
                                              final bool liked = s2.data ?? false;
                                              return _PhotoAction(
                                                icon: liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                                active: liked,
                                                onTap: () async {
                                                  try {
                                                    await PhotoSocial.setLike(p.id, user.uid, !liked);
                                                  } catch (_) {}
                                                },
                                              );
                                            },
                                          ),
                                          const SizedBox(width: 4),
                                          _PhotoAction(
                                            icon: Icons.mode_comment_outlined,
                                            onTap: () => _open(context, p),
                                          ),
                                        ],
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


/// زرار صغير فوق صورة في الشبكة.
class _PhotoAction extends StatelessWidget {
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  const _PhotoAction({required this.icon, required this.onTap, this.active = false});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 14, color: active ? C.orange : Colors.white),
      ),
    );
  }
}

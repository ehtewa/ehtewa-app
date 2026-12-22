import 'package:flutter/material.dart';

import '../models.dart';
import '../services/content_service.dart';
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
          future: ContentService.photoUrl(p.id),
          builder: (BuildContext c, AsyncSnapshot<String?> snap) {
            final url = snap.data;
            return Dialog(
              backgroundColor: C.card,
              insetPadding: const EdgeInsets.all(16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: SizedBox(
                height: 460,
                child: Column(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                        child: url == null
                            ? const Center(child: CircularProgressIndicator(color: C.orange))
                            : AppThumb(url: url, seed: p.id.hashCode, fit: BoxFit.contain),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('إغلاق', style: TextStyle(color: C.orange)),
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

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<PhotoItem>>(
      stream: ContentService.photos(),
      builder: (BuildContext context, AsyncSnapshot<List<PhotoItem>> snap) {
        final photos = snap.data ?? const <PhotoItem>[];
        return Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  Spacer(),
                  Text('الصور', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Spacer(),
                  Text(
                    '${photos.length} صورة',
                    style: const TextStyle(color: C.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: snap.connectionState == ConnectionState.waiting
                  ? const Center(child: CircularProgressIndicator(color: C.orange))
                  : photos.isEmpty
                      ? const EmptyState(
                          title: 'مفيش صور لسه',
                          subtitle: 'الصور هتنزل هنا أول ما تتضاف.',
                          icon: Icons.photo_library_outlined,
                        )
                      : GridView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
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
                                    AppThumb(url: p.thumb, seed: p.id.hashCode),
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
                                              child: const Icon(Icons.lock_outline, color: C.orange, size: 16),
                                            ),
                                            const SizedBox(height: 6),
                                            const Text('مشتركين', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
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

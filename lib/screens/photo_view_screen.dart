import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/content_service.dart';
import '../services/deep_link_service.dart';
import '../services/storage_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'subscribe_screen.dart';

/// شاشة صورة واحدة — بتتفتح من لينك المشاركة أو من شبكة الصور.
class PhotoViewScreen extends StatefulWidget {
  final AppUser user;
  final PhotoItem? photo;
  final String? photoId;
  const PhotoViewScreen({super.key, required this.user, this.photo, this.photoId});

  @override
  State<PhotoViewScreen> createState() => _PhotoViewScreenState();
}

class _PhotoViewScreenState extends State<PhotoViewScreen> {
  PhotoItem? _photo;
  String? _url;
  bool _loading = true;

  bool get _locked {
    final PhotoItem? p = _photo;
    if (p == null) return false;
    return !p.isFree && !widget.user.isSubscriber && !widget.user.isAdmin;
  }

  @override
  void initState() {
    super.initState();
    _photo = widget.photo;
    _load();
  }

  Future<void> _load() async {
    PhotoItem? p = _photo;
    if (p == null && widget.photoId != null) {
      p = await ContentService.photoById(widget.photoId!);
    }
    if (p == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    String? url;
    if (!(!p.isFree && !widget.user.isSubscriber && !widget.user.isAdmin)) {
      try {
        if (p.storagePath.isNotEmpty) {
          url = await StorageService.signedPhotoUrl(p.storagePath);
        } else {
          url = await ContentService.photoUrl(p.id);
        }
      } catch (_) {
        url = null;
      }
    }
    if (!mounted) return;
    setState(() {
      _photo = p;
      _url = url;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    final PhotoItem? p = _photo;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: (p != null && p.title.trim().isNotEmpty)
            ? Text(
                p.title.trim(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              )
            : null,
        actions: [
          if (p != null)
            IconButton(
              icon: const Icon(Icons.share_rounded, size: 20),
              onPressed: () => SharePlus.instance.share(
                ShareParams(text: '${tr('صورة من احتواء')}\n${DeepLinkService.photoLinkFor(p.id)}'),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: C.orange))
          : p == null
              ? Center(child: Text(t.t('video_missing')))
              : Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: _locked
                            ? Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (p.thumb.isNotEmpty)
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(18),
                                      child: Image.network(p.thumb, height: 320, fit: BoxFit.cover),
                                    ),
                                  const SizedBox(height: 18),
                                  const LockBox(),
                                  const SizedBox(height: 12),
                                  Text(t.t('subscribers_only'), style: const TextStyle(color: C.muted)),
                                  const SizedBox(height: 14),
                                  SizedBox(
                                    width: 220,
                                    child: PrimaryButton(
                                      label: t.t('open_with_sub'),
                                      onPressed: () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => SubscribeScreen(user: widget.user),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : InteractiveViewer(
                                child: _url == null
                                    ? Text(t.t('video_missing'))
                                    : Image.network(_url!, fit: BoxFit.contain),
                              ),
                      ),
                    ),
                  ],
                ),
    );
  }
}

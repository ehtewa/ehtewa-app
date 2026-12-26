import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/chat_media_service.dart';
import '../services/social_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';

/// شاشة إنشاء منشور جديد: نص، صورة، أو فيديو.
class PostComposerScreen extends StatefulWidget {
  final AppUser user;
  const PostComposerScreen({super.key, required this.user});

  @override
  State<PostComposerScreen> createState() => _PostComposerScreenState();
}

class _PostComposerScreenState extends State<PostComposerScreen> {
  final TextEditingController _text = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  File? _file;
  String _type = 'text';
  bool _posting = false;
  double _progress = 0;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick(bool video) async {
    try {
      final XFile? picked = video
          ? await _picker.pickVideo(source: ImageSource.gallery, maxDuration: const Duration(minutes: 5))
          : await _picker.pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 88);
      if (picked == null) return;
      setState(() {
        _file = File(picked.path);
        _type = video ? 'video' : 'image';
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('مش قادر أفتح الصور. جرّب تاني.'))),
      );
    }
  }

  bool _free = false;

  Future<void> _post() async {
    if (_posting) return;
    final String text = _text.text.trim();
    if (text.isEmpty && _file == null) return;
    setState(() {
      _posting = true;
      _progress = 0;
    });
    try {
      String path = '';
      if (_file != null) {
        if (_type == 'video') {
          path = await ChatMediaService.uploadVideo(
            _file!,
            onProgress: (int sent, int total, double speed, int attempt) {
              if (!mounted || total <= 0) return;
              setState(() => _progress = (sent / total).clamp(0, 1).toDouble());
            },
          );
        } else {
          path = await ChatMediaService.uploadImage(_file!);
        }
      }
      await SocialService.createPost(
        text: text,
        type: _file == null ? 'text' : _type,
        mediaPath: path,
        isFree: _free,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _posting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${tr('المنشور مبعتش — جرّب تاني.')}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(tr('منشور جديد'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 12, left: 12),
            child: TextButton(
              onPressed: _posting ? null : _post,
              child: Text(
                _posting ? '...' : tr('نشر'),
                style: const TextStyle(color: C.orange, fontWeight: FontWeight.w700, fontSize: 14),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: <Widget>[
          TextField(
            controller: _text,
            maxLines: 6,
            minLines: 3,
            maxLength: 2000,
            style: const TextStyle(fontSize: 14.5, height: 1.6),
            decoration: InputDecoration(
              hintText: tr('اكتب حاجة...'),
              filled: true,
              fillColor: C.card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: C.line),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: C.line),
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (_file != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: C.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: C.line),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    _type == 'video' ? Icons.videocam_rounded : Icons.image_rounded,
                    color: C.orange,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _type == 'video' ? tr('فيديو جاهز للرفع') : tr('صورة جاهزة للرفع'),
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                  IconButton(
                    onPressed: _posting
                        ? null
                        : () => setState(() {
                              _file = null;
                              _type = 'text';
                            }),
                    icon: const Icon(Icons.close_rounded, size: 18, color: C.muted),
                  ),
                ],
              ),
            ),
          if (_posting)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: _progress,
                  minHeight: 6,
                  backgroundColor: C.card2,
                  color: C.orange,
                ),
              ),
            ),
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: C.line),
            ),
            child: Row(
              children: <Widget>[
                Icon(_free ? Icons.lock_open_rounded : Icons.lock_rounded,
                    color: _free ? const Color(0xFF4BC26D) : C.orange, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(_free ? tr('مجاني للكل') : tr('للمشتركين بس'),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      Text(
                        _free ? tr('أي مستخدم يقدر يشوفه') : tr('هيبان مقفول لغير المشتركين'),
                        style: const TextStyle(fontSize: 10.5, color: C.muted),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _free,
                  activeThumbColor: const Color(0xFF4BC26D),
                  onChanged: _posting ? null : (bool v) => setState(() => _free = v),
                ),
              ],
            ),
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: GhostButton(
                  label: tr('صورة'),
                  icon: Icons.image_outlined,
                  onPressed: _posting ? null : () => _pick(false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GhostButton(
                  label: tr('فيديو'),
                  icon: Icons.videocam_outlined,
                  onPressed: _posting ? null : () => _pick(true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            tr('أي حد في احتواء هيشوف المنشور في الفيد.'),
            style: const TextStyle(fontSize: 11.5, color: C.muted),
          ),
          const SizedBox(height: 4),
          Text(
            '${t.t('شارك')} · ${tr('احتواء')}',
            style: const TextStyle(fontSize: 11, color: C.muted),
          ),
        ],
      ),
    );
  }
}

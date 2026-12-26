import 'package:flutter/material.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/story_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'stories_screen.dart';

/// تاب «قصص تاريخية» في لوحة الأدمن: لصق لينك يوتيوب وإضافة، وحذف.
class AdminStoriesTab extends StatefulWidget {
  const AdminStoriesTab({super.key});

  @override
  State<AdminStoriesTab> createState() => _AdminStoriesTabState();
}

class _AdminStoriesTabState extends State<AdminStoriesTab> {
  final TextEditingController _url = TextEditingController();
  bool _adding = false;
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final String link = _url.text.trim();
    if (link.isEmpty || _adding) return;
    setState(() {
      _adding = true;
      _error = null;
    });
    try {
      await StoryService.add(link);
      _url.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('القصة اتضافت'))),
      );
    } on StoryError {
      if (mounted) setState(() => _error = tr('اللينك مش يوتيوب. حط لينك فيديو من يوتيوب.'));
    } catch (e) {
      if (mounted) setState(() => _error = '${tr('مش قادر يضيف القصة — جرّب تاني.')}\n$e');
    }
    if (mounted) setState(() => _adding = false);
  }

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
      children: <Widget>[
        Text(tr('ضيف قصة من يوتيوب'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        TextField(
          controller: _url,
          keyboardType: TextInputType.url,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.left,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _add(),
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            hintText: 'https://www.youtube.com/watch?v=...',
            filled: true,
            fillColor: C.card,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: C.line),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: C.line),
            ),
          ),
        ),
        const SizedBox(height: 10),
        PrimaryButton(
          label: tr('إضافة'),
          icon: Icons.add_rounded,
          loading: _adding,
          onPressed: _adding ? null : _add,
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: C.orange.withValues(alpha: 0.6)),
            ),
            child: Text(_error!, style: const TextStyle(fontSize: 12, color: C.muted, height: 1.6)),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: <Widget>[
            const Icon(Icons.menu_book_outlined, size: 17, color: C.orange),
            const SizedBox(width: 6),
            Text(t.t('stories_admin_list'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          ],
        ),
        const SizedBox(height: 10),
        StreamBuilder<List<StoryItem>>(
          stream: StoryService.stories(),
          builder: (BuildContext context, AsyncSnapshot<List<StoryItem>> snap) {
            if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 30),
                child: Center(child: CircularProgressIndicator(color: C.orange)),
              );
            }
            final List<StoryItem> list = snap.data ?? const <StoryItem>[];
            if (list.isEmpty) {
              return EmptyState(
                title: tr('مفيش قصص لسه'),
                subtitle: tr('الصق لينك يوتيوب فوق وأول قصة هتظهر هنا.'),
                icon: Icons.menu_book_outlined,
              );
            }
            return Column(
              children: <Widget>[
                for (final StoryItem s in list)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: C.card,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: C.line),
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 64,
                          height: 38,
                          decoration: BoxDecoration(
                            color: C.card2,
                            borderRadius: BorderRadius.circular(6),
                            gradient: s.thumb.isEmpty ? thumbGradient(s.id.hashCode) : null,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: StoryThumb(story: s),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                s.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, height: 1.4),
                              ),
                              Text(
                                s.channel.isEmpty ? tr('يوتيوب') : s.channel,
                                style: const TextStyle(fontSize: 10, color: C.muted),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () async {
                            final bool? ok = await showDialog<bool>(
                              context: context,
                              builder: (BuildContext ctx) => AlertDialog(
                                backgroundColor: C.card,
                                title: Text(tr('حذف القصة؟'), style: const TextStyle(fontSize: 15)),
                                content: Text(tr('هتتشال من القسم خالص.'),
                                    style: const TextStyle(fontSize: 12.5, color: C.muted)),
                                actions: <Widget>[
                                  TextButton(
                                      onPressed: () => Navigator.of(ctx).pop(false),
                                      child: Text(tr('إلغاء'))),
                                  TextButton(
                                    onPressed: () => Navigator.of(ctx).pop(true),
                                    child: Text(tr('حذف'), style: const TextStyle(color: C.orange)),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) await StoryService.delete(s.id);
                          },
                          icon: const Icon(Icons.delete_outline_rounded, size: 19, color: C.muted),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

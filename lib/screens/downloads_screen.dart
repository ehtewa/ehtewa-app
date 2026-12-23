import 'package:flutter/material.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/user_data_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'video_detail_screen.dart';

class DownloadsScreen extends StatelessWidget {
  final AppUser user;
  const DownloadsScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(t.t('download'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: UserDataService.downloads(user.uid),
        builder: (BuildContext context, AsyncSnapshot<List<Map<String, dynamic>>> snap) {
          final list = snap.data ?? const <Map<String, dynamic>>[];
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: C.orange));
          }
          if (list.isEmpty) {
            return EmptyState(
              title: t.t('no_favorites'),
              subtitle: t.t('download'),
              icon: Icons.download_rounded,
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            itemBuilder: (BuildContext context, int i) {
              final m = list[i];
              final String id = (m['id'] ?? '') as String;
              final String title = (m['title'] ?? '') as String;
              final String thumb = (m['thumb'] ?? '') as String;
              final int durationSec = (m['durationSec'] as num?)?.toInt() ?? 0;
              final VideoItem item = VideoItem(
                id: id,
                title: title,
                description: '',
                durationSec: durationSec,
                isFree: true,
                thumb: thumb,
                views: 0,
                likes: 0,
                category: 'dance',
                isNew: false,
                createdAt: null,
              );
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(width: 62, height: 46, child: AppThumb(url: thumb, seed: id.hashCode)),
                ),
                title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                subtitle: Text(t.t('downloaded'), style: const TextStyle(fontSize: 11, color: C.muted)),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => VideoDetailScreen(user: user, video: item)),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: C.muted, size: 20),
                  onPressed: () => UserDataService.deleteDownload(user.uid, id),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

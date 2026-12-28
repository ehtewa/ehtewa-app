import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../l10n.dart';
import '../models.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/share_service.dart';
import '../services/storage_service.dart';
import '../services/tus_uploader.dart';
import '../services/upload_service.dart';
import '../services/admin_service.dart';
import '../services/invite_service.dart';
import '../services/chat_service.dart';
import '../services/content_service.dart';
import '../services/social_service.dart';
import 'admin_posts_tab.dart';
import 'admin_stories_tab.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'admin_comments_tab.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 10, vsync: this);

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: C.bg,
        elevation: 0,
        title: Text(L.of(context).t('admin_panel'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        bottom: TabBar(
          controller: _tab,
          isScrollable: true,
          labelColor: C.orange,
          unselectedLabelColor: C.muted,
          indicatorColor: C.orange,
          tabs: [
            Tab(text: L.of(context).t('admin_users')),
            Tab(text: L.of(context).t('admin_posts')),
            Tab(text: tr('التعليقات')),
            Tab(text: L.of(context).t('stories')),
            Tab(text: L.of(context).t('admin_videos')),
            Tab(text: L.of(context).t('photos')),
            Tab(text: L.of(context).t('admin_payments')),
            Tab(text: L.of(context).t('admin_messages')),
            Tab(text: L.of(context).t('admin_invites')),
            Tab(text: tr('البلاغات')),
            Tab(text: L.of(context).t('admin_settings')),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: const [
          UsersTab(),
          AdminPostsTab(),
          AdminCommentsTab(),
          AdminStoriesTab(),
          _VideosTab(),
          _PhotosTab(),
          _PaymentsTab(),
          _MessagesTab(),
          _InvitesTab(),
          _ReportsTab(),
          _SettingsTab(),
        ],
      ),
    );
  }
}

class _VideosTab extends StatefulWidget {
  const _VideosTab();

  @override
  State<_VideosTab> createState() => _VideosTabState();
}

class _VideosTabState extends State<_VideosTab> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _desc = TextEditingController();
  bool _free = false;
  bool _isStory = false;
  String _category = 'dance';
  XFile? _picked;
  bool _uploading = false;
  String _stage = '';
  String? _error;
  double _pct = 0;
  double _speed = 0;
  int _attempt = 0;
  String _log = '';
  bool _hasPending = false;

  @override
  void initState() {
    super.initState();
    UploadService.pendingUpload().then((Map<String, dynamic>? p) {
      if (mounted && p != null) setState(() => _hasPending = true);
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final XFile? file = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (file == null) return;
    setState(() {
      _picked = file;
      _error = null;
    });
  }

  String _stageLabel(String stage) {
    switch (stage) {
      case 'compress':
        return 'بيضغط الفيديو على ٧٢٠...';
      case 'thumb':
        return 'بياخد الصورة المصغرة...';
      case 'upload_video':
        return 'بيرفع الفيديو... (ممكن ياخد دقايق)';
      case 'upload_thumb':
        return 'بيرفع الصورة...';
      case 'save':
        return 'بيحفظ بيانات الفيديو...';
      case 'notify':
        return 'بيبعت الإشعار...';
      default:
        return 'بيخلص...';
    }
  }

  void _onProgress(int sent, int total, double speed, int attempt) {
    if (!mounted) return;
    setState(() {
      _pct = total == 0 ? 0 : sent / total;
      _speed = speed;
      _attempt = attempt;
    });
  }

  Future<void> _upload() async {
    if (_picked == null) {
      setState(() => _error = 'اختار فيديو من الموبايل الأول.');
      return;
    }
    if (_title.text.trim().isEmpty) {
      setState(() => _error = 'اكتب عنوان للفيديو.');
      return;
    }
    setState(() {
      _uploading = true;
      _error = null;
      _stage = 'compress';
      _pct = 0;
      _speed = 0;
      _log = '';
    });
    try {
      await UploadService.uploadVideo(
        video: File(_picked!.path),
        title: _title.text,
        description: _desc.text,
        isFree: _free,
        isStory: _isStory,
        category: _isStory ? 'stories' : _category,
        adminEmail: FirebaseAuth.instance.currentUser?.email ?? '',
        onStage: (String v) {
          if (mounted) setState(() => _stage = v);
        },
        onProgress: _onProgress,
        onLog: (String m) {
          if (mounted) setState(() => _log = m);
        },
      );
      if (!mounted) return;
      _title.clear();
      _desc.clear();
      setState(() {
        _picked = null;
        _hasPending = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L.of(context).t('upload_done'))),
      );
    } catch (e) {
      if (!mounted) return;
      final String msg = e is TusException ? e.arabic : 'حصل خطأ مش متوقع';
      final bool canResume = await UploadService.pendingUpload() != null;
      if (!mounted) return;
      setState(() {
        _error = canResume
            ? '$msg. الرفع اتحفظ عند ${(_pct * 100).toStringAsFixed(0)}% — دوس «كمّل الرفع».'
            : '$msg. جرّب تختار الفيديو وتعمل رفع من جديد.';
        _hasPending = canResume;
      });
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _resume() async {
    setState(() {
      _uploading = true;
      _error = null;
      _stage = 'upload_video';
      _log = '';
    });
    try {
      await UploadService.resumePending(
        onStage: (String v) {
          if (mounted) setState(() => _stage = v);
        },
        onProgress: _onProgress,
        onLog: (String m) {
          if (mounted) setState(() => _log = m);
        },
      );
      if (!mounted) return;
      setState(() {
        _hasPending = false;
        _picked = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L.of(context).t('upload_done'))),
      );
    } catch (e) {
      if (!mounted) return;
      final String msg = e is TusException ? e.arabic : 'حصل خطأ مش متوقع';
      setState(() => _error = msg);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GestureDetector(
          onTap: _uploading ? null : _pick,
          child: Container(
            height: 110,
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _picked == null ? C.line : C.orange.withValues(alpha: 0.6)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _picked == null ? Icons.video_library_rounded : Icons.check_circle_rounded,
                  color: _picked == null ? C.muted : C.orange,
                  size: 28,
                ),
                const SizedBox(height: 8),
                Text(
                  _picked == null ? t.t('pick_video') : _picked!.path.split('/').last,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: _picked == null ? C.muted : C.text),
                ),
                if (_picked != null) ...[
                  const SizedBox(height: 4),
                  Text(t.t('compress_note'), style: const TextStyle(fontSize: 10.5, color: C.muted)),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        AppField(label: t.t('video_title'), controller: _title, hint: 'مثال: رقصة النور — الجزء الأول'),
        const SizedBox(height: 12),
        AppField(label: t.t('video_desc'), controller: _desc, hint: 'وصف قصير', maxLines: 3),
        const SizedBox(height: 12),
        Row(
          children: [
            Pill(
              label: t.t('type_dance'),
              selected: _category == 'dance',
              onTap: () => setState(() => _category = 'dance'),
            ),
            const SizedBox(width: 8),
            Pill(
              label: t.t('type_gym'),
              selected: _category == 'gym',
              onTap: () => setState(() => _category = 'gym'),
            ),
            const Spacer(),
            Text(t.t('free_switch'), style: const TextStyle(fontSize: 13, color: C.muted)),
            Switch(
              value: _free,
              activeThumbColor: C.orange,
              onChanged: (bool v) => setState(() => _free = v),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Text('قصة تاريخية', style: const TextStyle(fontSize: 13, color: C.muted)),
            Switch(
              value: _isStory,
              activeThumbColor: C.orange,
              onChanged: (bool v) => setState(() => _isStory = v),
            ),
            const Spacer(),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: C.orange, fontSize: 12)),
        ],
        const SizedBox(height: 14),
        if (_uploading) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_stageLabel(_stage)} ${_pct > 0 ? '${(_pct * 100).toStringAsFixed(0)}%' : ''}',
                  style: const TextStyle(fontSize: 12, color: C.muted),
                ),
              ),
              if (_pct > 0)
                Text(
                  '${(_speed / 1048576).toStringAsFixed(1)} م.ب/ث',
                  style: const TextStyle(fontSize: 11, color: C.orange),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: _pct == 0 ? null : _pct,
              minHeight: 8,
              backgroundColor: C.card2,
              valueColor: const AlwaysStoppedAnimation<Color>(C.orange),
            ),
          ),
          if (_attempt > 0) ...[
            const SizedBox(height: 6),
            Text(
              'بيحاول تاني... (محاولة $_attempt)',
              style: const TextStyle(fontSize: 11, color: C.orange),
            ),
          ],
          if (_log.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(_log, style: const TextStyle(fontSize: 11, color: C.muted)),
          ],
          const SizedBox(height: 12),
        ],
        PrimaryButton(
          label: _uploading ? t.t('uploading') : t.t('upload'),
          loading: _uploading,
          onPressed: _uploading ? null : _upload,
        ),
        if (_hasPending && !_uploading) ...[
          const SizedBox(height: 10),
          GhostButton(
            label: 'كمّل الرفع اللي اتقطع',
            icon: Icons.refresh_rounded,
            onPressed: _resume,
          ),
        ],
        const SizedBox(height: 24),
        SectionHeader(title: t.t('existing_videos')),
        StreamBuilder<List<VideoItem>>(
          stream: ContentService.videos(),
          builder: (BuildContext context, AsyncSnapshot<List<VideoItem>> snap) {
            final list = snap.data ?? const <VideoItem>[];
            if (list.isEmpty) {
              return const EmptyState(title: 'مفيش فيديوهات', subtitle: 'ضيف أول فيديو من فوق.');
            }
            return Column(
              children: [
                for (final VideoItem v in list)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 60,
                        height: 44,
                        child: AppThumb(url: v.thumb, seed: v.id.hashCode),
                      ),
                    ),
                    title: Text(v.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                    subtitle: Text(
                      '${v.isFree ? t.t('free') : t.t('subscribers')} · ${v.category == 'gym' ? t.t('type_gym') : t.t('type_dance')}',
                      style: const TextStyle(fontSize: 11, color: C.muted),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: C.muted, size: 20),
                      onPressed: () async {
                        if (v.storagePath.isNotEmpty) {
                          await StorageService.deleteObject(bucket: 'videos', path: v.storagePath);
                        }
                        await AdminService.deleteVideo(v.id);
                      },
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

class _PaymentsTab extends StatelessWidget {
  const _PaymentsTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<PaymentRequest>>(
      stream: AdminService.payments(),
      builder: (BuildContext context, AsyncSnapshot<List<PaymentRequest>> snap) {
        final list = snap.data ?? const <PaymentRequest>[];
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: C.orange));
        }
        if (list.isEmpty) {
          return const EmptyState(
            title: 'مفيش طلبات دفع',
            subtitle: 'أول ما حد يبعت سكرين تحويل هتلاقيه هنا.',
            icon: Icons.receipt_long_outlined,
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final PaymentRequest p in list)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: C.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: UserName(uid: p.uid, fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        Badge3D(
                          label: p.status == 'pending'
                              ? 'منتظر'
                              : p.status == 'approved'
                                  ? 'تم'
                                  : 'مرفوض',
                          filled: p.status == 'approved',
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${p.amount} ج.م · ${p.days} يوم · ${timeAgo(p.createdAt)}',
                      style: const TextStyle(fontSize: 11.5, color: C.muted),
                    ),
                    if (p.screenshot.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTap: () {
                          showDialog<void>(
                            context: context,
                            builder: (BuildContext ctx) => Dialog(
                              backgroundColor: C.card,
                              insetPadding: const EdgeInsets.all(16),
                              child: SizedBox(
                                height: 460,
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: Image.memory(base64Decode(p.screenshot), fit: BoxFit.contain),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.of(ctx).pop(),
                                      child: const Text('إغلاق', style: TextStyle(color: C.orange)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.memory(
                            base64Decode(p.screenshot),
                            height: 130,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    ],
                    if (p.status == 'pending') ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: PrimaryButton(
                              label: 'موافقة وتفعيل',
                              onPressed: () async {
                                try {
                                  await AdminService.approve(p);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('تم التفعيل.')),
                                    );
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('حصلت مشكلة: $e')),
                                    );
                                  }
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: GhostButton(
                              label: 'رفض',
                              onPressed: () async {
                                await AdminService.reject(p.id);
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MessagesTab extends StatelessWidget {
  const _MessagesTab();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ChatThread>>(
      stream: AdminService.threads(),
      builder: (BuildContext context, AsyncSnapshot<List<ChatThread>> snap) {
        final list = snap.data ?? const <ChatThread>[];
        if (list.isEmpty) {
          return const EmptyState(
            title: 'مفيش رسايل',
            subtitle: 'رسايل الأعضاء هتظهر هنا.',
            icon: Icons.forum_outlined,
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: list.length,
          itemBuilder: (BuildContext context, int i) {
            final t = list[i];
            return ListTile(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => _AdminChatScreen(thread: t)),
                );
              },
              leading: const CircleAvatar(backgroundColor: C.card2, child: Icon(Icons.person, color: C.orange, size: 18)),
              title: UserName(uid: t.uid, fontSize: 13),
              subtitle: Text(
                t.lastMessage,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, color: C.muted),
              ),
              trailing: Text(timeAgo(t.updatedAt), style: const TextStyle(fontSize: 10, color: C.muted)),
            );
          },
        );
      },
    );
  }
}

class _AdminChatScreen extends StatefulWidget {
  final ChatThread thread;
  const _AdminChatScreen({required this.thread});

  @override
  State<_AdminChatScreen> createState() => _AdminChatScreenState();
}

class _AdminChatScreenState extends State<_AdminChatScreen> {
  final _text = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _reply() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ChatService.send(
        uid: widget.thread.uid,
        email: widget.thread.email,
        text: body,
        fromAdmin: true,
      );
      _text.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الرد مبعتش — جرّب تاني.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: C.bg,
        title: UserName(uid: widget.thread.uid, fontSize: 14),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: ChatService.messages(widget.thread.uid),
              builder: (BuildContext context, AsyncSnapshot<List<ChatMessage>> snap) {
                final msgs = snap.data ?? const <ChatMessage>[];
                return ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: msgs.length,
                  itemBuilder: (BuildContext context, int i) {
                    final m = msgs[i];
                    final admin = m.fromAdmin;
                    return Align(
                      alignment: admin ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                        decoration: BoxDecoration(
                          color: admin ? const Color(0xFF3A1B13) : C.card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: admin ? C.orange.withValues(alpha: 0.35) : C.line),
                        ),
                        child: Text(m.text, style: const TextStyle(fontSize: 13, height: 1.6)),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      style: const TextStyle(fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: 'رد على العضو...',
                        hintStyle: const TextStyle(color: C.muted, fontSize: 13),
                        filled: true,
                        fillColor: C.card,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(color: C.line),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _reply,
                    icon: const Icon(Icons.send_rounded, color: C.orange),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsTab extends StatefulWidget {
  const _SettingsTab();

  @override
  State<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<_SettingsTab> {
  final _whatsapp = TextEditingController();
  bool _privateChat = true;
  final _shareMessage = TextEditingController();
  final _apkUrl = TextEditingController();
  bool _loaded = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    AdminService.config().first.then((Map<String, dynamic> v) {
      if (!mounted) return;
      setState(() {
        _whatsapp.text = (v['whatsapp'] ?? '') as String;
        _privateChat = (v['privateChatEnabled'] ?? true) as bool;
        _shareMessage.text = ((v['shareMessage'] ?? '') as String).trim().isEmpty
            ? ShareService.defaultMessage
            : (v['shareMessage'] as String);
        _apkUrl.text = ((v['apkUrl'] ?? '') as String).trim().isEmpty
            ? ShareService.defaultApkUrl
            : (v['apkUrl'] as String);
        _loaded = true;
      });
    }).catchError((Object _) {
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    _whatsapp.dispose();
    _shareMessage.dispose();
    _apkUrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await AdminService.setConfig(<String, dynamic>{
        'whatsapp': _whatsapp.text.trim(),
        'privateChatEnabled': _privateChat,
        'shareMessage': _shareMessage.text.trim(),
        'apkUrl': _apkUrl.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('الإعدادات اتحفظت.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Center(child: CircularProgressIndicator(color: C.orange));
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AppField(
          label: 'رقم واتساب للدعم',
          controller: _whatsapp,
          hint: '+2011...',
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: C.orange,
          value: _privateChat,
          onChanged: (bool v) => setState(() => _privateChat = v),
          title: Text(tr('الشات الخاص مفعّل'), style: const TextStyle(fontSize: 13)),
          subtitle: Text(
            tr('لو قفلته، المستخدمين مش هيقدروا يبعتوا رسايل خاصة لبعض'),
            style: const TextStyle(fontSize: 11, color: C.muted),
          ),
        ),
        const SizedBox(height: 12),
        AppField(
          label: tr('نص رسالة المشاركة'),
          controller: _shareMessage,
          maxLines: 3,
        ),
        const SizedBox(height: 12),
        AppField(
          label: tr('لينك تحميل التطبيق'),
          controller: _apkUrl,
        ),
        const SizedBox(height: 18),
        PrimaryButton(label: 'حفظ', loading: _saving, onPressed: _save),
      ],
    );
  }
}


class _InvitesTab extends StatefulWidget {
  const _InvitesTab();

  @override
  State<_InvitesTab> createState() => _InvitesTabState();
}

class _InvitesTabState extends State<_InvitesTab> {
  final TextEditingController _days = TextEditingController(text: '7');
  bool _creating = false;
  String? _created;

  @override
  void dispose() {
    _days.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final int days = int.tryParse(_days.text.trim()) ?? 7;
    setState(() => _creating = true);
    try {
      final String code = await InviteService.create(days, 'admin');
      if (mounted) setState(() => _created = code);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: AppField(
                label: t.t('invite_days'),
                controller: _days,
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 140,
              child: PrimaryButton(label: t.t('create_invite'), loading: _creating, onPressed: _create),
            ),
          ],
        ),
        if (_created != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: C.orange.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                Text(_created!, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: 3, color: C.orange)),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.copy_rounded, size: 18, color: C.muted),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _created!));
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.t('copied'))));
                  },
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        StreamBuilder<List<InviteCode>>(
          stream: InviteService.all(),
          builder: (BuildContext context, AsyncSnapshot<List<InviteCode>> snap) {
            final list = snap.data ?? const <InviteCode>[];
            if (list.isEmpty) {
              return EmptyState(title: t.t('no_invites'), subtitle: t.t('invite_code'));
            }
            return Column(
              children: [
                for (final InviteCode c in list)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(c.code, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, letterSpacing: 2)),
                    subtitle: Text(
                      '${c.days} ${t.t('days')} · ${c.used ? c.usedBy : t.t('free')}',
                      style: const TextStyle(fontSize: 11, color: C.muted),
                    ),
                    trailing: c.used
                        ? const Icon(Icons.check_circle_rounded, color: C.muted, size: 18)
                        : IconButton(
                            icon: const Icon(Icons.copy_rounded, size: 18, color: C.muted),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: c.code));
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.t('copied'))));
                            },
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


class _PhotosTab extends StatefulWidget {
  const _PhotosTab();

  @override
  State<_PhotosTab> createState() => _PhotosTabState();
}

class _PhotosTabState extends State<_PhotosTab> {
  XFile? _picked;
  final TextEditingController _title = TextEditingController();
  bool _free = false;
  bool _busy = false;
  String? _error;

  Future<void> _pick() async {
    final XFile? file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 88,
    );
    if (file == null) return;
    setState(() {
      _picked = file;
      _error = null;
    });
  }

  Future<void> _upload() async {
    if (_picked == null) {
      setState(() => _error = 'اختار صورة من الموبايل الأول.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await UploadService.uploadPhoto(
        image: File(_picked!.path),
        title: _title.text,
        isFree: _free,
        adminEmail: FirebaseAuth.instance.currentUser?.email ?? '',
      );
      if (!mounted) return;
      setState(() {
        _picked = null;
        _title.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L.of(context).t('upload_done'))),
      );
    } catch (e) {
      if (mounted) setState(() => _error = '${L.of(context).t('upload_failed')} ($e)');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GestureDetector(
          onTap: _busy ? null : _pick,
          child: Container(
            height: 120,
            decoration: BoxDecoration(
              color: C.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _picked == null ? C.line : C.orange.withValues(alpha: 0.6)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _picked == null ? Icons.add_photo_alternate_rounded : Icons.check_circle_rounded,
                  color: _picked == null ? C.muted : C.orange,
                  size: 28,
                ),
                const SizedBox(height: 8),
                Text(
                  _picked == null ? tr('اختار صورة من الموبايل') : _picked!.path.split('/').last,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: _picked == null ? C.muted : C.text),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        AppField(
          label: tr('عنوان الصورة'),
          controller: _title,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Text(t.t('free_switch'), style: const TextStyle(fontSize: 13, color: C.muted)),
            Switch(
              value: _free,
              activeThumbColor: C.orange,
              onChanged: (bool v) => setState(() => _free = v),
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: C.orange, fontSize: 12)),
        ],
        const SizedBox(height: 10),
        PrimaryButton(
          label: _busy ? t.t('uploading') : t.t('upload'),
          loading: _busy,
          onPressed: _busy ? null : _upload,
        ),
        const SizedBox(height: 24),
        StreamBuilder<List<PhotoItem>>(
          stream: ContentService.photos(),
          builder: (BuildContext context, AsyncSnapshot<List<PhotoItem>> snap) {
            final list = snap.data ?? const <PhotoItem>[];
            if (list.isEmpty) {
              return EmptyState(title: t.t('no_photos'), subtitle: t.t('no_photos_sub'), icon: Icons.photo_library_outlined);
            }
            return Column(
              children: [
                for (final PhotoItem ph in list)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: C.card2,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        ph.isFree ? Icons.lock_open_rounded : Icons.lock_rounded,
                        size: 18,
                        color: C.orange,
                      ),
                    ),
                    title: Text(
                      ph.isFree ? t.t('free') : t.t('subscribers'),
                      style: const TextStyle(fontSize: 13),
                    ),
                    subtitle: Text(
                      timeAgo(ph.createdAt),
                      style: const TextStyle(fontSize: 11, color: C.muted),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: C.muted, size: 20),
                      onPressed: () async {
                        if (ph.storagePath.isNotEmpty) {
                          await StorageService.deleteObject(bucket: 'photos', path: ph.storagePath);
                        }
                        await AdminService.deletePhoto(ph.id);
                      },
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


class _ReportsTab extends StatelessWidget {
  const _ReportsTab();

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('reports')
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots(),
      builder: (BuildContext context, AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> snap) {
        final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs =
            snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Text(tr('بلاغات المستخدمين'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            if (snap.connectionState == ConnectionState.waiting)
              const Center(child: CircularProgressIndicator(color: C.orange))
            else if (docs.isEmpty)
              EmptyState(title: tr('مفيش بلاغات'), subtitle: tr('أي بلاغ من المستخدمين هيظهر هنا'), icon: Icons.flag_outlined)
            else
              for (final QueryDocumentSnapshot<Map<String, dynamic>> d in docs)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: C.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: C.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${d.data()['reporterEmail'] ?? ''} → ${d.data()['reportedEmail'] ?? ''}',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                      if ((d.data()['text'] ?? '') != '')
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '«${d.data()['text']}»',
                            style: const TextStyle(fontSize: 12, color: C.muted, height: 1.6),
                          ),
                        ),
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          Text(
                            (d.data()['status'] ?? 'open') == 'open' ? tr('مفتوح') : tr('اتقفل'),
                            style: TextStyle(fontSize: 11, color: (d.data()['status'] ?? 'open') == 'open' ? C.orange : C.muted),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () => d.reference.update(<String, dynamic>{'status': 'closed'}),
                            child: Text(tr('إغلاق البلاغ'), style: const TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
          ],
        );
      },
    );
  }
}


DateTime? _userDate(Object? v) => v is Timestamp ? v.toDate() : null;

String userDateLabel(DateTime? d) {
  if (d == null) return '—';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} · ${two(d.hour)}:${two(d.minute)}';
}

class UserRow {
  final String uid;
  final String email;
  final DateTime? createdAt;
  final DateTime? subscriptionEnd;

  const UserRow({required this.uid, required this.email, this.createdAt, this.subscriptionEnd});

  factory UserRow.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> d = doc.data() ?? <String, dynamic>{};
    return UserRow(
      uid: doc.id,
      email: (d['email'] ?? '').toString(),
      createdAt: _userDate(d['createdAt']),
      subscriptionEnd: _userDate(d['subscriptionEnd']),
    );
  }

  bool get isSub {
    final DateTime? end = subscriptionEnd;
    return end != null && end.isAfter(DateTime.now());
  }
}

class UsersData {
  final int total;
  final int today;
  final int subs;
  final List<UserRow> recent;

  const UsersData({required this.total, required this.today, required this.subs, required this.recent});
}

/// تاب «المستخدمين» في لوحة الأدمن: عدد المسجلين الكلي، مسجلين النهاردة،
/// المشتركين دلوقتي، وآخر ١٠ تسجيلات. [fetch] اختياري للاختبارات والمعاينة.
class UsersTab extends StatefulWidget {
  const UsersTab({super.key, this.fetch});

  final Future<UsersData> Function()? fetch;

  @override
  State<UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<UsersTab> {
  bool _loading = true;
  String? _error;
  int? _total;
  int? _today;
  int? _subs;
  List<UserRow> _recent = const <UserRow>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  static Future<UsersData> _fromFirestore() async {
    final FirebaseFirestore db = FirebaseFirestore.instance;
    final CollectionReference<Map<String, dynamic>> users = db.collection('users');
    final DateTime now = DateTime.now();
    final DateTime startOfDay = DateTime(now.year, now.month, now.day);

    // الأربع استعلامات بيتنفذوا مع بعض مش واحد ورا التاني
    final List<dynamic> results = await Future.wait<dynamic>(<Future<dynamic>>[
      users.count().get(),
      users.where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay)).count().get(),
      users.where('subscriptionEnd', isGreaterThan: Timestamp.fromDate(now)).count().get(),
      users.orderBy('createdAt', descending: true).limit(10).get(),
    ]);
    final AggregateQuerySnapshot totalSnap = results[0] as AggregateQuerySnapshot;
    final AggregateQuerySnapshot todaySnap = results[1] as AggregateQuerySnapshot;
    final AggregateQuerySnapshot subsSnap = results[2] as AggregateQuerySnapshot;
    final QuerySnapshot<Map<String, dynamic>> recent = results[3] as QuerySnapshot<Map<String, dynamic>>;

    return UsersData(
      total: totalSnap.count ?? 0,
      today: todaySnap.count ?? 0,
      subs: subsSnap.count ?? 0,
      recent: recent.docs.map(UserRow.fromDoc).toList(),
    );
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final UsersData data = widget.fetch != null ? await widget.fetch!() : await _fromFirestore();
      if (!mounted) return;
      setState(() {
        _total = data.total;
        _today = data.today;
        _subs = data.subs;
        _recent = data.recent;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Widget _statCard(String label, String value, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: C.line),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20, color: C.orange),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: C.text)),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: C.orange),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final L t = L.of(context);
    final bool firstLoad = _loading && _total == null;

    return RefreshIndicator(
      color: C.orange,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(t.t('users_stats'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const Spacer(),
              IconButton(
                onPressed: _loading ? null : _load,
                icon: _loading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: C.orange),
                      )
                    : const Icon(Icons.refresh_rounded, size: 20, color: C.muted),
              ),
            ],
          ),
          if (_error != null) ...<Widget>[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: C.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: C.orange.withValues(alpha: 0.6)),
              ),
              child: Text(
                '${t.t('users_error')}\n$_error',
                style: const TextStyle(fontSize: 11.5, color: C.muted, height: 1.6),
              ),
            ),
            const SizedBox(height: 12),
          ],
          _statCard(t.t('users_total'), _total?.toString() ?? '—', Icons.people_alt_rounded),
          _statCard(t.t('users_today'), _today?.toString() ?? '—', Icons.person_add_alt_1_rounded),
          _statCard(t.t('users_subs'), _subs?.toString() ?? '—', Icons.workspace_premium_rounded),
          const SizedBox(height: 8),
          Text(t.t('users_last10'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (firstLoad)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator(color: C.orange)),
            )
          else if (_recent.isEmpty)
            EmptyState(
              title: t.t('users_none'),
              subtitle: t.t('users_none_sub'),
              icon: Icons.person_outline_rounded,
            )
          else
            for (final UserRow u in _recent)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: C.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: C.line),
                ),
                child: Row(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: C.card2,
                      child: Text(
                        '?',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: C.orange),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          UserName(uid: u.uid, fontSize: 13),
                          const SizedBox(height: 2),
                          Text(userDateLabel(u.createdAt), style: const TextStyle(fontSize: 11, color: C.muted)),
                        ],
                      ),
                    ),
                    if (u.isSub)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: C.orange.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          t.t('users_sub_badge'),
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: C.orange),
                        ),
                      ),
                    StreamBuilder<bool>(
                      stream: SocialService.isBanned(u.uid),
                      builder: (BuildContext c, AsyncSnapshot<bool> bs) {
                        final bool banned = bs.data ?? false;
                        if (u.uid == kAdminUid) return const SizedBox.shrink();
                        return PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert_rounded, size: 18, color: C.muted),
                          color: C.card,
                          onSelected: (String v) async {
                            if (v == 'ban') {
                              await SocialService.banUser(u.uid, email: u.email);
                              await _load();
                            } else if (v == 'unban') {
                              await SocialService.unbanUser(u.uid);
                              await _load();
                            } else if (v == 'delete') {
                              final bool? ok = await showDialog<bool>(
                                context: context,
                                builder: (BuildContext ctx) => AlertDialog(
                                  backgroundColor: C.card,
                                  title: Text(tr('حذف المستخدم ده؟'), style: const TextStyle(fontSize: 15)),
                                  content: Text(tr('منشوراته وصفحته هيتمسحوا، وحسابه هيتحظر.'),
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
                              if (ok == true) {
                                await SocialService.deleteUserData(u.uid);
                                await _load();
                              }
                            }
                          },
                          itemBuilder: (BuildContext c) => <PopupMenuEntry<String>>[
                            if (!banned)
                              PopupMenuItem<String>(
                                value: 'ban',
                                child: Text(tr('حظر المستخدم'), style: const TextStyle(fontSize: 13)),
                              )
                            else
                              PopupMenuItem<String>(
                                value: 'unban',
                                child: Text(tr('إلغاء الحظر'), style: const TextStyle(fontSize: 13)),
                              ),
                            PopupMenuItem<String>(
                              value: 'delete',
                              child: Text(tr('حذف المستخدم'),
                                  style: const TextStyle(fontSize: 13, color: C.orange)),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

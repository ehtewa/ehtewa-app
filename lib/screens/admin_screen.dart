import 'dart:convert';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/admin_service.dart';
import '../services/chat_service.dart';
import '../services/content_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 4, vsync: this);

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
        title: const Text('لوحة الأدمن', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        bottom: TabBar(
          controller: _tab,
          isScrollable: true,
          labelColor: C.orange,
          unselectedLabelColor: C.muted,
          indicatorColor: C.orange,
          tabs: const [
            Tab(text: 'فيديوهات'),
            Tab(text: 'المدفوعات'),
            Tab(text: 'الرسائل'),
            Tab(text: 'إعدادات'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: const [
          _VideosTab(),
          _PaymentsTab(),
          _MessagesTab(),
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
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _url = TextEditingController();
  final _thumb = TextEditingController();
  final _minutes = TextEditingController(text: '0');
  final _seconds = TextEditingController(text: '30');
  bool _free = false;
  String _category = 'dance';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _url.dispose();
    _thumb.dispose();
    _minutes.dispose();
    _seconds.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _url.text.trim().isEmpty) {
      setState(() => _error = 'العنوان ولينك الفيديو مطلوبين.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final mins = int.tryParse(_minutes.text.trim()) ?? 0;
      final secs = int.tryParse(_seconds.text.trim()) ?? 0;
      await AdminService.addVideo(
        title: _title.text.trim(),
        description: _desc.text.trim(),
        url: _url.text.trim(),
        thumb: _thumb.text.trim(),
        durationSec: mins * 60 + secs,
        isFree: _free,
        category: _category,
      );
      _title.clear();
      _desc.clear();
      _url.clear();
      _thumb.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الفيديو اتضاف.')),
      );
    } catch (e) {
      setState(() => _error = 'الفيديو متضافش: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AppField(label: 'العنوان', controller: _title, hint: 'مثال: رقصة النور — الجزء الأول'),
        const SizedBox(height: 12),
        AppField(label: 'الوصف', controller: _desc, hint: 'وصف قصير', maxLines: 3),
        const SizedBox(height: 12),
        AppField(label: 'لينك الفيديو (mp4)', controller: _url, hint: 'https://.../video.mp4'),
        const SizedBox(height: 12),
        AppField(label: 'لينك الصورة المصغرة', controller: _thumb, hint: 'https://.../thumb.jpg'),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: AppField(label: 'دقايق', controller: _minutes, keyboardType: TextInputType.number)),
            const SizedBox(width: 10),
            Expanded(child: AppField(label: 'ثواني', controller: _seconds, keyboardType: TextInputType.number)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Text('النوع', style: TextStyle(fontSize: 13, color: C.muted)),
            const SizedBox(width: 12),
            Pill(label: 'رقص', selected: _category == 'dance', onTap: () => setState(() => _category = 'dance')),
            const SizedBox(width: 8),
            Pill(label: 'چيم', selected: _category == 'gym', onTap: () => setState(() => _category = 'gym')),
            const Spacer(),
            const Text('مجاني', style: TextStyle(fontSize: 13, color: C.muted)),
            Switch(
              value: _free,
              activeThumbColor: C.orange,
              onChanged: (bool v) => setState(() => _free = v),
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: C.orange, fontSize: 12)),
        ],
        const SizedBox(height: 14),
        PrimaryButton(label: 'إضافة الفيديو', loading: _saving, onPressed: _save),
        const SizedBox(height: 24),
        const SectionHeader(title: 'الفيديوهات الحالية'),
        StreamBuilder<List<VideoItem>>(
          stream: ContentService.videos(),
          builder: (BuildContext context, AsyncSnapshot<List<VideoItem>> snap) {
            final list = snap.data ?? const <VideoItem>[];
            if (list.isEmpty) {
              return const EmptyState(title: 'مفيش فيديوهات', subtitle: 'ضيف أول فيديو من الفورم فوق.');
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
                      '${v.isFree ? 'مجاني' : 'مشتركين'} · ${v.category == 'gym' ? 'چيم' : 'رقص'}',
                      style: const TextStyle(fontSize: 11, color: C.muted),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: C.muted, size: 20),
                      onPressed: () async {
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
                          child: Text(p.email, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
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
              title: Text(t.email, style: const TextStyle(fontSize: 13)),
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
        title: Text(widget.thread.email, style: const TextStyle(fontSize: 14)),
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
  final _instapay = TextEditingController();
  final _whatsapp = TextEditingController();
  bool _loaded = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    AdminService.config().first.then((Map<String, dynamic> v) {
      if (!mounted) return;
      setState(() {
        _instapay.text = ((v['instapay'] ?? '') as String).trim().isEmpty
            ? kDefaultInstapay
            : (v['instapay'] as String);
        _whatsapp.text = (v['whatsapp'] ?? '') as String;
        _loaded = true;
      });
    }).catchError((Object _) {
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    _instapay.dispose();
    _whatsapp.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await AdminService.setConfig(<String, dynamic>{
        'instapay': _instapay.text.trim(),
        'whatsapp': _whatsapp.text.trim(),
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
          label: 'عنوان إنستاباي',
          controller: _instapay,
          hint: 'مثال: ahmed@instapay',
        ),
        const SizedBox(height: 12),
        AppField(
          label: 'رقم واتساب للدعم',
          controller: _whatsapp,
          hint: '+2011...',
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 18),
        PrimaryButton(label: 'حفظ', loading: _saving, onPressed: _save),
        const SizedBox(height: 24),
        const Text(
          'ملاحظة: الفيديوهات بتتضاف بلينك مباشر (mp4) لحد ما نركب رفع الملفات.',
          style: TextStyle(fontSize: 11.5, color: C.muted, height: 1.7),
        ),
      ],
    );
  }
}

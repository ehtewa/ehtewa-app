import '../l10n.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../models.dart';
import '../services/admin_service.dart';
import '../services/chat_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';

class SubscribeScreen extends StatefulWidget {
  final AppUser user;
  const SubscribeScreen({super.key, required this.user});

  @override
  State<SubscribeScreen> createState() => _SubscribeScreenState();
}

class _SubscribeScreenState extends State<SubscribeScreen> {
  int _plan = 0;
  String? _shot;
  bool _sending = false;
  String? _error;

  Future<void> _pick() async {
    try {
      final XFile? f = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1000,
        imageQuality: 65,
      );
      if (f == null) return;
      final bytes = await f.readAsBytes();
      if (bytes.length > 700000) {
        setState(() => _error = tr('الصورة كبيرة — جرّب صورة تانية أصغر.'));
        return;
      }
      setState(() {
        _shot = base64Encode(bytes);
        _error = null;
      });
    } catch (e) {
      setState(() => _error = tr('مش قادر يفتح الصور. جرّب تاني.'));
    }
  }

  Future<void> _send() async {
    if (_shot == null) {
      setState(() => _error = tr('ارفع صورة التحويل الأول.'));
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ChatService.submitPayment(
        uid: widget.user.uid,
        email: widget.user.email,
        plan: kPlans[_plan],
        screenshotBase64: _shot!,
      );
      if (!mounted) return;
      setState(() {
        _shot = null;
        _sending = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('وصلنا طلبك. أول ما الأدمن يراجعه اشتراكك هيتفعّل.'))),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = tr('الطلب مبعتش — جرّب تاني.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.user.isSubscriber;
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<Map<String, dynamic>>(
          stream: AdminService.config(),
          builder: (BuildContext context, AsyncSnapshot<Map<String, dynamic>> cfgSnap) {
            final raw = ((cfgSnap.data?['instapay'] ?? '') as String).trim();
            final handle = raw.isEmpty ? kDefaultInstapay : raw;
            return StreamBuilder<PaymentRequest?>(
              stream: ChatService.myLatestPayment(widget.user.uid),
              builder: (BuildContext context, AsyncSnapshot<PaymentRequest?> paySnap) {
                final last = paySnap.data;
                return ListView(
                  padding: EdgeInsets.fromLTRB(16, 6, 16, 28),
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.of(context).pop(),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: C.card,
                              shape: BoxShape.circle,
                              border: Border.all(color: C.line),
                            ),
                            child: Icon(Icons.arrow_forward_rounded, size: 20),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 26),
                    Center(
                      child: Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: C.orange.withValues(alpha: 0.5)),
                          boxShadow: [
                            BoxShadow(color: C.orange.withValues(alpha: 0.18), blurRadius: 30),
                          ],
                        ),
                        child: Icon(
                          active ? Icons.verified_rounded : Icons.lock_outline,
                          color: C.orange,
                          size: 38,
                        ),
                      ),
                    ),
                    SizedBox(height: 18),
                    Center(
                      child: Text(
                        active ? tr('اشتراكك شغال') : tr('اشترك في احتواء'),
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                      ),
                    ),
                    SizedBox(height: 8),
                    Center(
                      child: Text(
                        active
                            ? (currentLang == 'ar' ? 'باقي ${widget.user.daysLeft} يوم على نهاية اشتراكك' : '${widget.user.daysLeft} days left in your subscription')
                            : tr('افتح كل الفيديوهات والصور المقفولة والمحتوى الجديد أول ما ينزل'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: C.muted, fontSize: 12.5, height: 1.7),
                      ),
                    ),
                    SizedBox(height: 24),
                    if (last != null && last.status == 'pending')
                      Container(
                        margin: EdgeInsets.only(bottom: 14),
                        padding: EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: C.orange.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: C.orange.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.hourglass_top_rounded, color: C.orange, size: 18),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                tr('طلب اشتراكك تحت المراجعة. هيتفعّل بعد ما الأدمن يتأكد من التحويل.'),
                                style: TextStyle(fontSize: 12, height: 1.6, color: C.text),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (!active) ...[
                      for (int i = 0; i < kPlans.length; i++) ...[
                        GestureDetector(
                          onTap: () => setState(() => _plan = i),
                          child: Container(
                            padding: EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _plan == i ? C.card2 : C.card,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _plan == i ? C.orange : C.line,
                                width: _plan == i ? 1.6 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(kPlans[i].label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                                    SizedBox(height: 3),
                                    Text(kPlans[i].sub, style: TextStyle(fontSize: 11, color: C.muted)),
                                  ],
                                ),
                                Spacer(),
                                Text(
                                  '${kPlans[i].amount} ${currentLang == 'ar' ? 'ج.م' : 'EGP'}',
                                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: C.orange),
                                ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: 10),
                      ],
                      SizedBox(height: 6),
                      Container(
                        padding: EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: C.card,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: C.line),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(tr('الدفع بإنستاباي'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                            SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                    decoration: BoxDecoration(
                                      color: C.bg,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: C.line),
                                    ),
                                    child: Text(
                                      handle,
                                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ),
                                SizedBox(width: 8),
                                GestureDetector(
                                  onTap: handle.isEmpty
                                      ? null
                                      : () {
                                          Clipboard.setData(ClipboardData(text: handle));
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(content: Text(tr('اتنسخ.'))),
                                          );
                                        },
                                  child: Container(
                                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                    decoration: BoxDecoration(
                                      color: C.card2,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: C.line),
                                    ),
                                    child: Text(tr('نسخ'), style: TextStyle(fontSize: 12, color: C.orange)),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 12),
                            Text(
                              (currentLang == 'ar' ? 'حوّل ${kPlans[_plan].amount} ج.م على العنوان ده، وبعدها ارفع صورة التحويل تحت.' : 'Transfer ${kPlans[_plan].amount} EGP to this address, then upload the receipt below.'),
                              style: TextStyle(fontSize: 11.5, color: C.muted, height: 1.7),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 14),
                      GestureDetector(
                        onTap: _pick,
                        child: Container(
                          height: 96,
                          decoration: BoxDecoration(
                            color: C.card,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _shot == null ? C.line : C.orange.withValues(alpha: 0.6),
                            ),
                          ),
                          child: _shot == null
                              ? Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.upload_rounded, color: C.orange, size: 20),
                                    SizedBox(width: 8),
                                    Text(tr('ارفع صورة التحويل'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                  ],
                                )
                              : ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Image.memory(base64Decode(_shot!), fit: BoxFit.cover),
                                      Positioned(
                                        top: 8,
                                        left: 8,
                                        child: GestureDetector(
                                          onTap: _pick,
                                          child: Container(
                                            padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(alpha: 0.6),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(tr('تغيير'), style: TextStyle(fontSize: 11)),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ),
                      if (_error != null) ...[
                        SizedBox(height: 12),
                        Text(_error!, style: TextStyle(color: C.orange, fontSize: 12)),
                      ],
                      SizedBox(height: 18),
                      PrimaryButton(
                        label: tr('اشترك الآن'),
                        loading: _sending,
                        onPressed: _send,
                      ),
                      SizedBox(height: 10),
                      Center(
                        child: Text(
                          tr('بعد التحويل هتفتح الشاشات المقفولة على طول بعد موافقة الإدارة.'),
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 10.5, color: C.muted, height: 1.6),
                        ),
                      ),
                    ] else
                      GhostButton(
                        label: tr('رجوع'),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/chat_service.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'dm_screen.dart';

/// شاشة الاشتراك: الخطة وبس، والطلب بيتم في شات مباشر مع الإدارة.
/// مفيش أي لينك أو عنوان دفع هنا — الإدارة بتبعت بيانات الدفع بنفسها.
class SubscribeScreen extends StatefulWidget {
  final AppUser user;
  const SubscribeScreen({super.key, required this.user});

  @override
  State<SubscribeScreen> createState() => _SubscribeScreenState();
}

class _SubscribeScreenState extends State<SubscribeScreen> {
  int _plan = 0;
  bool _opening = false;
  String? _error;

  Future<void> _openChat() async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      final Plan plan = kPlans[_plan];
      final String dmId = await ChatService.ensureDm(kAdminUid);
      if (!mounted) return;
      setState(() => _opening = false);
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => DmScreen(
            user: widget.user,
            dmId: dmId,
            otherUid: kAdminUid,
            initialText: 'عايز أشترك — ${plan.label} (${plan.amount} ج.م)',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _opening = false;
        _error = tr('مش قادر أفتح المحادثة — جرّب تاني.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool active = widget.user.isSubscriber;
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<PaymentRequest?>(
          stream: ChatService.myLatestPayment(widget.user.uid),
          builder: (BuildContext context, AsyncSnapshot<PaymentRequest?> paySnap) {
            final PaymentRequest? last = paySnap.data;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
              children: <Widget>[
                Row(
                  children: <Widget>[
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
                        child: const Icon(Icons.arrow_forward_rounded, size: 20),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Center(
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: C.orange.withValues(alpha: 0.5)),
                      boxShadow: <BoxShadow>[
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
                const SizedBox(height: 18),
                Center(
                  child: Text(
                    active ? tr('اشتراكك شغال') : tr('اشترك في احتواء'),
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    active
                        ? (currentLang == 'ar'
                            ? 'باقي ${widget.user.daysLeft} يوم على نهاية اشتراكك'
                            : '${widget.user.daysLeft} days left in your subscription')
                        : tr('افتح كل الفيديوهات والصور المقفولة والمحتوى الجديد أول ما ينزل'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: C.muted, fontSize: 12.5, height: 1.7),
                  ),
                ),
                const SizedBox(height: 24),
                if (last != null && last.status == 'pending')
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: C.orange.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: C.orange.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(Icons.hourglass_top_rounded, color: C.orange, size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            tr('طلب اشتراكك تحت المراجعة. هيتفعّل بعد ما الإدارة تتأكد.'),
                            style: const TextStyle(fontSize: 12, height: 1.6, color: C.text),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (!active) ...<Widget>[
                  for (int i = 0; i < kPlans.length; i++) ...<Widget>[
                    GestureDetector(
                      onTap: () => setState(() => _plan = i),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _plan == i ? C.card2 : C.card,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _plan == i ? C.orange : C.line,
                            width: _plan == i ? 1.6 : 1,
                          ),
                        ),
                        child: Row(
                          children: <Widget>[
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(kPlans[i].label,
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                                const SizedBox(height: 3),
                                Text(kPlans[i].sub,
                                    style: const TextStyle(fontSize: 11, color: C.muted)),
                              ],
                            ),
                            const Spacer(),
                            Text(
                              '${kPlans[i].amount} ${currentLang == 'ar' ? 'ج.م' : 'EGP'}',
                              style: const TextStyle(
                                  fontSize: 20, fontWeight: FontWeight.w700, color: C.orange),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: C.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: C.line),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(Icons.support_agent_rounded, color: C.orange, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            tr('اضغط «اطلب الاشتراك» وهتفتحلك محادثة مع الإدارة، وهي هتبعتلك طريقة الدفع وتفعّل اشتراكك.'),
                            style: const TextStyle(fontSize: 12, height: 1.75, color: C.text),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(_error!, style: const TextStyle(color: C.orange, fontSize: 12)),
                  ],
                  const SizedBox(height: 18),
                  PrimaryButton(
                    label: tr('اطلب الاشتراك'),
                    loading: _opening,
                    onPressed: _openChat,
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      tr('الاشتراك بيتفعّل بعد ما الإدارة تتأكد من الدفع.'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 10.5, color: C.muted, height: 1.6),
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
        ),
      ),
    );
  }
}

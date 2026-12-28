import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n.dart';
import '../services/update_service.dart';
import '../theme.dart';

/// بانر «فيه نسخة جديدة» + تحميل وتثبيت من جوه التطبيق.
class UpdateBanner extends StatefulWidget {
  const UpdateBanner({super.key});

  @override
  State<UpdateBanner> createState() => _UpdateBannerState();
}

class _UpdateBannerState extends State<UpdateBanner> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy) return;
    final bool allowed = await UpdateService.canInstall();
    if (!allowed && mounted) {
      final bool? go = await showDialog<bool>(
        context: context,
        builder: (BuildContext ctx) => AlertDialog(
          backgroundColor: C.card,
          title: Text(tr('محتاج إذن التثبيت'), style: const TextStyle(fontSize: 16, color: C.text)),
          content: Text(
            tr('فعّل «تثبيت تطبيقات من مصدر غير معروف» لاحتواء، وبعدها ارجع واضغط تحديث تاني.'),
            style: const TextStyle(fontSize: 13, color: C.muted, height: 1.7),
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(tr('إلغاء'))),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(tr('افتح الإعدادات'), style: const TextStyle(color: C.orange)),
            ),
          ],
        ),
      );
      if (go == true) await UpdateService.openInstallSettings();
      return;
    }
    setState(() => _busy = true);
    final ValueNotifier<double> prog = ValueNotifier<double>(0);
    if (mounted) _showProgress(prog);
    final StreamSubscription<double> sub =
        UpdateService.progress.listen((double p) => prog.value = p);
    final String? path = await UpdateService.downloadApk();
    await sub.cancel();
    if (mounted) Navigator.of(context, rootNavigator: true).maybePop();
    if (!mounted) return;
    setState(() => _busy = false);
    if (path == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('مش قادر أنزّل التحديث — جرّب تاني'))),
      );
      return;
    }
    final bool ok = await UpdateService.install(path);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('مقدرتش أفتح مثبّت التطبيق'))),
      );
    }
  }

  void _showProgress(ValueNotifier<double> prog) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: C.card,
        title: Text(tr('بنزّل النسخة الجديدة'), style: const TextStyle(fontSize: 15, color: C.text)),
        content: ValueListenableBuilder<double>(
          valueListenable: prog,
          builder: (BuildContext c, double p, Widget? _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              LinearProgressIndicator(
                value: p <= 0 ? null : p,
                color: C.orange,
                backgroundColor: C.card2,
                minHeight: 8,
              ),
              const SizedBox(height: 10),
              Text(
                '${(p * 100).clamp(0, 100).toStringAsFixed(0)}%',
                style: const TextStyle(fontSize: 12, color: C.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UpdateInfo?>(
      stream: UpdateService.stream,
      builder: (BuildContext context, AsyncSnapshot<UpdateInfo?> snap) {
        final UpdateInfo? info = snap.data;
        if (info == null) return const SizedBox.shrink();
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          decoration: BoxDecoration(
            color: C.card2,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: C.orange.withValues(alpha: 0.55)),
          ),
          child: Row(
            children: <Widget>[
              const Icon(Icons.system_update_alt_rounded, color: C.orange, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(tr('فيه نسخة جديدة'),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    Text(
                      info.version.isEmpty ? 'build ${info.build}' : '${info.version} (${info.build})',
                      style: const TextStyle(fontSize: 11, color: C.muted),
                    ),
                    if (info.notes.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          info.notes.take(2).map((String n) => '• $n').join('\n'),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 10.5, color: C.muted, height: 1.5),
                        ),
                      ),
                  ],
                ),
              ),
              TextButton(
                onPressed: _busy ? null : _run,
                child: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: C.orange),
                      )
                    : Text(tr('حدّث الآن'),
                        style: const TextStyle(color: C.orange, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        );
      },
    );
  }
}

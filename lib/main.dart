import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'l10n.dart';
import 'screens/bootstrap_screen.dart';
import 'services/deep_link_service.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  DeepLinkService.init();
  runApp(const EhtewaApp());
}

class EhtewaApp extends StatefulWidget {
  const EhtewaApp({super.key});

  @override
  State<EhtewaApp> createState() => _EhtewaAppState();
}

class _EhtewaAppState extends State<EhtewaApp> {
  final LangController _lang = LangController();

  @override
  void initState() {
    super.initState();
    _lang.load();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _lang,
      builder: (BuildContext context, Widget? _) {
        final bool isAr = _lang.code == 'ar';
        return LangScope(
          controller: _lang,
          child: MaterialApp(
            title: 'احتواء',
            debugShowCheckedModeBanner: false,
            theme: appTheme(),
            locale: Locale(_lang.code),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (BuildContext context, Widget? child) {
              return Directionality(
                textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const BootstrapScreen(),
          ),
        );
      },
    );
  }
}

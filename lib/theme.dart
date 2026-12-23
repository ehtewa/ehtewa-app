import 'package:flutter/material.dart';

class C {
  static const bg = Color(0xFF0A0A0C);
  static const card = Color(0xFF141418);
  static const card2 = Color(0xFF1C1C22);
  static const orange = Color(0xFFFF4B2B);
  static const text = Color(0xFFF7F7F8);
  static const muted = Color(0xFF8B8B93);
  static const line = Color(0xFF26262C);
}

ThemeData appTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    fontFamily: 'Cairo',
  );
  return base.copyWith(
    scaffoldBackgroundColor: C.bg,
    colorScheme: const ColorScheme.dark(
      primary: C.orange,
      secondary: C.orange,
      surface: C.card,
      onSurface: C.text,
    ),
    textTheme: base.textTheme.apply(
      fontFamily: 'Cairo',
      bodyColor: C.text,
      displayColor: C.text,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: C.card2,
      contentTextStyle: TextStyle(fontFamily: 'Cairo', color: C.text),
    ),
    dividerColor: C.line,
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
  );
}

const kGradient = LinearGradient(
  begin: Alignment.topRight,
  end: Alignment.bottomLeft,
  colors: [Color(0xFFFF6A3D), Color(0xFFE33A1C)],
);

const kThumbGradients = [
  [Color(0xFF3A2B3F), Color(0xFF241A28)],
  [Color(0xFF23303A), Color(0xFF161E24)],
  [Color(0xFF3A3526), Color(0xFF23200F)],
  [Color(0xFF2A2340), Color(0xFF181430)],
  [Color(0xFF40262A), Color(0xFF241417)],
];

LinearGradient thumbGradient(int seed) {
  final g = kThumbGradients[seed.abs() % kThumbGradients.length];
  return LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: g);
}

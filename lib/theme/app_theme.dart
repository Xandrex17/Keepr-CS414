import 'package:flutter/material.dart';

class AppTheme {
  static final light = ThemeData(
    useMaterial3: true,
    fontFamily: 'BalooTammudu2',
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3F51B5)),
    scaffoldBackgroundColor: const Color(0xFFF4F5FB),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF3F51B5),
      foregroundColor: Colors.white,
      centerTitle: true,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'BalooTammudu2',
        fontSize: 28,
        fontWeight: FontWeight.w600,
        color: Colors.white,
        height: 1.0,
        leadingDistribution: TextLeadingDistribution.even,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(20))
      ),
    ),
  );
}
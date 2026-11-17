import 'package:flutter/material.dart';

class AppTheme {
  
  static const Color homeCardColor = Color(0xFFC5CAE9);
  static const Color primaryColor = Color(0xFF3F51B5);

  static final light = ThemeData(
    useMaterial3: true,
    fontFamily: 'Quicksand',
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3F51B5)),
    scaffoldBackgroundColor: const Color(0xFFF4F5FB),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF3F51B5),
      foregroundColor: Colors.white,
      centerTitle: true,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: 'Quicksand',
        fontSize: 28,
        fontWeight: FontWeight.bold,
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
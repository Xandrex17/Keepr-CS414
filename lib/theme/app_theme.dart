import 'package:flutter/material.dart';

class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.primaryColor,
    required this.groupTextColor,
    required this.defaultHomeCardColor,
    required this.appBackgroundColor,
    required this.popupBackgroundColor,
    required this.formBackgroundColor,
    required this.bottomBarColor,
    required this.surfaceColor,
    required this.formFieldColor,
    required this.highlightColor,
    required this.primaryTextColor,
    required this.secondaryTextColor,
    required this.tertiaryTextColor,
    required this.invertedTextColor,
    required this.disabledIconColor,
    required this.dividerColor,
    required this.errorColor,
    required this.negativeAmountColor,
    required this.incomeColor,
    required this.totalIncomeColor,
  });

  final Color primaryColor;
  final Color groupTextColor;
  final Color defaultHomeCardColor;
  final Color appBackgroundColor;
  final Color popupBackgroundColor;
  final Color formBackgroundColor;
  final Color bottomBarColor;
  final Color surfaceColor;
  final Color formFieldColor;
  final Color highlightColor;
  final Color primaryTextColor;
  final Color secondaryTextColor;
  final Color tertiaryTextColor;
  final Color invertedTextColor;
  final Color disabledIconColor;
  final Color dividerColor;
  final Color errorColor;
  final Color negativeAmountColor;
  final Color incomeColor;
  final Color totalIncomeColor;

  @override
  AppColors copyWith({
    Color? primaryColor,
    Color? groupTextColor,
    Color? defaultHomeCardColor,
    Color? appBackgroundColor,
    Color? popupBackgroundColor,
    Color? formBackgroundColor,
    Color? bottomBarColor,
    Color? surfaceColor,
    Color? formFieldColor,
    Color? highlightColor,
    Color? primaryTextColor,
    Color? secondaryTextColor,
    Color? tertiaryTextColor,
    Color? invertedTextColor,
    Color? disabledIconColor,
    Color? dividerColor,
    Color? errorColor,
    Color? negativeAmountColor,
    Color? incomeColor,
    Color? totalIncomeColor,
  }) {
    return AppColors(
      primaryColor: primaryColor ?? this.primaryColor,
      groupTextColor: groupTextColor ?? this.groupTextColor,
      defaultHomeCardColor: defaultHomeCardColor ?? this.defaultHomeCardColor,
      appBackgroundColor: appBackgroundColor ?? this.appBackgroundColor,
      popupBackgroundColor: popupBackgroundColor ?? this.popupBackgroundColor,
      formBackgroundColor: formBackgroundColor ?? this.formBackgroundColor,
      bottomBarColor: bottomBarColor ?? this.bottomBarColor,
      surfaceColor: surfaceColor ?? this.surfaceColor,
      formFieldColor: formFieldColor ?? this.formFieldColor,
      highlightColor: highlightColor ?? this.highlightColor,
      primaryTextColor: primaryTextColor ?? this.primaryTextColor,
      secondaryTextColor: secondaryTextColor ?? this.secondaryTextColor,
      tertiaryTextColor: tertiaryTextColor ?? this.tertiaryTextColor,
      invertedTextColor: invertedTextColor ?? this.invertedTextColor,
      disabledIconColor: disabledIconColor ?? this.disabledIconColor,
      dividerColor: dividerColor ?? this.dividerColor,
      errorColor: errorColor ?? this.errorColor,
      negativeAmountColor: negativeAmountColor ?? this.negativeAmountColor,
      incomeColor: incomeColor ?? this.incomeColor,
      totalIncomeColor: totalIncomeColor ?? this.totalIncomeColor,
    );
  }

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) return this;

    return AppColors(
      primaryColor: Color.lerp(primaryColor, other.primaryColor, t)!,
      groupTextColor: Color.lerp(groupTextColor, other.groupTextColor, t)!,
      defaultHomeCardColor: Color.lerp(
        defaultHomeCardColor,
        other.defaultHomeCardColor,
        t,
      )!,
      appBackgroundColor: Color.lerp(
        appBackgroundColor,
        other.appBackgroundColor,
        t,
      )!,
      popupBackgroundColor: Color.lerp(
        popupBackgroundColor,
        other.popupBackgroundColor,
        t,
      )!,
      formBackgroundColor: Color.lerp(
        formBackgroundColor,
        other.formBackgroundColor,
        t,
      )!,
      bottomBarColor: Color.lerp(bottomBarColor, other.bottomBarColor, t)!,
      surfaceColor: Color.lerp(surfaceColor, other.surfaceColor, t)!,
      formFieldColor: Color.lerp(formFieldColor, other.formFieldColor, t)!,
      highlightColor: Color.lerp(highlightColor, other.highlightColor, t)!,
      primaryTextColor: Color.lerp(
        primaryTextColor,
        other.primaryTextColor,
        t,
      )!,
      secondaryTextColor: Color.lerp(
        secondaryTextColor,
        other.secondaryTextColor,
        t,
      )!,
      tertiaryTextColor: Color.lerp(
        tertiaryTextColor,
        other.tertiaryTextColor,
        t,
      )!,
      invertedTextColor: Color.lerp(
        invertedTextColor,
        other.invertedTextColor,
        t,
      )!,
      disabledIconColor: Color.lerp(
        disabledIconColor,
        other.disabledIconColor,
        t,
      )!,
      dividerColor: Color.lerp(dividerColor, other.dividerColor, t)!,
      errorColor: Color.lerp(errorColor, other.errorColor, t)!,
      negativeAmountColor: Color.lerp(
        negativeAmountColor,
        other.negativeAmountColor,
        t,
      )!,
      incomeColor: Color.lerp(incomeColor, other.incomeColor, t)!,
      totalIncomeColor: Color.lerp(
        totalIncomeColor,
        other.totalIncomeColor,
        t,
      )!,
    );
  }
}

class AppTheme {
  static const lightColors = AppColors(
    primaryColor: Color(0xFF3F51B5),
    groupTextColor: Color(0xFF1A237E),
    defaultHomeCardColor: Color(0xFFC5CAE9),
    appBackgroundColor: Color(0xFFF2F4F9),
    popupBackgroundColor: Color(0xFFF4F5FB),
    formBackgroundColor: Colors.white,
    bottomBarColor: Colors.white,
    surfaceColor: Colors.white,
    formFieldColor: Color(0xFFE6E9F4),
    highlightColor: Color(0xFFE8EAF6),
    primaryTextColor: Colors.black,
    secondaryTextColor: Color(0xFF757575),
    tertiaryTextColor: Color(0xFF9E9E9E),
    invertedTextColor: Colors.white,
    disabledIconColor: Color(0xFFBDBDBD),
    dividerColor: Color(0xFFE3E7F0),
    errorColor: Color(0xFFD32F2F),
    negativeAmountColor: Color(0xFFC62828),
    incomeColor: Color(0xFF2E7D32),
    totalIncomeColor: Color(0xFF388E3C),
  );

  static final light = _theme(lightColors, Brightness.light);

  // Temporary dark theme, impelement later for personal use and FOS release
  static final dark = _theme(lightColors, Brightness.dark);

  static ThemeData _theme(AppColors colors, Brightness brightness) {
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'Quicksand',
      colorScheme: ColorScheme.fromSeed(
        seedColor: colors.primaryColor,
        brightness: brightness,
      ),
      scaffoldBackgroundColor: colors.appBackgroundColor,
      extensions: [colors],
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colors.primaryColor,
        foregroundColor: colors.invertedTextColor,
      ),
      navigationBarTheme: NavigationBarThemeData(
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? colors.primaryColor
                : colors.secondaryTextColor,
          ),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.appBackgroundColor,
        foregroundColor: colors.primaryTextColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: 'Quicksand',
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: colors.primaryTextColor,
          height: 1.0,
          leadingDistribution: TextLeadingDistribution.even,
        ),
      ),
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get appColors => Theme.of(this).extension<AppColors>()!;
}

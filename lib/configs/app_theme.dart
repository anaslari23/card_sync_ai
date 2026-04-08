import 'package:flutter/material.dart';

class AppTheme {
  // Main theme colors - Updated to Maroon shades
  static const Color primaryColor = Color(0xFF800020); // Classic Maroon
  static const Color primaryDarkColor = Color(0xFF5D001E); // Dark Maroon
  static const Color primaryLightColor = Color(0xFF9A3324); // Light Maroon
  static const Color accentColor = Color(0xFFC39EA0); // Soft Maroon Accent
  static const Color textOnPrimaryColor = Colors.white;

  // Background colors
  static const Color scaffoldBackgroundColor =
      Color(0xFFF8F5F5); // Warmer light grey
  static const Color cardColor = Colors.white;

  // Text colors
  static const Color primaryTextColor = Color(0xFF212121); // Grey 900
  static const Color secondaryTextColor = Color(0xFF757575); // Grey 600

  // Get light theme
  static ThemeData getLightTheme() {
    return ThemeData(
      useMaterial3: true,
      primaryColorDark: primaryColor,
      primaryColorLight: primaryColor,
      colorScheme: const ColorScheme(
        primary: primaryColor,
        primaryContainer: primaryDarkColor,
        secondary: accentColor,
        secondaryContainer: Color(0xFFEFD6D6), // Soft Maroon 100
        surface: cardColor,
        error: Color(0xFFB71C1C), // Dark Red for errors
        onPrimary: textOnPrimaryColor,
        onSecondary: primaryTextColor,
        onSurface: primaryTextColor,
        onError: Colors.white,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: scaffoldBackgroundColor,
      appBarTheme: const AppBarTheme(
        backgroundColor: primaryColor,
        foregroundColor: textOnPrimaryColor,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: textOnPrimaryColor,
          elevation: 2,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryColor,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        fillColor: Colors.white,
        filled: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Colors.grey),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: primaryColor, width: 2),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      iconTheme: const IconThemeData(
        color: primaryColor,
        size: 24,
      ),
      primaryColor: primaryColor,
      // Creating a custom MaterialColor swatch based on our maroon
      primarySwatch: const MaterialColor(0xFF800020, {
        50: Color(0xFFF2E6E9),
        100: Color(0xFFEFD6D6),
        200: Color(0xFFDBA6A8),
        300: Color(0xFFC39EA0),
        400: Color(0xFFB27071),
        500: Color(0xFF9A3324),
        600: Color(0xFF800020),
        700: Color(0xFF6D001D),
        800: Color(0xFF5D001E),
        900: Color(0xFF4A001C),
      }),
    );
  }
}

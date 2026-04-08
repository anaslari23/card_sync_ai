import 'package:card_sync_ai/exports.dart';

class AppTheme {
  static ThemeData lightTheme() {
    const ColorScheme colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xFF0066C5),
      onPrimary: Colors.white,
      primaryContainer: Color(0xFFD1E4FF),
      onPrimaryContainer: Color(0xFF001D36),
      secondary: Color(0xFF006783),
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFB9EAFF),
      onSecondaryContainer: Color(0xFF001F2A),
      tertiary: Color(0xFF884392),
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFFFFD6FC),
      onTertiaryContainer: Color(0xFF36003D),
      error: Color(0xFFBA1A1A),
      onError: Colors.white,
      errorContainer: Color(0xFFFFDAD6),
      onErrorContainer: Color(0xFF410002),
      background: Color(0xFFFAFCFF),
      onBackground: Color(0xFF001F2A),
      surface: Colors.white,
      onSurface: Color(0xFF001F2A),
      surfaceVariant: Color(0xFFDFE3EB),
      onSurfaceVariant: Color(0xFF43474E),
      outline: Color(0xFF73777F),
      outlineVariant: Color(0xFFC3C7CF),
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: Color(0xFF003547),
      onInverseSurface: Color(0xFFE1F4FF),
      inversePrimary: Color(0xFF9DCAFF),
      surfaceTint: Color(0xFF0066C5),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: const Color(0xFFFAFCFF),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: Color(0xFF001F2A)),
        titleTextStyle: TextStyle(
          color: Color(0xFF001F2A),
          fontWeight: FontWeight.w600,
          fontSize: 18,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 1.0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 0.5,
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: MaterialStateProperty.all(colorScheme.primary),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: MaterialStateProperty.all(colorScheme.primary),
          foregroundColor: MaterialStateProperty.all(colorScheme.onPrimary),
          shape: MaterialStateProperty.all(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ),
    );
  }

  static ThemeData darkTheme() {
    // Implement dark theme here
    return ThemeData.dark(useMaterial3: true);
  }
}

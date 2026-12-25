import 'package:material_ui/material_ui.dart';

class BaytColors {
  static const deepEmerald = Color(0xFF0D3B2E);
  static const darkForest = Color(0xFF07231B);
  static const forestSurface = Color(0xFF103027);
  static const forestCard = Color(0xFF143A2F);
  static const antiqueGold = Color(0xFFC6A24E);
  static const lightGold = Color(0xFFD9BC74);
  static const warmIvory = Color(0xFFF7F4EC);
  static const ivoryCard = Color(0xFFFFFFFF);
  static const parchment = Color(0xFFEEE9DC);
  static const neutralGrey = Color(0xFF5C6662);
  static const borderLight = Color(0xFFDFD9C9);
  static const borderDark = Color(0xFF214D40);

  // Semantic provenance status colors
  static const verified = Color(0xFF1E6F50);
  static const reviewed = Color(0xFF2A5F7E);
  static const pending = Color(0xFFB37D1E);
  static const disputed = Color(0xFF9E4738);
  static const unavailable = Color(0xFF6B706E);
  static const corrected = Color(0xFF5B4D8A);
}

class BaytTheme {
  static ThemeData lightTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: BaytColors.deepEmerald,
      brightness: Brightness.light,
      primary: BaytColors.deepEmerald,
      onPrimary: BaytColors.warmIvory,
      secondary: BaytColors.antiqueGold,
      onSecondary: BaytColors.darkForest,
      surface: BaytColors.warmIvory,
      onSurface: const Color(0xFF172621),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: BaytColors.warmIvory,
      fontFamily: 'Inter',
      iconTheme: const IconThemeData(color: BaytColors.deepEmerald, size: 22),
      appBarTheme: const AppBarTheme(
        backgroundColor: BaytColors.deepEmerald,
        foregroundColor: BaytColors.warmIvory,
        iconTheme: IconThemeData(color: BaytColors.warmIvory, size: 22),
        actionsIconTheme: IconThemeData(color: BaytColors.warmIvory, size: 22),
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 19,
          fontWeight: FontWeight.w600,
          color: BaytColors.warmIvory,
          letterSpacing: 0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: BaytColors.ivoryCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: BaytColors.borderLight),
        ),
        margin: const EdgeInsets.symmetric(vertical: 6),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: BaytColors.ivoryCard,
        indicatorColor: BaytColors.deepEmerald.withValues(alpha: 0.14),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? BaytColors.deepEmerald : BaytColors.neutralGrey,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? BaytColors.deepEmerald : BaytColors.neutralGrey,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: BaytColors.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: BaytColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: BaytColors.deepEmerald, width: 1.5),
        ),
      ),
      dividerTheme: const DividerThemeData(color: BaytColors.borderLight, thickness: 1),
    );
  }

  static ThemeData darkTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: BaytColors.antiqueGold,
      brightness: Brightness.dark,
      primary: BaytColors.lightGold,
      onPrimary: BaytColors.darkForest,
      secondary: BaytColors.antiqueGold,
      onSecondary: BaytColors.darkForest,
      surface: BaytColors.darkForest,
      onSurface: BaytColors.warmIvory,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: BaytColors.darkForest,
      fontFamily: 'Inter',
      iconTheme: const IconThemeData(color: BaytColors.warmIvory, size: 22),
      appBarTheme: const AppBarTheme(
        backgroundColor: BaytColors.darkForest,
        foregroundColor: BaytColors.warmIvory,
        iconTheme: IconThemeData(color: BaytColors.warmIvory, size: 22),
        actionsIconTheme: IconThemeData(color: BaytColors.warmIvory, size: 22),
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 19,
          fontWeight: FontWeight.w600,
          color: BaytColors.warmIvory,
          letterSpacing: 0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: BaytColors.forestSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: BaytColors.borderDark),
        ),
        margin: const EdgeInsets.symmetric(vertical: 6),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF0A2B21),
        indicatorColor: BaytColors.antiqueGold.withValues(alpha: 0.22),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? BaytColors.lightGold : const Color(0xFF9CB0A8),
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? BaytColors.lightGold : const Color(0xFF9CB0A8),
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: BaytColors.forestSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: BaytColors.borderDark),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: BaytColors.borderDark),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: BaytColors.antiqueGold, width: 1.5),
        ),
      ),
      dividerTheme: const DividerThemeData(color: BaytColors.borderDark, thickness: 1),
    );
  }

  /// Selects the appropriate bundled offline typeface for any supported script.
  static String fontForLang(String langCode) {
    switch (langCode) {
      case 'ar':
      case 'fa':
        return 'Amiri';
      case 'ur':
      case 'ks':
        return 'NotoNastaliqUrdu';
      case 'hi':
        return 'NotoSansDevanagari';
      case 'bn':
        return 'NotoSansBengali';
      default:
        return 'Inter';
    }
  }

  static bool isRtl(String langCode) {
    return langCode == 'ar' || langCode == 'ur' || langCode == 'ks' || langCode == 'fa';
  }
}

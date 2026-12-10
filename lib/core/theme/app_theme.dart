import 'package:flutter/material.dart';

class AppTheme {
  static const primaryTextStyle = TextStyle(fontFamily: "Inter", color: Colors.white);
  static const secondoryTextStyle = TextStyle(fontFamily: "Inter", color: Colors.white);
  static const secondoryTextStyleMedium =
      TextStyle(fontFamily: "Inter", fontWeight: FontWeight.w700, color: Colors.white);
  static const tertiaryTextStyle = TextStyle(fontFamily: "Inter", color: Colors.white);
  static const fontAwesomeRegularFont =
      TextStyle(fontFamily: "FontAwesome-Regular");
  static const fontAwesomeSolidFont =
      TextStyle(fontFamily: "FontAwesome-Solids");

  // ---- Palet Vynora (hijau zamrud di atas hitam-charcoal) ----------------------
  static const themeColor = Color(0xFF000000);         // latar utama (tonal gelap, gaya Sonara)
  static const primaryColor1 = Color(0xFFFFFFFF);      // putih (teks utama)
  static const primaryColor2 = Color(0xFFB9BDC4);      // teks sekunder
  static const accentColor1 = Color(0xFFDCE3EA);       // zamrud utama
  static const accentColor1light = Color(0xFFF1F4F7);  // zamrud muda
  static const accentColor2 = Color(0xFFF4F7FA);       // aksen terang (ikon/teks/tombol)
  // Token tonal Material 3 (Sonara): wadah aktif / pill navigasi
  static const primaryContainerColor = Color(0x29FFFFFF);
  static const onPrimaryContainerColor = Color(0xFFFFFFFF);
  static const successColor = Color(0xFF5EFF43);

  // token tambahan untuk komponen
  static const surfaceColor = Color(0xE61B1C21);       // kartu, dialog, sheet
  static const surfaceHighColor = Color(0xEB27282E);   // snackbar, menu, chip
  static const outlineColor = Color(0x1AFFFFFF);       // garis tipis
  static const brandGradient = LinearGradient(
    colors: [Color(0x40FFFFFF), Color(0x1AFFFFFF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  ThemeData get defaultThemeData {
    const darkScheme = ColorScheme.dark(
      primary: accentColor2,
      secondary: accentColor1,
      surface: themeColor,
      surfaceContainerHighest: surfaceHighColor,
      outline: outlineColor,
      onPrimary: Color(0xFF15161A), // teks gelap di atas tombol zamrud terang
      onSecondary: Colors.white,
      onSurface: Colors.white,  // Teks putih di atas background hitam
    );

    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: Colors.transparent,
      // Setiap halaman diberi latar kaca yang sama.
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: _GlassTransition(),
        TargetPlatform.iOS: _GlassTransition(),
      }),
      dialogBackgroundColor: surfaceColor,
      primaryColorDark: accentColor2,
      fontFamily: 'Inter',
      primarySwatch: MaterialColor(
        accentColor2.value,
        {
          50: accentColor2.withValues(alpha: 0.1),
          100: accentColor2.withValues(alpha: 0.2),
          200: accentColor2.withValues(alpha: 0.3),
          300: accentColor2.withValues(alpha: 0.4),
          400: accentColor2.withValues(alpha: 0.5),
          500: accentColor2.withValues(alpha: 0.6),
          600: accentColor2.withValues(alpha: 0.7),
          700: accentColor2.withValues(alpha: 0.8),
          800: accentColor2.withValues(alpha: 0.9),
          900: accentColor2,
        },
      ),
      colorScheme: darkScheme.copyWith(
        primary: accentColor2,
        secondary: accentColor1,
      ),
      textTheme: const TextTheme(
        displayLarge: TextStyle(color: Colors.white, fontFamily: 'Inter'),
        displayMedium: TextStyle(color: Colors.white, fontFamily: 'Inter'),
        displaySmall: TextStyle(color: Colors.white, fontFamily: 'Inter'),
        headlineLarge: TextStyle(color: Colors.white, fontFamily: 'Inter'),
        headlineMedium: TextStyle(color: Colors.white, fontFamily: 'Inter'),
        headlineSmall: TextStyle(color: Colors.white, fontFamily: 'Inter'),
        titleLarge: TextStyle(color: Colors.white, fontFamily: 'Inter'),
        titleMedium: TextStyle(color: Colors.white, fontFamily: 'Inter'),
        titleSmall: TextStyle(color: Colors.white, fontFamily: 'Inter'),
        bodyLarge: TextStyle(color: Colors.white, fontFamily: 'Inter'),
        bodyMedium: TextStyle(color: Colors.white, fontFamily: 'Inter'),
        bodySmall: TextStyle(color: Colors.white, fontFamily: 'Inter'),
        labelLarge: TextStyle(color: Colors.white, fontFamily: 'Inter'),
        labelMedium: TextStyle(color: Colors.white, fontFamily: 'Inter'),
        labelSmall: TextStyle(color: Colors.white, fontFamily: 'Inter'),
      ),
      iconTheme: const IconThemeData(color: primaryColor1),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(accentColor1),
        interactive: true,
        radius: const Radius.circular(10),
        thickness: WidgetStateProperty.all(5),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: primaryColor1,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: primaryColor1),
      ),
      progressIndicatorTheme:
          const ProgressIndicatorThemeData(color: accentColor1),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: accentColor2,
        selectionColor: accentColor1.withValues(alpha: 0.35),
        selectionHandleColor: accentColor2,
      ),
      brightness: Brightness.dark,
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? Colors.white54
                : Colors.white10),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: accentColor2,
        inactiveTrackColor: Colors.white.withValues(alpha: 0.14),
        thumbColor: Colors.white,
        overlayColor: accentColor1.withValues(alpha: 0.18),
        trackHeight: 4,
      ),
      searchBarTheme: const SearchBarThemeData(
        backgroundColor: WidgetStatePropertyAll(Color(0x1FFFFFFF)),
        elevation: WidgetStatePropertyAll(0),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surfaceHighColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: vynoraShape(16),
          side: const BorderSide(color: outlineColor),
        ),
        textStyle: const TextStyle(color: primaryColor1),
      ),
      dropdownMenuTheme: const DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(surfaceHighColor),
        ),
        textStyle: TextStyle(color: primaryColor1),
      ),
      menuTheme: const MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(surfaceHighColor),
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: vynoraShape(18),
          side: const BorderSide(color: outlineColor),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: vynoraShape(24),
          side: const BorderSide(color: outlineColor),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surfaceColor,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.only(
              topLeft: Radius.circular(28), topRight: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: surfaceHighColor,
        contentTextStyle: const TextStyle(color: primaryColor1, fontSize: 14),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: vynoraShape(16),
          side: const BorderSide(color: outlineColor),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0x2EFFFFFF),
          foregroundColor: Colors.white,
          side: const BorderSide(color: Color(0x40FFFFFF)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: accentColor1light,
          side: const BorderSide(color: outlineColor),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: accentColor1light),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0x14FFFFFF),
        selectedColor: const Color(0x40FFFFFF),
        side: const BorderSide(color: outlineColor),
        labelStyle: const TextStyle(color: primaryColor1),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surfaceColor,
        indicatorColor: primaryContainerColor,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((st) => TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: st.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
              color: st.contains(WidgetState.selected)
                  ? Colors.white
                  : primaryColor2,
            )),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16))),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0x14FFFFFF),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: const BorderSide(color: outlineColor)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: const BorderSide(color: Color(0x80FFFFFF))),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
      ),
      tabBarTheme: const TabBarThemeData(
        dividerColor: Colors.transparent,
        indicatorColor: primaryColor1,
        labelColor: primaryColor1,
        unselectedLabelColor: primaryColor2,
      ),
      dividerTheme: const DividerThemeData(color: outlineColor, thickness: 1),
    );
  }
}

typedef Default_Theme = AppTheme;

/// Satu bentuk sudut untuk seluruh aplikasi.
BorderRadius vynoraShape(double r) => BorderRadius.circular(r);

/// Latar tenang: gelap netral dengan satu cahaya halus dari atas.
class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, .45],
            colors: [Color(0xFF1D1F24), Color(0xFF101114)],
          ),
        ),
        child: child,
      );
}

class _GlassTransition extends PageTransitionsBuilder {
  const _GlassTransition();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context,
          Animation<double> animation, Animation<double> secondary, Widget child) =>
      const FadeUpwardsPageTransitionsBuilder().buildTransitions(
          route, context, animation, secondary, GlassBackdrop(child: child));
}

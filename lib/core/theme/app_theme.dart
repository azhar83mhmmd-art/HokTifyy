import 'dart:ui' show ImageFilter;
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
  static const themeColor = Color(0xFF0B0C0F);         // latar halaman Auvalys (netral gelap)
  static const primaryColor1 = Color(0xFFFFFFFF);      // putih (teks utama)
  static const primaryColor2 = Color(0xFFB4BAC6);      // teks sekunder (muted Auvalys)
  static const accentColor1 = Color(0xFFDCE3EA);       // aksen netral
  static const accentColor1light = Color(0xFFF1F4F7);  // zamrud muda
  static const accentColor2 = Color(0xFFF2F4F7);       // tinta Auvalys (ikon/teks/tombol)
  // Token tonal Material 3 (Sonara): wadah aktif / pill navigasi
  static const primaryContainerColor = Color(0x29FFFFFF);
  static const onPrimaryContainerColor = Color(0xFFFFFFFF);
  static const successColor = Color(0xFF5EFF43);

  // ---- Sistem warna Vynora v13 -------------------------------------------------
  static const deepCharcoal = Color(0xFF15171C);   // permukaan S1 Auvalys (kartu)
  static const midnightBlack = Color(0xFF0B0C0F);  // latar halaman
  static const darkSlate = Color(0xFF1E2128);      // permukaan S2 (chip, kolom)
  static const softWhite = Color(0xFFF2F4F7);      // tinta
  static const mutedGray = Color(0xFF8B92A0);      // teks samar (faint Auvalys)
  static const vynoraAccent = Color(0xFFF2F4F7);   // mode netral Auvalys: aksen = tinta
  static const vynoraAccentAlt = Color(0xFFB4BAC6); // pasangan aksen netral
  static const vynoraGradient = LinearGradient(
    colors: [vynoraAccent, vynoraAccentAlt],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // token tambahan untuk komponen
  static const surfaceColor = Color(0xFF15171C);       // kartu, dialog, sheet (opak)
  static const surfaceHighColor = Color(0xFF1E2128);   // snackbar, menu, chip
  static const outlineColor = Color(0x1AFFFFFF);       // garis tipis
  static const brandGradient = LinearGradient(
    colors: [Color(0xFFFFFFFF), Color(0xFFDCE3EA)],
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
      onPrimary: Color(0xFF0B0C0F), // teks gelap di atas tombol tinta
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
      fontFamily: 'PlusJakartaSans',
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
      // Skala teks Auvalys (Plus Jakarta Sans)
      textTheme: const TextTheme(
        displayLarge: TextStyle(
            color: primaryColor1, fontFamily: 'PlusJakartaSans', fontSize: 34,
            height: 38 / 34, fontWeight: FontWeight.w800, letterSpacing: -0.3),
        displayMedium: TextStyle(
            color: primaryColor1, fontFamily: 'PlusJakartaSans', fontSize: 34,
            height: 38 / 34, fontWeight: FontWeight.w800, letterSpacing: -0.3),
        displaySmall: TextStyle(
            color: primaryColor1, fontFamily: 'PlusJakartaSans', fontSize: 28,
            height: 34 / 28, fontWeight: FontWeight.w700, letterSpacing: -0.2),
        headlineLarge: TextStyle(
            color: primaryColor1, fontFamily: 'PlusJakartaSans', fontSize: 28,
            height: 34 / 28, fontWeight: FontWeight.w700, letterSpacing: -0.2),
        headlineMedium: TextStyle(
            color: primaryColor1, fontFamily: 'PlusJakartaSans', fontSize: 24,
            height: 30 / 24, fontWeight: FontWeight.w700),
        headlineSmall: TextStyle(
            color: primaryColor1, fontFamily: 'PlusJakartaSans', fontSize: 20,
            height: 26 / 20, fontWeight: FontWeight.w700),
        titleLarge: TextStyle(
            color: primaryColor1, fontFamily: 'PlusJakartaSans', fontSize: 20,
            height: 26 / 20, fontWeight: FontWeight.w700),
        titleMedium: TextStyle(
            color: primaryColor1, fontFamily: 'PlusJakartaSans', fontSize: 16,
            height: 22 / 16, fontWeight: FontWeight.w600),
        titleSmall: TextStyle(
            color: primaryColor1, fontFamily: 'PlusJakartaSans', fontSize: 14,
            height: 20 / 14, fontWeight: FontWeight.w600),
        bodyLarge: TextStyle(
            color: primaryColor1, fontFamily: 'PlusJakartaSans', fontSize: 16,
            height: 24 / 16),
        bodyMedium: TextStyle(
            color: primaryColor1, fontFamily: 'PlusJakartaSans', fontSize: 14,
            height: 20 / 14, fontWeight: FontWeight.w500),
        bodySmall: TextStyle(
            color: primaryColor2, fontFamily: 'PlusJakartaSans', fontSize: 12,
            height: 16 / 12, fontWeight: FontWeight.w500),
        labelLarge: TextStyle(
            color: primaryColor1, fontFamily: 'PlusJakartaSans', fontSize: 15,
            height: 20 / 15, fontWeight: FontWeight.w600),
        labelMedium: TextStyle(
            color: primaryColor1, fontFamily: 'PlusJakartaSans', fontSize: 13,
            height: 16 / 13, fontWeight: FontWeight.w600),
        labelSmall: TextStyle(
            color: primaryColor2, fontFamily: 'PlusJakartaSans', fontSize: 11,
            height: 14 / 11, fontWeight: FontWeight.w600),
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
          const ProgressIndicatorThemeData(color: vynoraAccent),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: accentColor2,
        selectionColor: accentColor1.withValues(alpha: 0.35),
        selectionHandleColor: accentColor2,
      ),
      brightness: Brightness.dark,
      // Switch Auvalys: aktif = isi tinta, mati = garis tipis tinta 50 %.
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? const Color(0xFF0B0C0F)
                : const Color(0x80F2F4F7)),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? Colors.transparent
                : const Color(0x80F2F4F7)),
        trackOutlineWidth: const WidgetStatePropertyAll(1.5),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected)
                ? accentColor2
                : Colors.transparent),
      ),
      // Slider Auvalys: jalur tebal, isi tinta, sisa putih 16 %.
      sliderTheme: SliderThemeData(
        activeTrackColor: accentColor2,
        inactiveTrackColor: Colors.white.withValues(alpha: 0.16),
        thumbColor: accentColor2,
        overlayColor: accentColor2.withValues(alpha: 0.12),
        trackHeight: 6,
        trackShape: const RoundedRectSliderTrackShape(),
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
          borderRadius: vynoraShape(16),
          side: const BorderSide(color: outlineColor),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: vynoraShape(28),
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
      // Tombol Auvalys: kapsul berisi tinta, teks gelap.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accentColor2,
          foregroundColor: const Color(0xFF0B0C0F),
          textStyle: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 15,
              fontWeight: FontWeight.w600),
          shape: const StadiumBorder(),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          shape: const StadiumBorder(),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: accentColor2,
          side: const BorderSide(color: outlineColor),
          shape: const StadiumBorder(),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: accentColor2),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0x14FFFFFF),
        selectedColor: const Color(0x33F2F4F7),
        side: const BorderSide(color: outlineColor),
        labelStyle: const TextStyle(color: primaryColor1),
        shape: const StadiumBorder(),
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
            const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: const BorderSide(color: outlineColor)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: const BorderSide(color: Color(0x80FFFFFF))),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(28)),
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

/// Latar halaman Auvalys: satu warna netral gelap yang rata.
class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: AppTheme.themeColor, child: child);
}

class _GlassTransition extends PageTransitionsBuilder {
  const _GlassTransition();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context,
          Animation<double> animation, Animation<double> secondary, Widget child) =>
      const FadeUpwardsPageTransitionsBuilder().buildTransitions(
          route, context, animation, secondary, GlassBackdrop(child: child));
}

/// Kaca buram untuk app bar, termasuk area status bar.
class GlassBar extends StatelessWidget {
  const GlassBar({super.key});

  @override
  Widget build(BuildContext context) => ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: const ColoredBox(color: Color(0x660E0F12)),
        ),
      );
}

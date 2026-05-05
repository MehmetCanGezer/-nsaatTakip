import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ═══════════════════════════════════════════════════════
// BLUEPRINT DARK — Dallas İnşaat Takip Design System
// ═══════════════════════════════════════════════════════
class MobileTheme {
  // ─── ZEMİN ─────────────────────────────────────────
  static const Color background = Color(0xFF0A0E1A); // Gece mavisi
  static const Color surface    = Color(0xFF111827); // Koyu çelik
  static const Color surfaceAlt = Color(0xFF1A2235); // Kart yüzeyi
  static const Color elevated   = Color(0xFF243044); // Yüksek kart

  // ─── ACCENT ────────────────────────────────────────
  static const Color primary       = Color(0xFFF97316); // Hardhat Turuncu
  static const Color primaryLight  = Color(0xFFFF9B4E); // Açık turuncu
  static const Color primaryDark   = Color(0xFFD05F0A); // Koyu turuncu
  static const Color primaryAccent = Color(0xFFFFA05C); // Glow versiyonu

  // ─── BORDER ────────────────────────────────────────
  static const Color border     = Color(0xFF1F2D42); // Subtle çizgi
  static const Color borderAlt  = Color(0xFF2A3A52); // Daha görünür

  // ─── TİPOGRAFİ ─────────────────────────────────────
  static const Color text        = Color(0xFFF1F5F9); // Neredeyse beyaz
  static const Color textMuted   = Color(0xFF7C8FA6); // Orta gri-mavi
  static const Color textSubtle  = Color(0xFF4A5568); // Çok silik

  // ─── DURUM RENKLERİ ────────────────────────────────
  static const Color success = Color(0xFF10B981); // Yeşil (kâr)
  static const Color danger  = Color(0xFFEF4444); // Kırmızı (zarar)
  static const Color amber   = Color(0xFFF59E0B); // Sarı (uyarı)
  static const Color info    = Color(0xFF3B82F6); // Mavi (bilgi)

  // ─── GRADIENTS ──────────────────────────────────────
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFFF97316), Color(0xFFD05F0A)],
    begin: Alignment.topLeft, end: Alignment.bottomRight,
  );
  static const LinearGradient navyGradient = LinearGradient(
    colors: [Color(0xFF0A0E1A), Color(0xFF111827)],
    begin: Alignment.topCenter, end: Alignment.bottomCenter,
  );
  static const LinearGradient cardGradient = LinearGradient(
    colors: [Color(0xFF1A2235), Color(0xFF111827)],
    begin: Alignment.topLeft, end: Alignment.bottomRight,
  );
  static const LinearGradient successGradient = LinearGradient(
    colors: [Color(0xFF059669), Color(0xFF10B981)],
    begin: Alignment.topLeft, end: Alignment.bottomRight,
  );
  static const LinearGradient dangerGradient = LinearGradient(
    colors: [Color(0xFFDC2626), Color(0xFFEF4444)],
    begin: Alignment.topLeft, end: Alignment.bottomRight,
  );

  static ThemeData darkTheme(BuildContext context) {
    return ThemeData(
      brightness: Brightness.dark,
      primaryColor: primary,
      scaffoldBackgroundColor: background,
      cardColor: surfaceAlt,
      dividerColor: border,
      colorScheme: const ColorScheme.dark(
        primary: primary,
        surface: surfaceAlt,
        error: danger,
      ),
      textTheme: GoogleFonts.interTextTheme(Theme.of(context).textTheme).apply(
        bodyColor: text,
        displayColor: text,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.inter(
          color: text,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
        iconTheme: const IconThemeData(color: text, size: 22),
        surfaceTintColor: Colors.transparent,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 12,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceAlt,
        labelStyle: const TextStyle(color: textMuted, fontSize: 13),
        hintStyle: const TextStyle(color: textSubtle, fontSize: 13),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: danger, width: 1),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      dividerTheme: const DividerThemeData(color: border, thickness: 1),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// BLUEPRINT CARD — temel kart bileşeni
// ═══════════════════════════════════════════════════════
class FrostedGlassCard extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double blur;
  final double alpha;
  final Gradient? gradient;
  final Color? solidColor;
  final Border? customBorder;

  const FrostedGlassCard({
    super.key,
    required this.child,
    this.radius = 20.0,
    this.padding = const EdgeInsets.all(20),
    this.margin,
    this.blur = 20.0,
    this.alpha = 1.0,
    this.gradient,
    this.solidColor,
    this.customBorder,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        gradient: gradient ?? MobileTheme.cardGradient,
        color: gradient == null ? (solidColor ?? MobileTheme.surfaceAlt) : null,
        borderRadius: BorderRadius.circular(radius),
        border: customBorder ?? Border.all(color: MobileTheme.border, width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// ACCENT CARD — renkli sol border'lı kart
// ═══════════════════════════════════════════════════════
class AccentCard extends StatelessWidget {
  final Widget child;
  final Color accentColor;
  final EdgeInsetsGeometry padding;
  final double radius;

  const AccentCard({
    super.key,
    required this.child,
    required this.accentColor,
    this.padding = const EdgeInsets.all(16),
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: MobileTheme.cardGradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: MobileTheme.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: accentColor),
            Expanded(child: Padding(padding: padding, child: child)),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════
// GLASSMORPHISM (auth ekranlar için korunuyor)
// ═══════════════════════════════════════════════════════
class GlassCard extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;

  const GlassCard({super.key, required this.child, this.radius = 24, this.padding = const EdgeInsets.all(24)});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: MobileTheme.surfaceAlt.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: child,
        ),
      ),
    );
  }
}

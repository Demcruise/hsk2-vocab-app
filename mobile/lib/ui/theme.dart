import 'package:flutter/material.dart';

/// Semantic colors for both themes. Read them with `context.c`.
///
/// One accent (coral). It always carries dark [onAccent] text: white on coral
/// fails contrast. Small coral text uses [accentText] instead of [accent].
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color bg, card, soft, softStrong, line;
  final Color ink, inkMuted;
  final Color cta, onCta;
  final Color accent, onAccent, accentText;
  final Color good, goodSoft, bad, badSoft;

  const AppColors({
    required this.bg,
    required this.card,
    required this.soft,
    required this.softStrong,
    required this.line,
    required this.ink,
    required this.inkMuted,
    required this.cta,
    required this.onCta,
    required this.accent,
    required this.onAccent,
    required this.accentText,
    required this.good,
    required this.goodSoft,
    required this.bad,
    required this.badSoft,
  });

  static const light = AppColors(
    bg: Color(0xFFEBF5EC),
    card: Color(0xFFFFFFFF),
    soft: Color(0xFFDCEBDD),
    softStrong: Color(0xFFC3D5C5),
    line: Color(0xFFD5E3D7),
    ink: Color(0xFF1F2A23),
    inkMuted: Color(0xFF56625A),
    cta: Color(0xFF4F5A52),
    onCta: Color(0xFFFFFFFF),
    accent: Color(0xFFFF6D5E),
    onAccent: Color(0xFF1F2A23),
    accentText: Color(0xFFB03425),
    good: Color(0xFF226340),
    goodSoft: Color(0xFFC9E9D2),
    bad: Color(0xFFA0261C),
    badSoft: Color(0xFFFBDAD5),
  );

  static const dark = AppColors(
    bg: Color(0xFF141A16),
    card: Color(0xFF1F2822),
    soft: Color(0xFF29342C),
    softStrong: Color(0xFF3D4B41),
    line: Color(0xFF2F3B33),
    ink: Color(0xFFE9F1EA),
    inkMuted: Color(0xFFA6B4AA),
    cta: Color(0xFFDCEBDD),
    onCta: Color(0xFF1F2A23),
    accent: Color(0xFFFF6D5E),
    onAccent: Color(0xFF1F2A23),
    accentText: Color(0xFFFF9488),
    good: Color(0xFF8FD8A8),
    goodSoft: Color(0xFF223D2C),
    bad: Color(0xFFFFA79D),
    badSoft: Color(0xFF46231F),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      bg: l(bg, other.bg),
      card: l(card, other.card),
      soft: l(soft, other.soft),
      softStrong: l(softStrong, other.softStrong),
      line: l(line, other.line),
      ink: l(ink, other.ink),
      inkMuted: l(inkMuted, other.inkMuted),
      cta: l(cta, other.cta),
      onCta: l(onCta, other.onCta),
      accent: l(accent, other.accent),
      onAccent: l(onAccent, other.onAccent),
      accentText: l(accentText, other.accentText),
      good: l(good, other.good),
      goodSoft: l(goodSoft, other.goodSoft),
      bad: l(bad, other.bad),
      badSoft: l(badSoft, other.badSoft),
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get c => Theme.of(this).extension<AppColors>() ?? AppColors.light;
}

/// Corner radii: cards and panels 16, controls 12, everything else is a pill.
abstract final class Radii {
  static const card = 16.0;
  static const control = 12.0;
  static const pill = 99.0;
}

ShapeDecoration squircle(Color color, {double radius = Radii.card, BorderSide side = BorderSide.none, List<BoxShadow>? shadows}) =>
    ShapeDecoration(
      color: color,
      shadows: shadows,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(radius), side: side),
    );

TextStyle tx({double size = 15, FontWeight weight = FontWeight.w600, Color? color, double? height}) => TextStyle(
      fontFamily: 'Nunito',
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
    );

/// Same as [tx] but digits keep one width, so counters do not jitter.
TextStyle num_({double size = 15, FontWeight weight = FontWeight.w800, Color? color, double? height}) =>
    tx(size: size, weight: weight, color: color, height: height)
        .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

bool reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Every implicit animation takes its duration from here.
Duration motion(BuildContext context, int ms) => reduceMotion(context) ? Duration.zero : Duration(milliseconds: ms);

const easeOutStrong = Cubic(.23, 1, .32, 1);

ThemeData appTheme(bool dark) {
  final c = dark ? AppColors.dark : AppColors.light;
  final base = dark ? ThemeData.dark() : ThemeData.light();
  return base.copyWith(
    extensions: [c],
    scaffoldBackgroundColor: c.bg,
    cardColor: c.card,
    dividerColor: c.line,
    colorScheme: (dark ? const ColorScheme.dark() : const ColorScheme.light()).copyWith(
      primary: c.accent,
      onPrimary: c.onAccent,
      surface: c.bg,
      onSurface: c.ink,
      error: c.bad,
    ),
    textTheme: base.textTheme.apply(fontFamily: 'Nunito', bodyColor: c.ink, displayColor: c.ink),
    iconTheme: IconThemeData(color: c.ink),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.bg,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: c.softStrong,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(Radii.card)),
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
}

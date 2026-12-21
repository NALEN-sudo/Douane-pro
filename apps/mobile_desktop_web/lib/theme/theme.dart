import 'package:material_ui/material_ui.dart';

import 'couleurs.dart';

/// Familles de caractères fournies avec l'application (licence OFL).
abstract final class Polices {
  /// Interface : Source Sans 3.
  static const interface = 'SourceSans3';

  /// Textes juridiques et titres : Source Serif 4.
  static const lecture = 'SourceSerif4';

  static const chiffresTabulaires = [FontFeature.tabularFigures()];
}

ColorScheme _schema(Brightness luminosite) {
  final sombre = luminosite == Brightness.dark;
  if (sombre) {
    return const ColorScheme(
      brightness: Brightness.dark,
      primary: Couleurs.vertLumineux,
      onPrimary: Couleurs.fondSombre,
      primaryContainer: Couleurs.vertSombre,
      onPrimaryContainer: Couleurs.texteSombre,
      secondary: Couleurs.vertLumineux,
      onSecondary: Couleurs.fondSombre,
      secondaryContainer: Couleurs.vertSombre,
      onSecondaryContainer: Couleurs.texteSombre,
      tertiary: Couleurs.dore,
      onTertiary: Couleurs.fondSombre,
      tertiaryContainer: Color(0xFF3A3118),
      onTertiaryContainer: Color(0xFFF1E2B0),
      error: Couleurs.rougeLumineux,
      onError: Couleurs.fondSombre,
      surface: Couleurs.surfaceSombre,
      onSurface: Couleurs.texteSombre,
      onSurfaceVariant: Couleurs.texteSombreDoux,
      surfaceContainerLowest: Couleurs.fondSombre,
      surfaceContainerLow: Color(0xFF131E26),
      surfaceContainer: Couleurs.surfaceSombre,
      surfaceContainerHigh: Couleurs.surfaceSombreHaute,
      surfaceContainerHighest: Color(0xFF243440),
      outline: Color(0xFF5A6B75),
      outlineVariant: Couleurs.filetSombre,
      inverseSurface: Couleurs.texteSombre,
      onInverseSurface: Couleurs.fondSombre,
      shadow: Color(0xFF000000),
      scrim: Color(0xFF000000),
    );
  }
  return const ColorScheme(
    brightness: Brightness.light,
    primary: Couleurs.vertInstitutionnel,
    onPrimary: Couleurs.blanc,
    primaryContainer: Couleurs.vertPale,
    onPrimaryContainer: Couleurs.vertInstitutionnel,
    secondary: Couleurs.vertSecondaire,
    onSecondary: Couleurs.blanc,
    secondaryContainer: Couleurs.vertPale,
    onSecondaryContainer: Couleurs.vertInstitutionnel,
    tertiary: Couleurs.dore,
    onTertiary: Couleurs.encre,
    tertiaryContainer: Couleurs.dorePale,
    onTertiaryContainer: Couleurs.doreProfond,
    error: Couleurs.rougeAlerte,
    onError: Couleurs.blanc,
    surface: Couleurs.blanc,
    onSurface: Couleurs.encre,
    onSurfaceVariant: Couleurs.encreDouce,
    surfaceContainerLowest: Couleurs.blanc,
    surfaceContainerLow: Color(0xFFF9FAFB),
    surfaceContainer: Couleurs.fondClair,
    surfaceContainerHigh: Color(0xFFEDF1F3),
    surfaceContainerHighest: Color(0xFFE5EAED),
    outline: Color(0xFF8A9895),
    outlineVariant: Couleurs.filet,
    inverseSurface: Couleurs.encre,
    onInverseSurface: Couleurs.blanc,
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
  );
}

TextTheme _texte(Color encre, Color douce) {
  TextStyle sans(double taille, FontWeight graisse, double hauteur, {Color? couleur}) => TextStyle(
        fontFamily: Polices.interface,
        fontSize: taille,
        fontWeight: graisse,
        height: hauteur,
        letterSpacing: 0,
        color: couleur ?? encre,
      );
  TextStyle serif(double taille, FontWeight graisse, double hauteur) => TextStyle(
        fontFamily: Polices.lecture,
        fontSize: taille,
        fontWeight: graisse,
        height: hauteur,
        letterSpacing: 0,
        color: encre,
      );
  return TextTheme(
    displayLarge: serif(48, FontWeight.w600, 1.1),
    displayMedium: serif(39, FontWeight.w600, 1.12),
    displaySmall: serif(31, FontWeight.w600, 1.15),
    headlineLarge: serif(28, FontWeight.w600, 1.18),
    headlineMedium: serif(25, FontWeight.w600, 1.2),
    headlineSmall: serif(22, FontWeight.w600, 1.25),
    titleLarge: serif(20, FontWeight.w600, 1.3),
    titleMedium: sans(16, FontWeight.w600, 1.35),
    titleSmall: sans(14, FontWeight.w600, 1.35),
    bodyLarge: sans(16, FontWeight.w400, 1.5),
    bodyMedium: sans(14.5, FontWeight.w400, 1.45),
    bodySmall: sans(13, FontWeight.w400, 1.4, couleur: douce),
    labelLarge: sans(14.5, FontWeight.w600, 1.3),
    labelMedium: sans(13, FontWeight.w500, 1.3),
    labelSmall: sans(12, FontWeight.w500, 1.3, couleur: douce),
  );
}

ThemeData construireTheme(Brightness luminosite) {
  final schema = _schema(luminosite);
  final sombre = luminosite == Brightness.dark;
  final texte = _texte(schema.onSurface, schema.onSurfaceVariant);
  final indicateur = sombre ? Couleurs.dore.withValues(alpha: 0.22) : Couleurs.dore.withValues(alpha: 0.32);
  final arrondi = BorderRadius.circular(10);

  return ThemeData(
    brightness: luminosite,
    colorScheme: schema,
    scaffoldBackgroundColor: sombre ? Couleurs.fondSombre : Couleurs.fondClair,
    canvasColor: sombre ? Couleurs.fondSombre : Couleurs.fondClair,
    textTheme: texte,
    primaryTextTheme: _texte(schema.onPrimary, schema.onPrimary),
    dividerTheme: DividerThemeData(color: schema.outlineVariant, thickness: 1, space: 1),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: schema.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: arrondi, side: BorderSide(color: schema.outlineVariant)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: schema.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: indicateur,
      elevation: 0,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (etats) => texte.labelMedium!.copyWith(
          fontWeight: etats.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (etats) => IconThemeData(
          color: etats.contains(WidgetState.selected)
              ? (sombre ? Couleurs.dore : Couleurs.vertInstitutionnel)
              : schema.onSurfaceVariant,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: schema.surface,
      indicatorColor: indicateur,
      selectedIconTheme: IconThemeData(color: sombre ? Couleurs.dore : Couleurs.vertInstitutionnel),
      unselectedIconTheme: IconThemeData(color: schema.onSurfaceVariant),
      selectedLabelTextStyle: texte.labelLarge!.copyWith(fontWeight: FontWeight.w700),
      unselectedLabelTextStyle: texte.labelLarge!.copyWith(
        fontWeight: FontWeight.w500,
        color: schema.onSurfaceVariant,
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: schema.onSurfaceVariant,
      titleTextStyle: texte.bodyLarge!.copyWith(fontWeight: FontWeight.w600),
      subtitleTextStyle: texte.bodyMedium!.copyWith(color: schema.onSurfaceVariant),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: schema.surface,
      selectedColor: schema.primaryContainer,
      side: BorderSide(color: schema.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      labelStyle: texte.labelMedium,
      showCheckmark: false,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: sombre ? Couleurs.vertLumineux : Couleurs.vertSecondaire,
        foregroundColor: sombre ? Couleurs.fondSombre : Couleurs.blanc,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: texte.labelLarge,
        minimumSize: const Size(48, 44),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: schema.primary,
        side: BorderSide(color: schema.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: texte.labelLarge,
        minimumSize: const Size(48, 44),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: schema.primary, textStyle: texte.labelLarge),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: schema.inverseSurface,
      contentTextStyle: texte.bodyMedium!.copyWith(color: schema.onInverseSurface),
    ),
    tooltipTheme: TooltipThemeData(
      textStyle: texte.labelMedium!.copyWith(color: schema.onInverseSurface),
      decoration: BoxDecoration(color: schema.inverseSurface, borderRadius: BorderRadius.circular(6)),
      waitDuration: const Duration(milliseconds: 400),
    ),
    focusColor: Couleurs.dore.withValues(alpha: 0.28),
    visualDensity: VisualDensity.standard,
  );
}

/// Décoration commune des champs de saisie.
InputDecoration decorationChamp(
  BuildContext context, {
  String? indication,
  IconData? icone,
  Widget? suffixe,
  bool surFondFonce = false,
}) {
  final schema = Theme.of(context).colorScheme;
  final arrondi = BorderRadius.circular(10);
  final fond = surFondFonce ? Couleurs.blanc : schema.surface;
  return InputDecoration(
    hintText: indication,
    hintStyle: TextStyle(color: surFondFonce ? Couleurs.encreDouce : schema.onSurfaceVariant),
    prefixIcon: icone == null ? null : Icon(icone, color: surFondFonce ? Couleurs.encreDouce : null),
    suffixIcon: suffixe,
    filled: true,
    fillColor: fond,
    isDense: false,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: OutlineInputBorder(borderRadius: arrondi, borderSide: BorderSide(color: schema.outlineVariant)),
    enabledBorder: OutlineInputBorder(
      borderRadius: arrondi,
      borderSide: BorderSide(color: surFondFonce ? Colors.transparent : schema.outlineVariant),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: arrondi,
      borderSide: const BorderSide(color: Couleurs.dore, width: 2),
    ),
  );
}

/// Barre d'application sobre, sans teinte au défilement.
AppBar barreApplication(
  BuildContext context, {
  required Widget titre,
  List<Widget>? actions,
  PreferredSizeWidget? bas,
}) {
  final theme = Theme.of(context);
  return AppBar(
    title: titre,
    actions: actions,
    bottom: bas,
    backgroundColor: theme.scaffoldBackgroundColor,
    foregroundColor: theme.colorScheme.onSurface,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    centerTitle: false,
    titleTextStyle: theme.textTheme.titleLarge,
    shape: Border(bottom: BorderSide(color: theme.colorScheme.outlineVariant)),
  );
}

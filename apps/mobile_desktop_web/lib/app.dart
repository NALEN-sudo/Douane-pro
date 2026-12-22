import 'dart:async';

import 'package:flutter/foundation.dart' show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'ecrans/demarrage.dart';
import 'etat/fournisseurs.dart';
import 'outils/application.dart';
import 'routes.dart';
import 'theme/theme.dart';

/// Déclare la licence des polices fournies (SIL Open Font License).
void enregistrerLicences() {
  LicenseRegistry.addLicense(() async* {
    for (final (police, fichier) in [
      ('Source Sans 3', 'assets/polices/OFL-SourceSans.md'),
      ('Source Serif 4', 'assets/polices/OFL-SourceSerif.md'),
    ]) {
      try {
        yield LicenseEntryWithLineBreaks([police], await rootBundle.loadString(fichier));
      } catch (_) {
        // Fichier de licence absent des ressources : rien à déclarer.
      }
    }
  });
}

/// Racine : écran de démarrage tant que les données s'ouvrent, puis l'application.
class ApplicationDouane extends ConsumerWidget {
  const ApplicationDouane({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stockage = ref.watch(stockageProvider);
    return stockage.when(
      data: (_) => const ApplicationPrete(),
      loading: () => const _ApplicationSimple(child: EcranDemarrage()),
      error: (erreur, pile) => _ApplicationSimple(
        child: EcranDemarrage(erreur: erreur, reessayer: () => ref.invalidate(stockageProvider)),
      ),
    );
  }
}

class _ApplicationSimple extends StatelessWidget {
  const _ApplicationSimple({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: nomApplication,
        debugShowCheckedModeBanner: false,
        theme: construireTheme(Brightness.light),
        darkTheme: construireTheme(Brightness.dark),
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: child,
      );
}

/// Application une fois les données ouvertes (les fournisseurs de données sont prêts).
class ApplicationPrete extends ConsumerStatefulWidget {
  const ApplicationPrete({super.key, this.emplacementInitial});

  /// Pour les tests : page affichée au lancement.
  final String? emplacementInitial;

  @override
  ConsumerState<ApplicationPrete> createState() => _EtatApplicationPrete();
}

class _EtatApplicationPrete extends ConsumerState<ApplicationPrete> {
  late final GoRouter _routeur;

  @override
  void initState() {
    super.initState();
    final reglages = ref.read(reglagesProvider);
    _routeur = creerRouteur(
      presentationVue: reglages.presentationVue,
      inscriptionAProposer: reglages.inscriptionAProposer && ref.read(formulaireInscriptionProvider).configure,
    );
    // inscription restée en attente faute de connexion : nouvel essai, sans bloquer
    unawaited(ref.read(serviceInscriptionProvider).envoyerSiNecessaire().catchError((Object _) => false));
    final initial = widget.emplacementInitial;
    if (initial != null) {
      _routeur.go(initial);
    }
  }

  @override
  void dispose() {
    _routeur.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reglages = ref.watch(reglagesProvider);
    return MaterialApp.router(
      title: nomApplication,
      debugShowCheckedModeBanner: false,
      theme: construireTheme(Brightness.light),
      darkTheme: construireTheme(Brightness.dark),
      themeMode: reglages.theme,
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: _routeur,
      builder: (context, enfant) {
        final media = MediaQuery.of(context);
        final systeme = media.textScaler.scale(16) / 16;
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(systeme * reglages.echelleTexte)),
          child: enfant ?? const SizedBox.shrink(),
        );
      },
    );
  }
}

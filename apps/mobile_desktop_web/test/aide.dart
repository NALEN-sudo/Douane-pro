import 'dart:convert';
import 'dart:io';

import 'package:douane_guinee_pro/app.dart';
import 'package:douane_guinee_pro/donnees/modeles.dart';
import 'package:douane_guinee_pro/donnees/paquet.dart';
import 'package:douane_guinee_pro/donnees/stockage.dart';
import 'package:douane_guinee_pro/donnees/utilisateur.dart';
import 'package:douane_guinee_pro/etat/fournisseurs.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqlite3/sqlite3.dart';

/// Paquet réel, copié dans les ressources par tool/preparer_donnees.sh.
const cheminPaquetTest = 'assets/donnees/donnees.sqlite';
const cheminManifesteTest = 'assets/donnees/manifeste.json';

PaquetDonnees? _paquet;

/// Le paquet de données réel, ouvert une fois en lecture seule pour tous les tests.
PaquetDonnees paquetReel() {
  final fichier = File(cheminPaquetTest);
  if (!fichier.existsSync()) {
    throw StateError('Paquet absent : lancer tool/preparer_donnees.sh avant les tests.');
  }
  return _paquet ??= PaquetDonnees(sqlite3.open(fichier.path, mode: OpenMode.readOnly));
}

ManifestePaquet manifesteReel() =>
    ManifestePaquet.depuisCarte(jsonDecode(File(cheminManifesteTest).readAsStringSync()) as Map<String, dynamic>);

BaseUtilisateur baseEnMemoire() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return BaseUtilisateur(NativeDatabase.memory());
}

/// Monte l'application sur le paquet réel et une base personnelle en mémoire.
Future<BaseUtilisateur> monterApplication(
  WidgetTester tester, {
  String? emplacement,
  Reglages reglages = const Reglages(presentationVue: true),
  Size taille = const Size(420, 900),
  double densite = 1.0,
  GlobalKey? cleCapture,
  List<dynamic> substitutions = const [],
}) async {
  tester.view.physicalSize = taille * densite;
  tester.view.devicePixelRatio = densite;
  addTearDown(tester.view.reset);
  final base = baseEnMemoire();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        paquetProvider.overrideWithValue(paquetReel()),
        baseUtilisateurProvider.overrideWithValue(base),
        manifesteProvider.overrideWithValue(manifesteReel()),
        reglagesInitiauxProvider.overrideWithValue(reglages),
        ...substitutions,
      ],
      child: cleCapture == null
          ? ApplicationPrete(emplacementInitial: emplacement)
          : RepaintBoundary(key: cleCapture, child: ApplicationPrete(emplacementInitial: emplacement)),
    ),
  );
  await tester.pumpAndSettle();
  return base;
}

/// Démonte l'application et ferme la base personnelle (les flux drift
/// programment un minuteur nul à leur fermeture).
Future<void> demonter(WidgetTester tester, BaseUtilisateur base) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 20));
  await base.close();
  await tester.pump(const Duration(milliseconds: 20));
}

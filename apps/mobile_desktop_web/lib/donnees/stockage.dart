import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart' show ThemeMode;

import 'modeles.dart';
import 'paquet.dart';
import 'utilisateur.dart';

/// Emplacements des ressources du paquet de données (voir tool/preparer_donnees.sh).
const cheminPaquet = 'assets/donnees/donnees.sqlite';
const cheminManifeste = 'assets/donnees/manifeste.json';

Future<ManifestePaquet> lireManifeste() async {
  final texte = await rootBundle.loadString(cheminManifeste);
  return ManifestePaquet.depuisCarte(jsonDecode(texte) as Map<String, dynamic>);
}

/// Réglages de l'utilisateur, persistés dans la base personnelle.
class Reglages {
  const Reglages({
    this.theme = ThemeMode.system,
    this.echelleTexte = 1.0,
    this.presentationVue = false,
    this.inscriptionAProposer = false,
  });

  final ThemeMode theme;
  final double echelleTexte;
  final bool presentationVue;

  /// Vrai tant que l'écran d'inscription n'a été ni validé ni remis à plus
  /// tard sur cet appareil (lu dans la base personnelle).
  final bool inscriptionAProposer;

  static const echelleMin = 0.85;
  static const echelleMax = 1.6;

  factory Reglages.depuisCarte(Map<String, String> carte) {
    final theme = ThemeMode.values.where((m) => m.name == carte['theme']).firstOrNull ?? ThemeMode.system;
    final echelle = double.tryParse(carte['echelle_texte'] ?? '') ?? 1.0;
    return Reglages(
      theme: theme,
      echelleTexte: echelle.clamp(echelleMin, echelleMax).toDouble(),
      presentationVue: carte['presentation_vue'] == '1',
      inscriptionAProposer: carte['inscription_choix'] == null,
    );
  }

  Reglages copie({ThemeMode? theme, double? echelleTexte, bool? presentationVue, bool? inscriptionAProposer}) =>
      Reglages(
        theme: theme ?? this.theme,
        echelleTexte: echelleTexte ?? this.echelleTexte,
        presentationVue: presentationVue ?? this.presentationVue,
        inscriptionAProposer: inscriptionAProposer ?? this.inscriptionAProposer,
      );
}

/// Ce qu'ouvre l'application au démarrage : le paquet en lecture seule et la
/// base personnelle.
class Stockage {
  Stockage({
    required this.paquet,
    required this.utilisateur,
    required this.manifeste,
    required this.reglages,
  });

  final PaquetDonnees paquet;
  final BaseUtilisateur utilisateur;
  final ManifestePaquet manifeste;
  final Reglages reglages;

  Future<void> fermer() async {
    paquet.fermer();
    await utilisateur.close();
  }
}

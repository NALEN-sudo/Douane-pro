import 'dart:math';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:http/http.dart' as http;

import '../outils/application.dart';
import 'utilisateur.dart';

/// Formulaire Google qui reçoit les inscriptions (e-mail facultatif) et le
/// signalement anonyme de chaque installation. L'adresse d'un formulaire est
/// publique : ce n'est pas un secret. Tant que [idFormulaire] est vide, l'écran
/// d'inscription n'est pas proposé et rien n'est envoyé.
class FormulaireInscription {
  const FormulaireInscription({
    required this.idFormulaire,
    required this.champEmail,
    required this.champInstallation,
    required this.champVersion,
    required this.champPlateforme,
  });

  /// Identifiant de publication (`https://docs.google.com/forms/d/e/<id>/viewform`).
  final String idFormulaire;

  /// Noms des champs du formulaire (`entry.123456789`).
  final String champEmail;
  final String champInstallation;
  final String champVersion;
  final String champPlateforme;

  bool get configure => idFormulaire.isNotEmpty && champEmail.isNotEmpty && champInstallation.isNotEmpty;

  Uri get adresseEnvoi => Uri.https('docs.google.com', '/forms/d/e/$idFormulaire/formResponse');
}

/// Formulaire du projet « Douane Guinée Pro – inscriptions », créé par le
/// porteur du projet le 22 décembre 2026 (réponses visibles dans son compte Google).
const formulaireInscription = FormulaireInscription(
  idFormulaire: '1FAIpQLSe3v866X4u8QT3obZa2QbloAP1SAmWJFFEC0-fJnbKdkwW3JQ',
  champEmail: 'entry.1350581854',
  champInstallation: 'entry.1450753826',
  champVersion: 'entry.2084415377',
  champPlateforme: 'entry.1241030097',
);

/// Envoie les champs d'un formulaire ; vrai si la réponse est enregistrée.
typedef EnvoiFormulaire = Future<bool> Function(Uri adresse, Map<String, String> champs);

/// Envoi réel par HTTPS. Sur le Web, Google Forms ne permet pas de lire la
/// réponse (règle d'origine du navigateur) : la requête part, l'envoi est
/// considéré comme fait.
Future<bool> envoyerFormulaireHttp(Uri adresse, Map<String, String> champs) async {
  try {
    final reponse = await http.post(adresse, body: champs).timeout(const Duration(seconds: 20));
    return reponse.statusCode == 200;
  } catch (_) {
    return kIsWeb;
  }
}

final _emailValide = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');

/// Adresse normalisée, ou null si elle n'a pas la forme d'une adresse e-mail.
String? normaliserEmail(String saisie) {
  final email = saisie.trim().toLowerCase();
  return _emailValide.hasMatch(email) && email.length <= 254 ? email : null;
}

/// État de l'inscription sur cet appareil.
class EtatInscription {
  const EtatInscription({required this.choix, required this.email, required this.envoyee});

  /// `email`, `plus_tard`, ou null si l'écran n'a jamais été passé.
  final String? choix;
  final String? email;
  final bool envoyee;

  bool get proposee => choix != null;
}

/// Inscription : identifiant d'installation tiré au hasard, choix de
/// l'utilisateur, envoi au formulaire (repris au lancement suivant si
/// l'appareil était hors connexion).
class ServiceInscription {
  ServiceInscription({required this.base, required this.formulaire, required this.envoyer});

  final BaseUtilisateur base;
  final FormulaireInscription formulaire;
  final EnvoiFormulaire envoyer;

  static const cleInstallation = 'installation_id';
  static const cleChoix = 'inscription_choix';
  static const cleEmail = 'inscription_email';
  static const cleEnvoyee = 'inscription_envoyee';

  static String get plateforme => kIsWeb ? 'web' : defaultTargetPlatform.name;

  Future<EtatInscription> etat() async {
    final r = await base.lireReglages();
    final email = r[cleEmail];
    return EtatInscription(
      choix: r[cleChoix],
      email: (email == null || email.isEmpty) ? null : email,
      envoyee: r[cleEnvoyee] == '1',
    );
  }

  /// Identifiant anonyme de l'installation (32 chiffres hexadécimaux).
  Future<String> identifiant() async {
    final existant = (await base.lireReglages())[cleInstallation];
    if (existant != null && existant.isNotEmpty) return existant;
    final hasard = Random.secure();
    final id = [for (var i = 0; i < 16; i++) hasard.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
    await base.ecrireReglage(cleInstallation, id);
    return id;
  }

  /// Mémorise le choix (adresse ou « plus tard ») ; l'envoi suit par
  /// [envoyerSiNecessaire], sans faire attendre l'utilisateur.
  Future<void> memoriser({String? email}) async {
    await base.ecrireReglage(cleChoix, email == null ? 'plus_tard' : 'email');
    await base.ecrireReglage(cleEmail, email ?? '');
    await base.ecrireReglage(cleEnvoyee, '0');
  }

  /// Envoie le choix enregistré s'il ne l'est pas encore. Ne fait rien tant
  /// que l'écran n'a pas été passé ou que le formulaire n'est pas configuré.
  Future<bool> envoyerSiNecessaire() async {
    if (!formulaire.configure) return false;
    final e = await etat();
    if (!e.proposee) return false;
    if (e.envoyee) return true;
    final champs = {
      formulaire.champEmail: e.email ?? '',
      formulaire.champInstallation: await identifiant(),
      if (formulaire.champVersion.isNotEmpty) formulaire.champVersion: versionApplication,
      if (formulaire.champPlateforme.isNotEmpty) formulaire.champPlateforme: plateforme,
    };
    final fait = await envoyer(formulaire.adresseEnvoi, champs);
    if (fait) await base.ecrireReglage(cleEnvoyee, '1');
    return fait;
  }
}

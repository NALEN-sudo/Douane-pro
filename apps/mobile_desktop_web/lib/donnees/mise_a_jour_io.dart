import 'dart:io';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Android, iOS, Windows et tests.
bool get estAndroid => Platform.isAndroid;

/// Pas de vérification automatique pendant les tests (`flutter test`).
bool get verificationAutorisee => !Platform.environment.containsKey('FLUTTER_TEST');

/// Exemple : `3.12.0 (stable) (…) on "android_arm64"`.
String get versionDart => Platform.version;

Future<String> dossierTelechargement() async => (await getTemporaryDirectory()).path;

/// Écrit le flux dans le fichier (remplacé s'il existe).
Future<void> ecrireFichier(String chemin, Stream<List<int>> flux) async {
  final fichier = File(chemin);
  if (await fichier.exists()) await fichier.delete();
  final sortie = fichier.openWrite();
  try {
    await sortie.addStream(flux);
  } finally {
    await sortie.close();
  }
}

Future<void> supprimerFichier(String chemin) async {
  final fichier = File(chemin);
  if (await fichier.exists()) await fichier.delete();
}

/// Ouvre l'installateur d'Android sur l'APK ; null si l'installateur s'est
/// ouvert, sinon la raison de l'échec.
Future<String?> ouvrirInstallateur(String chemin) async {
  final resultat = await OpenFilex.open(chemin, type: 'application/vnd.android.package-archive');
  return resultat.type == ResultType.done ? null : resultat.message;
}

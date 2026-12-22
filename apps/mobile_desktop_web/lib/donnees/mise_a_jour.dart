import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart' show Digest, sha256;
import 'package:http/http.dart' as http;

import '../outils/application.dart';
import 'mise_a_jour_plateforme.dart';

/// Dépôt public où la CI publie chaque nouvelle version Android (GitHub
/// Releases) avec un fichier `version.json` qui la décrit.
const depotPublication = 'NALEN-sudo/Douane-pro';

final adresseDerniereVersion =
    Uri.parse('https://github.com/$depotPublication/releases/latest/download/version.json');

Uri pagePublication(String version) => Uri.parse('https://github.com/$depotPublication/releases/tag/v$version');

/// Un APK publié : nom, taille et empreinte SHA-256 (contrôlée après le
/// téléchargement).
class FichierApk {
  const FichierApk({required this.fichier, required this.taille, required this.empreinte});

  final String fichier;
  final int taille;
  final String empreinte;

  factory FichierApk.depuisJson(Map<String, dynamic> j) => FichierApk(
        fichier: j['fichier'] as String,
        taille: (j['taille'] as num).toInt(),
        empreinte: (j['sha256'] as String).toLowerCase(),
      );
}

/// Contenu de `version.json`.
class VersionPubliee {
  const VersionPubliee({
    required this.version,
    required this.build,
    required this.date,
    required this.notes,
    required this.apk,
  });

  final String version;
  final int build;
  final String date;
  final String notes;

  /// Par architecture : `arm64-v8a`, `armeabi-v7a`, `universel`.
  final Map<String, FichierApk> apk;

  factory VersionPubliee.depuisJson(Map<String, dynamic> j) => VersionPubliee(
        version: j['version'] as String,
        build: (j['build'] as num?)?.toInt() ?? 0,
        date: (j['date'] as String?) ?? '',
        notes: (j['notes'] as String?) ?? '',
        apk: {
          for (final e in ((j['apk'] as Map?) ?? const {}).entries)
            e.key as String: FichierApk.depuisJson((e.value as Map).cast<String, dynamic>()),
        },
      );

  /// APK pour l'architecture du téléphone, sinon l'APK universel.
  FichierApk? apkPour(String architecture) => apk[architecture] ?? apk['universel'];

  Uri adresseApk(FichierApk f) =>
      Uri.parse('https://github.com/$depotPublication/releases/download/v$version/${f.fichier}');
}

/// Compare deux numéros de version (« 0.10.0 » > « 0.9.2 »).
int comparerVersions(String a, String b) {
  List<int> parties(String v) => [for (final p in v.split('.')) int.tryParse(p.trim()) ?? 0];
  final pa = parties(a), pb = parties(b);
  for (var i = 0; i < 3; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x.compareTo(y);
  }
  return 0;
}

/// Architecture Android d'après la version de Dart (`… on "android_arm64"`).
String architectureDepuisVersionDart(String versionDart) {
  if (versionDart.contains('"android_arm64"')) return 'arm64-v8a';
  if (versionDart.contains('"android_arm"')) return 'armeabi-v7a';
  if (versionDart.contains('"android_x64"')) return 'x86_64';
  return 'universel';
}

String get architectureAppareil => architectureDepuisVersionDart(versionDart);

class EchecMiseAJour implements Exception {
  const EchecMiseAJour(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Recherche et téléchargement des nouvelles versions.
class ServiceMiseAJour {
  ServiceMiseAJour({http.Client? client, this.versionActuelle = versionApplication})
      : _client = client ?? http.Client();

  final http.Client _client;
  final String versionActuelle;

  /// La version publiée si elle est plus récente que celle installée, sinon
  /// null. Lève [EchecMiseAJour] si la vérification est impossible.
  Future<VersionPubliee?> chercher() async {
    final http.Response reponse;
    try {
      reponse = await _client.get(adresseDerniereVersion).timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const EchecMiseAJour('Pas de réponse du serveur : vérifiez la connexion.');
    } catch (_) {
      throw const EchecMiseAJour('Pas de connexion à Internet.');
    }
    if (reponse.statusCode == 404) return null; // aucune version publiée
    if (reponse.statusCode != 200) {
      throw EchecMiseAJour('Vérification impossible (code ${reponse.statusCode}).');
    }
    final VersionPubliee publiee;
    try {
      publiee = VersionPubliee.depuisJson(jsonDecode(utf8.decode(reponse.bodyBytes)) as Map<String, dynamic>);
    } catch (_) {
      throw const EchecMiseAJour('Description de la version illisible.');
    }
    return comparerVersions(publiee.version, versionActuelle) > 0 ? publiee : null;
  }

  /// Télécharge l'APK dans [dossier], contrôle sa taille et son empreinte, et
  /// renvoie son chemin. [progression] reçoit les octets reçus et le total.
  Future<String> telecharger(
    VersionPubliee version,
    FichierApk apk, {
    required String dossier,
    void Function(int recus, int total)? progression,
  }) async {
    final chemin = '$dossier/${apk.fichier}';
    final http.StreamedResponse reponse;
    try {
      reponse = await _client.send(http.Request('GET', version.adresseApk(apk)));
    } catch (_) {
      throw const EchecMiseAJour('Téléchargement impossible : pas de connexion à Internet.');
    }
    if (reponse.statusCode != 200) {
      throw EchecMiseAJour('Téléchargement impossible (code ${reponse.statusCode}).');
    }
    final total = reponse.contentLength ?? apk.taille;
    var recus = 0;
    final empreinte = _Empreinte();
    final calcul = sha256.startChunkedConversion(empreinte);
    try {
      await ecrireFichier(
        chemin,
        reponse.stream.map((morceau) {
          recus += morceau.length;
          calcul.add(morceau);
          progression?.call(recus, total);
          return morceau;
        }),
      );
    } catch (_) {
      await supprimerFichier(chemin);
      throw const EchecMiseAJour('Téléchargement interrompu : réessayez.');
    }
    calcul.close();
    if (recus != apk.taille || empreinte.valeur.toString() != apk.empreinte) {
      await supprimerFichier(chemin);
      throw const EchecMiseAJour('Fichier reçu incomplet ou altéré : il a été supprimé. Réessayez.');
    }
    return chemin;
  }
}

class _Empreinte implements Sink<Digest> {
  late Digest valeur;

  @override
  void add(Digest data) => valeur = data;

  @override
  void close() {}
}

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import 'paquet.dart';
import 'stockage.dart';
import 'utilisateur.dart';

/// Copie le paquet fourni avec l'application dans le dossier de l'application
/// (une seule fois par version), puis l'ouvre en lecture seule.
Future<Stockage> ouvrirStockage() async {
  final manifeste = await lireManifeste();
  final dossier = await getApplicationSupportDirectory();
  final dossierDonnees = Directory(p.join(dossier.path, 'donnees'));
  await dossierDonnees.create(recursive: true);

  final nom = 'donnees-${manifeste.version}-${manifeste.empreinte.substring(0, 12)}.sqlite';
  final fichier = File(p.join(dossierDonnees.path, nom));
  if (!await fichier.exists() || await fichier.length() != manifeste.taille) {
    final octets = await rootBundle.load(cheminPaquet);
    final partiel = File('${fichier.path}.partiel');
    await partiel.writeAsBytes(
      octets.buffer.asUint8List(octets.offsetInBytes, octets.lengthInBytes),
      flush: true,
    );
    await partiel.rename(fichier.path);
    // Les copies d'anciennes versions du paquet (données publiques fournies
    // avec l'application, jamais modifiées) ne servent plus.
    await for (final entree in dossierDonnees.list()) {
      final base = p.basename(entree.path);
      if (entree is File && base != nom && base.startsWith('donnees-')) {
        await entree.delete();
      }
    }
  }

  final paquet = PaquetDonnees(sqlite3.open(fichier.path, mode: OpenMode.readOnly));
  paquet.verifierSchema();

  final utilisateur = BaseUtilisateur(
    NativeDatabase.createInBackground(File(p.join(dossier.path, 'utilisateur.sqlite'))),
  );
  final reglages = Reglages.depuisCarte(await utilisateur.lireReglages());
  return Stockage(paquet: paquet, utilisateur: utilisateur, manifeste: manifeste, reglages: reglages);
}

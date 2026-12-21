import 'package:drift/wasm.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:sqlite3/wasm.dart';
import 'package:typed_data/typed_buffers.dart';

import 'paquet.dart';
import 'stockage.dart';
import 'utilisateur.dart';

/// Dans le navigateur : SQLite compilé en WebAssembly (web/sqlite3.wasm).
/// Le paquet est chargé en mémoire ; la base personnelle est conservée dans
/// IndexedDB.
Future<Stockage> ouvrirStockage() async {
  final manifeste = await lireManifeste();
  final sqlite = await WasmSqlite3.loadFromUrlString('sqlite3.wasm');

  final memoire = InMemoryFileSystem(name: 'paquet');
  final octets = await rootBundle.load(cheminPaquet);
  memoire.fileData['/donnees.sqlite'] = Uint8Buffer()
    ..addAll(octets.buffer.asUint8List(octets.offsetInBytes, octets.lengthInBytes));
  sqlite.registerVirtualFileSystem(memoire);

  final indexedDb = await IndexedDbFileSystem.open(dbName: 'douane_guinee_pro');
  sqlite.registerVirtualFileSystem(indexedDb, makeDefault: true);

  final paquet = PaquetDonnees(sqlite.open('/donnees.sqlite', vfs: 'paquet', mode: OpenMode.readOnly));
  paquet.verifierSchema();

  final utilisateur = BaseUtilisateur(
    WasmDatabase(sqlite3: sqlite, path: '/utilisateur.sqlite', fileSystem: indexedDb),
  );
  final reglages = Reglages.depuisCarte(await utilisateur.lireReglages());
  return Stockage(paquet: paquet, utilisateur: utilisateur, manifeste: manifeste, reglages: reglages);
}

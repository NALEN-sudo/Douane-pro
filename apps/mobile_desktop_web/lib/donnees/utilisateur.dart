import 'package:drift/drift.dart';

part 'utilisateur.g.dart';

/// Nature des éléments que l'on peut mettre en favori, annoter ou consulter.
abstract final class Nature {
  static const article = 'article';
  static const tarif = 'tarif';
  static const document = 'document';
  static const page = 'page';
}

@DataClassName('Favori')
class Favoris extends Table {
  TextColumn get nature => text()();
  TextColumn get reference => text()();
  TextColumn get titre => text()();
  TextColumn get sousTitre => text().nullable()();
  DateTimeColumn get creeLe => dateTime()();

  @override
  Set<Column> get primaryKey => {nature, reference};
}

@DataClassName('Note')
class Notes extends Table {
  TextColumn get nature => text()();
  TextColumn get reference => text()();
  TextColumn get titre => text()();
  TextColumn get contenu => text()();
  DateTimeColumn get modifieeLe => dateTime()();

  @override
  Set<Column> get primaryKey => {nature, reference};
}

@DataClassName('Consultation')
class Historique extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nature => text()();
  TextColumn get reference => text()();
  TextColumn get titre => text()();
  TextColumn get sousTitre => text().nullable()();
  DateTimeColumn get consulteLe => dateTime()();
}

/// Réglages stockés (clé, valeur). La classe s'appelle TableReglages pour ne
/// pas se confondre avec Reglages (stockage.dart), qui en donne la lecture typée.
@DataClassName('Reglage')
class TableReglages extends Table {
  @override
  String get tableName => 'reglages';

  TextColumn get cle => text()();
  TextColumn get valeur => text()();

  @override
  Set<Column> get primaryKey => {cle};
}

/// Recherches faites (une ligne par saisie, la plus récente conservée).
@DataClassName('RechercheRecente')
class Recherches extends Table {
  TextColumn get requete => text()();
  DateTimeColumn get faiteLe => dateTime()();

  @override
  Set<Column> get primaryKey => {requete};
}

/// Simulation du calculateur : données saisies et résultat (JSON), date de la
/// déclaration et version des règles utilisées, pour la relire ou la recalculer.
@DataClassName('SimulationEnregistree')
class Simulations extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get titre => text()();
  TextColumn get dateDeclaration => text()();
  TextColumn get entree => text()();
  TextColumn get resultat => text()();
  TextColumn get statut => text()();
  TextColumn get total => text().nullable()();
  TextColumn get referentiel => text()();
  DateTimeColumn get creeLe => dateTime()();
}

/// Données personnelles, stockées sur l'appareil uniquement (drift / SQLite) :
/// favoris, notes, historique de consultation, recherches, simulations et réglages.
@DriftDatabase(tables: [Favoris, Notes, Historique, TableReglages, Recherches, Simulations])
class BaseUtilisateur extends _$BaseUtilisateur {
  BaseUtilisateur(super.e);

  /// Nombre maximal d'entrées conservées dans l'historique.
  static const limiteHistorique = 200;

  /// Nombre maximal de recherches conservées.
  static const limiteRecherches = 30;

  /// 1 : favoris, notes, historique, réglages. 2 : recherches récentes.
  /// 3 : simulations du calculateur.
  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, depuis, vers) async {
          if (depuis < 2) {
            await m.createTable(recherches);
          }
          if (depuis < 3) {
            await m.createTable(simulations);
          }
        },
      );

  // --- Favoris -------------------------------------------------------------

  Stream<List<Favori>> surveillerFavoris() =>
      (select(favoris)..orderBy([(f) => OrderingTerm.desc(f.creeLe)])).watch();

  Stream<bool> surveillerEstFavori(String nature, String reference) => (select(favoris)
        ..where((f) => f.nature.equals(nature) & f.reference.equals(reference)))
      .watch()
      .map((lignes) => lignes.isNotEmpty);

  /// Ajoute l'élément aux favoris, ou l'en retire s'il y est déjà.
  /// Renvoie vrai si l'élément est en favori après l'opération.
  Future<bool> basculerFavori({
    required String nature,
    required String reference,
    required String titre,
    String? sousTitre,
  }) {
    return transaction(() async {
      final supprimes = await (delete(favoris)
            ..where((f) => f.nature.equals(nature) & f.reference.equals(reference)))
          .go();
      if (supprimes > 0) {
        return false;
      }
      await into(favoris).insert(FavorisCompanion.insert(
        nature: nature,
        reference: reference,
        titre: titre,
        sousTitre: Value(sousTitre),
        creeLe: DateTime.now(),
      ));
      return true;
    });
  }

  Future<void> retirerFavori(String nature, String reference) => (delete(favoris)
        ..where((f) => f.nature.equals(nature) & f.reference.equals(reference)))
      .go();

  // --- Notes ---------------------------------------------------------------

  Stream<List<Note>> surveillerNotes() =>
      (select(notes)..orderBy([(n) => OrderingTerm.desc(n.modifieeLe)])).watch();

  Stream<Note?> surveillerNote(String nature, String reference) => (select(notes)
        ..where((n) => n.nature.equals(nature) & n.reference.equals(reference)))
      .watchSingleOrNull();

  /// Enregistre la note ; une note vide est supprimée.
  Future<void> enregistrerNote({
    required String nature,
    required String reference,
    required String titre,
    required String contenu,
  }) async {
    final texte = contenu.trim();
    if (texte.isEmpty) {
      await (delete(notes)..where((n) => n.nature.equals(nature) & n.reference.equals(reference))).go();
      return;
    }
    await into(notes).insertOnConflictUpdate(NotesCompanion.insert(
      nature: nature,
      reference: reference,
      titre: titre,
      contenu: texte,
      modifieeLe: DateTime.now(),
    ));
  }

  // --- Historique ----------------------------------------------------------

  Stream<List<Consultation>> surveillerHistorique({int limite = limiteHistorique}) =>
      (select(historique)
            ..orderBy([(h) => OrderingTerm.desc(h.consulteLe), (h) => OrderingTerm.desc(h.id)])
            ..limit(limite))
          .watch();

  /// Note la consultation d'un élément (une seule entrée par élément, la plus récente).
  Future<void> noterConsultation({
    required String nature,
    required String reference,
    required String titre,
    String? sousTitre,
  }) {
    return transaction(() async {
      await (delete(historique)
            ..where((h) => h.nature.equals(nature) & h.reference.equals(reference)))
          .go();
      await into(historique).insert(HistoriqueCompanion.insert(
        nature: nature,
        reference: reference,
        titre: titre,
        sousTitre: Value(sousTitre),
        consulteLe: DateTime.now(),
      ));
      await customStatement(
        'DELETE FROM historique WHERE id NOT IN '
        '(SELECT id FROM historique ORDER BY consulte_le DESC, id DESC LIMIT $limiteHistorique)',
      );
    });
  }

  Future<int> effacerHistorique() => delete(historique).go();

  // --- Recherches récentes --------------------------------------------------

  Stream<List<RechercheRecente>> surveillerRecherches({int limite = 8}) => (select(recherches)
        ..orderBy([(r) => OrderingTerm.desc(r.faiteLe), (r) => OrderingTerm.asc(r.requete)])
        ..limit(limite))
      .watch();

  /// Note une recherche (deux caractères au moins), en tête de liste.
  Future<void> noterRecherche(String requete) async {
    final texte = requete.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (texte.length < 2) return;
    await transaction(() async {
      await into(recherches).insertOnConflictUpdate(
        RecherchesCompanion.insert(requete: texte, faiteLe: DateTime.now()),
      );
      await customStatement(
        'DELETE FROM recherches WHERE requete NOT IN '
        '(SELECT requete FROM recherches ORDER BY faite_le DESC LIMIT $limiteRecherches)',
      );
    });
  }

  Future<int> effacerRecherches() => delete(recherches).go();

  // --- Simulations du calculateur --------------------------------------------

  Stream<List<SimulationEnregistree>> surveillerSimulations() =>
      (select(simulations)..orderBy([(s) => OrderingTerm.desc(s.creeLe), (s) => OrderingTerm.desc(s.id)])).watch();

  Future<SimulationEnregistree?> simulation(int id) => (select(simulations)..where((s) => s.id.equals(id))).getSingleOrNull();

  Future<int> enregistrerSimulation({
    required String titre,
    required String dateDeclaration,
    required String entree,
    required String resultat,
    required String statut,
    String? total,
    required String referentiel,
  }) =>
      into(simulations).insert(SimulationsCompanion.insert(
        titre: titre,
        dateDeclaration: dateDeclaration,
        entree: entree,
        resultat: resultat,
        statut: statut,
        total: Value(total),
        referentiel: referentiel,
        creeLe: DateTime.now(),
      ));

  Future<int> supprimerSimulation(int id) => (delete(simulations)..where((s) => s.id.equals(id))).go();

  // --- Réglages ------------------------------------------------------------

  Future<Map<String, String>> lireReglages() async {
    final lignes = await select(tableReglages).get();
    return {for (final r in lignes) r.cle: r.valeur};
  }

  Future<void> ecrireReglage(String cle, String valeur) =>
      into(tableReglages).insertOnConflictUpdate(TableReglagesCompanion.insert(cle: cle, valeur: valeur));
}

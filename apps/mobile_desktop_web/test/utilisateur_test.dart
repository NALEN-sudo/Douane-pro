import 'package:douane_guinee_pro/donnees/stockage.dart';
import 'package:douane_guinee_pro/donnees/utilisateur.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import 'aide.dart';

void main() {
  late BaseUtilisateur base;

  setUp(() => base = baseEnMemoire());
  tearDown(() => base.close());

  group('Favoris (non-régression V1)', () {
    test('ajout puis retrait par bascule', () async {
      expect(
        await base.basculerFavori(nature: Nature.article, reference: 'code-douanes-2015/59', titre: 'Article 59'),
        isTrue,
      );
      expect(await base.surveillerEstFavori(Nature.article, 'code-douanes-2015/59').first, isTrue);
      expect((await base.surveillerFavoris().first).single.titre, 'Article 59');
      expect(
        await base.basculerFavori(nature: Nature.article, reference: 'code-douanes-2015/59', titre: 'Article 59'),
        isFalse,
      );
      expect(await base.surveillerFavoris().first, isEmpty);
    });

    test('même référence, natures différentes : deux favoris', () async {
      await base.basculerFavori(nature: Nature.tarif, reference: '0101', titre: 'A');
      await base.basculerFavori(nature: Nature.document, reference: '0101', titre: 'B');
      expect((await base.surveillerFavoris().first).length, 2);
    });
  });

  group('Notes (non-régression V1)', () {
    test('enregistrement, modification, suppression par une note vide', () async {
      await base.enregistrerNote(nature: Nature.article, reference: 'x/1', titre: 'Article 1er', contenu: '  À relire  ');
      expect((await base.surveillerNote(Nature.article, 'x/1').first)!.contenu, 'À relire');
      await base.enregistrerNote(nature: Nature.article, reference: 'x/1', titre: 'Article 1er', contenu: 'Version 2');
      final notes = await base.surveillerNotes().first;
      expect(notes.single.contenu, 'Version 2');
      await base.enregistrerNote(nature: Nature.article, reference: 'x/1', titre: 'Article 1er', contenu: '   ');
      expect(await base.surveillerNote(Nature.article, 'x/1').first, isNull);
    });
  });

  group('Historique (non-régression V1)', () {
    test('une entrée par élément, la plus récente en tête', () async {
      await base.noterConsultation(nature: Nature.article, reference: 'x/1', titre: 'Un');
      await base.noterConsultation(nature: Nature.article, reference: 'x/2', titre: 'Deux');
      await base.noterConsultation(nature: Nature.article, reference: 'x/1', titre: 'Un');
      final h = await base.surveillerHistorique().first;
      expect(h.map((c) => c.reference), ['x/1', 'x/2']);
    });

    test('limité à ${BaseUtilisateur.limiteHistorique} entrées, effaçable', () async {
      for (var i = 0; i < BaseUtilisateur.limiteHistorique + 15; i++) {
        await base.noterConsultation(nature: Nature.tarif, reference: 'code-$i', titre: 'Code $i');
      }
      final h = await base.surveillerHistorique().first;
      expect(h.length, BaseUtilisateur.limiteHistorique);
      expect(h.first.reference, 'code-${BaseUtilisateur.limiteHistorique + 14}');
      expect(await base.effacerHistorique(), BaseUtilisateur.limiteHistorique);
      expect(await base.surveillerHistorique().first, isEmpty);
    });
  });

  group('Réglages', () {
    test('lecture et écriture', () async {
      expect(await base.lireReglages(), isEmpty);
      await base.ecrireReglage('theme', 'dark');
      await base.ecrireReglage('theme', 'light');
      await base.ecrireReglage('echelle_texte', '1.25');
      final r = Reglages.depuisCarte(await base.lireReglages());
      expect(r.theme, ThemeMode.light);
      expect(r.echelleTexte, 1.25);
      expect(r.presentationVue, isFalse);
    });

    test('valeurs hors bornes ou illisibles ramenées aux valeurs par défaut', () {
      final r = Reglages.depuisCarte({'theme': 'inconnu', 'echelle_texte': '9', 'presentation_vue': '1'});
      expect(r.theme, ThemeMode.system);
      expect(r.echelleTexte, Reglages.echelleMax);
      expect(r.presentationVue, isTrue);
    });
  });

  group('Recherches récentes (module 25)', () {
    test('saisie nettoyée, doublons fusionnés, la plus récente en tête', () async {
      await base.noterRecherche('  zone   frontalière ');
      await base.noterRecherche('x');
      await base.noterRecherche('riz');
      await base.noterRecherche('zone frontalière');
      final r = await base.surveillerRecherches().first;
      expect(r.map((e) => e.requete).toSet(), {'zone frontalière', 'riz'});
      expect(r.length, 2);
    });

    test('limitées à ${BaseUtilisateur.limiteRecherches}, effaçables', () async {
      for (var i = 0; i < BaseUtilisateur.limiteRecherches + 5; i++) {
        await base.noterRecherche('recherche $i');
      }
      expect((await base.surveillerRecherches(limite: 100).first).length, BaseUtilisateur.limiteRecherches);
      expect(await base.effacerRecherches(), BaseUtilisateur.limiteRecherches);
      expect(await base.surveillerRecherches().first, isEmpty);
    });
  });

  test('mise à niveau d\'une base au schéma 1 : favoris conservés, recherches ajoutées', () async {
    final ancienne = BaseUtilisateur(NativeDatabase.memory(setup: (db) {
      db.execute('CREATE TABLE "favoris" ("nature" TEXT NOT NULL, "reference" TEXT NOT NULL, '
          '"titre" TEXT NOT NULL, "sous_titre" TEXT NULL, "cree_le" INTEGER NOT NULL, PRIMARY KEY ("nature", "reference"))');
      db.execute('CREATE TABLE "notes" ("nature" TEXT NOT NULL, "reference" TEXT NOT NULL, "titre" TEXT NOT NULL, '
          '"contenu" TEXT NOT NULL, "modifiee_le" INTEGER NOT NULL, PRIMARY KEY ("nature", "reference"))');
      db.execute('CREATE TABLE "historique" ("id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, "nature" TEXT NOT NULL, '
          '"reference" TEXT NOT NULL, "titre" TEXT NOT NULL, "sous_titre" TEXT NULL, "consulte_le" INTEGER NOT NULL)');
      db.execute('CREATE TABLE "reglages" ("cle" TEXT NOT NULL, "valeur" TEXT NOT NULL, PRIMARY KEY ("cle"))');
      db.execute("INSERT INTO favoris VALUES ('article', 'code-douanes-2015/1', 'Article 1er', NULL, 1766300000)");
      db.execute("INSERT INTO reglages VALUES ('theme', 'dark')");
      db.userVersion = 1;
    }));
    addTearDown(ancienne.close);
    expect((await ancienne.surveillerFavoris().first).single.titre, 'Article 1er');
    expect(await ancienne.lireReglages(), {'theme': 'dark'});
    await ancienne.noterRecherche('zone frontalière');
    expect((await ancienne.surveillerRecherches().first).single.requete, 'zone frontalière');
  });

  group('Simulations du calculateur', () {
    test('enregistrement, liste la plus récente en tête, relecture et suppression', () async {
      final a = await base.enregistrerSimulation(
        titre: '1902.11.00.00',
        dateDeclaration: '2026-12-01',
        entree: '{"date":"2026-12-01"}',
        resultat: '{"statut":"complet"}',
        statut: 'complet',
        total: '65772250',
        referentiel: 'paquet 2026.12.3',
      );
      final b = await base.enregistrerSimulation(
        titre: '9999.99.99.99',
        dateDeclaration: '2026-12-02',
        entree: '{}',
        resultat: '{"statut":"bloque"}',
        statut: 'bloque',
        referentiel: 'paquet 2026.12.3',
      );
      expect([for (final s in await base.surveillerSimulations().first) s.id], [b, a]);
      final lue = await base.simulation(a);
      expect([lue!.total, lue.statut, lue.dateDeclaration], ['65772250', 'complet', '2026-12-01']);
      expect((await base.simulation(b))!.total, isNull);
      expect(await base.supprimerSimulation(a), 1);
      expect(await base.simulation(a), isNull);
    });
  });

  test('mise à niveau d\'une base au schéma 2 : recherches conservées, simulations ajoutées', () async {
    final ancienne = BaseUtilisateur(NativeDatabase.memory(setup: (db) {
      db.execute('CREATE TABLE "favoris" ("nature" TEXT NOT NULL, "reference" TEXT NOT NULL, '
          '"titre" TEXT NOT NULL, "sous_titre" TEXT NULL, "cree_le" INTEGER NOT NULL, PRIMARY KEY ("nature", "reference"))');
      db.execute('CREATE TABLE "notes" ("nature" TEXT NOT NULL, "reference" TEXT NOT NULL, "titre" TEXT NOT NULL, '
          '"contenu" TEXT NOT NULL, "modifiee_le" INTEGER NOT NULL, PRIMARY KEY ("nature", "reference"))');
      db.execute('CREATE TABLE "historique" ("id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, "nature" TEXT NOT NULL, '
          '"reference" TEXT NOT NULL, "titre" TEXT NOT NULL, "sous_titre" TEXT NULL, "consulte_le" INTEGER NOT NULL)');
      db.execute('CREATE TABLE "reglages" ("cle" TEXT NOT NULL, "valeur" TEXT NOT NULL, PRIMARY KEY ("cle"))');
      db.execute('CREATE TABLE "recherches" ("requete" TEXT NOT NULL, "faite_le" INTEGER NOT NULL, PRIMARY KEY ("requete"))');
      db.execute("INSERT INTO favoris VALUES ('article', 'code-douanes-2015/1', 'Article 1er', NULL, 1766300000)");
      db.userVersion = 2;
    }));
    addTearDown(ancienne.close);
    expect((await ancienne.surveillerFavoris().first).single.titre, 'Article 1er');
    final id = await ancienne.enregistrerSimulation(
      titre: '0101.21.00.00',
      dateDeclaration: '2026-12-01',
      entree: '{}',
      resultat: '{}',
      statut: 'complet',
      total: '177496',
      referentiel: 'paquet 2026.12.3',
    );
    expect((await ancienne.simulation(id))!.titre, '0101.21.00.00');
  });
}

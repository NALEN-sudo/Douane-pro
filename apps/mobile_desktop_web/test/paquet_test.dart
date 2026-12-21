import 'dart:io';

import 'package:douane_guinee_pro/donnees/modeles.dart';
import 'package:douane_guinee_pro/donnees/paquet.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';

void main() {
  late PaquetDonnees paquet;

  setUpAll(() => paquet = paquetReel());

  group('Paquet de données', () {
    test('schéma lisible et métadonnées', () {
      expect(PaquetDonnees.schemasPris, contains(paquet.schema));
      paquet.verifierSchema();
      expect(paquet.meta()['notice'], contains('non officielle'));
      expect(manifesteReel().version, paquet.meta()['version']);
    });

    test('deux textes juridiques : Code (467 articles) et Statut (63 articles)', () {
      final docs = paquet.documents();
      expect(docs.map((d) => d.code), ['code-douanes-2015', 'statut-personnel-douanes-2019']);
      expect(docs[0].nombreArticles, 467);
      expect(docs[0].statut, 'importe');
      expect(docs[1].nombreArticles, 63);
      expect(docs[1].statut, 'a_verifier');
    });
  });

  group('Textes', () {
    test('article 1er du Code : texte, source et pages', () {
      final a = paquet.article('code-douanes-2015', '1')!;
      expect(a.resume.libelle, 'Article 1er');
      expect(a.contenuTexte, contains('Analyse de risque'));
      expect(a.fichierSource, 'code-des-douanes-guinee-2015.pdf');
      expect(a.pagePdfDebut, 4);
      expect(a.pagePdfFin, 7);
      expect(a.precedent, isNull);
      expect(a.suivant!.numero, '2');
    });

    test('article 59 : version de la loi de finances 2017, à vérifier', () {
      final a = paquet.article('code-douanes-2015', '59')!;
      expect(a.resume.statut, 'a_verifier');
      expect(a.versionLibelle, contains('loi de finances 2017'));
      expect(a.nombreVersions, 2);
      expect(a.noteEditoriale, isNotNull);
      expect(a.fichierSource, 'code-douanes-consolide-2017.pdf');
    });

    test('historique des versions de l\'article 59 (paquet au schéma 3)', () {
      final a = paquet.article('code-douanes-2015', '59')!;
      final versions = paquet.versions(a.resume.id);
      if (paquet.schema < 3) {
        // paquet au schéma 2 : pas de table d'historique
        expect(versions, isEmpty);
        return;
      }
      expect(versions.map((v) => v.statutLibelle), ['Importé', 'À vérifier']);
      expect(versions.map((v) => v.fichierSource), ['code-des-douanes-guinee-2015.pdf', 'code-douanes-consolide-2017.pdf']);
      expect(versions.first.courante, isFalse);
      expect(versions.last.courante, isTrue);
      expect(versions.first.contenuHtml, isNot(versions.last.contenuHtml));
    });

    test('accès par numéro, y compris « 356 bis » (non-régression V1)', () {
      expect(paquet.articleParSaisie('code-douanes-2015', '356bis')!.numero, '356 bis');
      expect(paquet.articleParSaisie('code-douanes-2015', 'art. 356 BIS')!.libelle, 'Article 356 bis');
      expect(paquet.articleParSaisie('code-douanes-2015', '9999'), isNull);
    });

    test('renvois entre articles et articles citants (non-régression V1)', () {
      final a10 = paquet.article('code-douanes-2015', '10')!;
      expect(a10.renvois.map((r) => r.cible.numero).toSet(), containsAll(['30', '46']));
      final a30 = paquet.article('code-douanes-2015', '30')!;
      expect(a30.citePar.map((c) => c.numero), contains('10'));
    });

    test('sommaire hiérarchique complet (non-régression V1)', () {
      for (final doc in paquet.documents()) {
        final s = paquet.sommaire(doc.code)!;
        final dansArbre = s.racines.fold<int>(0, (n, r) => n + r.nombreArticles) + s.articlesHorsNoeud.length;
        expect(dansArbre, doc.nombreArticles, reason: doc.code);
        expect(s.articles.length, doc.nombreArticles);
      }
      final code = paquet.sommaire('code-douanes-2015')!;
      expect(code.racines.first.libelle, 'TITRE PREMIER');
    });
  });

  group('Recherche', () {
    test('plein texte, insensible aux accents, avec surlignage (non-régression V1)', () {
      final avec = paquet.rechercher('zone frontalière', filtre: Categorie.textes);
      final sans = paquet.rechercher('zone frontaliere', filtre: Categorie.textes);
      expect(avec.articles.total, greaterThan(0));
      expect(sans.articles.total, avec.articles.total);
      expect(avec.articles.elements.first.extrait, contains('\u0001'));
    });

    test('numéro d’article demandé directement', () {
      final r = paquet.rechercher('art. 59');
      expect(r.articleDirect!.numero, '59');
    });

    test('tarif par désignation et par code', () {
      final riz = paquet.rechercher('riz décortiqué', filtre: Categorie.tarif);
      expect(riz.tarif.elements.map((e) => e.ligne.code), contains('1006.20.00.00'));
      final code = paquet.rechercher('0101.21', filtre: Categorie.tarif);
      expect(code.tarif.elements.map((e) => e.ligne.code), contains('0101.21.00.00'));
      final complet = paquet.rechercher('0101.21.00.00');
      expect(complet.ligneDirecte!.libelle, 'Reproducteurs de race pure');
    });

    test('dictionnaire et bibliothèque', () {
      final r = paquet.rechercher('analyse de risque');
      expect(r.termes.elements.map((e) => e.terme.terme), contains('Analyse de risque'));
      final b = paquet.rechercher('admission temporaire', filtre: Categorie.bibliotheque);
      expect(b.pages.total, greaterThan(0));
      expect(b.pages.elements.map((e) => e.documentCode), contains('src-arrete-517-2020-regimes'));
    });

    test('saisie vide ou sans mot', () {
      expect(paquet.rechercher('   ').total, 0);
      expect(paquet.rechercher('!!!').total, 0);
    });
  });

  group('Tarif', () {
    test('21 sections, 97 chapitres, 6 379 lignes', () {
      final sections = paquet.sections();
      expect(sections.length, 21);
      expect(sections.fold<int>(0, (n, s) => n + s.chapitres.length), 97);
      expect(paquet.nombreLignesTarifaires(), 6379);
    });

    test('fiche 0101.21.00.00 : valeurs imprimées et taux décimaux', () {
      final f = paquet.fiche('0101.21.00.00')!;
      expect(f.ligne.libelle, 'Reproducteurs de race pure');
      expect(f.chapitre.numero, 1);
      final parCode = {for (final v in f.valeurs) v.taxe.code: v};
      expect(parCode['DD']!.valeurImprimee, '5');
      expect(parCode['DD']!.tauxPourcent, '5.0000');
      expect(parCode['TVA']!.exonere, isTrue);
      expect(parCode['CA']!.tauxPourcent, '0.2500');
      expect(f.valeurs.first.taxe.code, 'DD');
      expect(f.version!.statut, 'a_verifier');
    });

    test('les codes restent des chaînes (zéros initiaux)', () {
      final lignes = paquet.lignesDuChapitre(1);
      expect(lignes.first.code, '01.01');
      expect(lignes.first.estPosition, isTrue);
      expect(lignes.where((l) => !l.estPosition).first.code, startsWith('0101.'));
    });
  });

  group('Dictionnaire et bibliothèque', () {
    test('28 définitions renvoyant à l’article 1er', () {
      final termes = paquet.termes();
      expect(termes.length, 28);
      expect(termes.every((t) => t.numeroArticle == '1'), isTrue);
    });

    test('41 documents ; les publications protégées n’ont aucun texte', () {
      final docs = paquet.documentsBibliotheque();
      expect(docs.length, 41);
      final proteges = docs.where((d) => d.referenceSeulement).toList();
      expect(proteges.length, 4);
      for (final d in proteges) {
        expect(paquet.pages(d.code), isEmpty);
        expect(d.urlSource, isNotNull);
      }
    });

    test('page de document avec pages voisines', () {
      final pages = paquet.pages('src-accord-evaluation-omc');
      expect(pages, isNotEmpty);
      final p = paquet.page('src-accord-evaluation-omc', pages.first.numero)!;
      expect(p.precedente, isNull);
      expect(p.suivante, pages.length > 1 ? pages[1].numero : isNull);
    });
  });

  group('Améliorations', () {
    test('recherche limitée à un texte', () {
      final partout = paquet.rechercher('douane', filtre: Categorie.textes);
      final statut = paquet.rechercher('douane', texte: 'statut-personnel-douanes-2019');
      expect(statut.articles.total, greaterThan(0));
      expect(statut.articles.total, lessThan(partout.articles.total));
      expect(statut.articles.elements.every((e) => e.article.documentCode == 'statut-personnel-douanes-2019'), isTrue);
      expect(statut.tarif.total + statut.termes.total + statut.pages.total, 0);
      expect(paquet.rechercher('art. 1', texte: 'statut-personnel-douanes-2019').articleDirect!.documentCode,
          'statut-personnel-douanes-2019');
    });

    test('textes récents : documents datés, du plus récent au plus ancien', () {
      final recents = paquet.textesRecents();
      expect(recents.map((d) => d.code).first, 'src-lfi-2026');
      for (var i = 1; i < recents.length; i++) {
        expect(recents[i - 1].date!.compareTo(recents[i].date!), greaterThanOrEqualTo(0));
      }
    });

    test('recherche locale en moins de 500 ms (§15)', () {
      const requetes = [
        'zone frontalière', 'valeur en douane', 'admission temporaire', 'importation', 'riz décortiqué',
        'véhicules automobiles', '0101', '8703.23', 'art. 356 bis', 'transit', 'contrebande', 'déclaration en détail',
      ];
      final mesures = <String, int>{};
      for (final q in requetes) {
        for (final c in [Categorie.tout, Categorie.textes, Categorie.tarif, Categorie.bibliotheque]) {
          final chrono = Stopwatch()..start();
          paquet.rechercher(q, filtre: c);
          chrono.stop();
          mesures['$q (${c.libelle})'] = chrono.elapsedMilliseconds;
        }
      }
      final journal = Directory('journal');
      if (journal.existsSync()) {
        File('journal/performances.txt').writeAsStringSync([
          'Durée de la recherche locale (ms), paquet réel, machine de la CI :',
          for (final e in mesures.entries) '${e.value.toString().padLeft(5)}  ${e.key}',
        ].join('\n'));
      }
      final lente = mesures.entries.reduce((a, b) => a.value >= b.value ? a : b);
      expect(lente.value, lessThan(500), reason: 'recherche la plus lente : ${lente.key}');
    });
  });
}

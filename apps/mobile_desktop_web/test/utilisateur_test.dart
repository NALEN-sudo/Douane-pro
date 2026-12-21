import 'package:douane_guinee_pro/donnees/stockage.dart';
import 'package:douane_guinee_pro/donnees/utilisateur.dart';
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
}

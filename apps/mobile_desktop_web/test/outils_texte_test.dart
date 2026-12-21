import 'package:douane_guinee_pro/outils/texte.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('normaliser', () {
    test('retire accents et capitales sans changer la longueur', () {
      const texte = 'Zone FRONTALIÈRE, œuvre, à l’entrée';
      final n = normaliser(texte);
      expect(n, 'zone frontaliere, ouvre, a l\'entree');
      expect(n.length, texte.length);
    });
  });

  group('termes et requête FTS5', () {
    test('mots vides écartés, accents retirés', () {
      expect(termesRecherche('la zone frontalière'), ['zone', 'frontaliere']);
      expect(termesRecherche("l'importation des marchandises"), ['importation', 'marchandises']);
    });

    test('une saisie faite de mots vides est conservée', () {
      expect(termesRecherche('de la'), ['de', 'la']);
    });

    test('requête sûre : guillemets et préfixes', () {
      expect(requeteFts('zone "frontalière"'), '"zone"* "frontaliere"*');
      expect(requeteFts('   '), isNull);
      expect(requeteFts('AND OR NOT'), '"and"* "or"* "not"*');
    });
  });

  group('occurrences', () {
    test('trouve les débuts de mots, jusqu’à la fin du mot, sans accents', () {
      const texte = 'Les zones frontalières et la frontière.';
      final r = occurrences(texte, ['frontali']);
      expect(r, [(10, 22)]);
      expect(texte.substring(10, 22), 'frontalières');
    });

    test('ignore les occurrences au milieu d’un mot et fusionne', () {
      expect(occurrences('transfrontalier', ['frontalier']), isEmpty);
      expect(occurrences('douane douanier', ['douane', 'douan']), [(0, 6), (7, 15)]);
    });
  });

  group('formats', () {
    test('entiers avec espace fine', () {
      expect(formatEntier(6379), '6\u202F379');
      expect(formatEntier(44653), '44\u202F653');
      expect(formatEntier(530), '530');
      expect(formatEntier(1234567), '1\u202F234\u202F567');
    });

    test('dates ISO en français', () {
      expect(formatDateIso('2015-05-25'), '25 mai 2015');
      expect(formatDateIso('2019-12-01'), '1er décembre 2019');
      expect(formatDateIso('2026-12-21T07:49:04+00:00'), '21 décembre 2026');
      expect(formatDateIso(null), '');
    });

    test('taux décimaux sans nombre à virgule flottante', () {
      expect(formatTauxDecimal('5.0000'), '5\u202F%');
      expect(formatTauxDecimal('0.2500'), '0,25\u202F%');
      expect(formatTauxDecimal('0.5000'), '0,5\u202F%');
      expect(formatTauxDecimal('20'), '20\u202F%');
    });

    test('titres en capitales remis en casse de phrase, les autres inchangés', () {
      expect(titreLisible('DÉFINITIONS'), 'Définitions');
      expect(titreLisible('Principes généraux'), 'Principes généraux');
      expect(titreLisible('PRODUITS DU REGNE VEGETAL'), 'PRODUITS DU REGNE VEGETAL');
      expect(casPhrase('ANIMAUX VIVANTS'), 'Animaux vivants');
    });
  });

  group('saisies', () {
    test('numéro d’article (y compris « bis »)', () {
      expect(normaliserNumeroArticle('356bis'), '356 bis');
      expect(normaliserNumeroArticle('Art. 356 BIS'), '356 bis');
      expect(normaliserNumeroArticle('article 59'), '59');
      expect(normaliserNumeroArticle('aucun'), isNull);
    });

    test('code tarifaire', () {
      expect(chiffresCode('0101.21.00.00'), '0101210000');
      expect(chiffresCode('0101'), '0101');
      expect(chiffresCode('riz'), isNull);
      expect(chiffresCode('1'), isNull);
    });
  });
}

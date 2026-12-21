import 'package:douane_guinee_pro/composants/texte_juridique.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';

void main() {
  group('Lecture du HTML des articles', () {
    test('paragraphes, classes et gras', () {
      final p = analyserHtml(
        '<p>Au sens du présent Code :</p><p><b>1. Analyse de risque : </b>Méthode…</p>'
        '<p class="bl">Le corps des sous-officiers ;</p><p class="it">a) Assignation &amp; régime ;</p>',
      );
      expect(p.length, 4);
      expect(p[0].classe, '');
      expect(p[1].segments, [('1. Analyse de risque : ', true), ('Méthode…', false)]);
      expect(p[2].classe, 'bl');
      expect(p[3].texte, 'a) Assignation & régime ;');
    });

    test('texte sans paragraphe', () {
      expect(analyserHtml('Texte brut').single.texte, 'Texte brut');
    });

    test('tous les articles du paquet se lisent sans perte de texte', () {
      final paquet = paquetReel();
      for (final doc in paquet.documents()) {
        for (final a in paquet.sommaire(doc.code)!.articles) {
          final article = paquet.article(doc.code, a.numero)!;
          final lu = analyserHtml(article.contenuHtml).map((p) => p.texte).join(' ');
          final mots = RegExp(r'\w+', unicode: true);
          expect(
            mots.allMatches(lu).length,
            mots.allMatches(article.contenuTexte).length,
            reason: '${doc.code} ${a.numero}',
          );
        }
      }
    });
  });

  group('Renvois cliquables (non-régression V1)', () {
    test('repère « article » et « articles … et … »', () {
      const texte = 'conformément aux articles 30 et 46 du présent Code, et à l\'article 139-5.';
      final liens = reperesRenvois(texte, {'30': '30', '46': '46', '139-5': '139'});
      expect([for (final (d, f, n) in liens) (texte.substring(d, f), n)], [('30', '30'), ('46', '46'), ('139-5', '139')]);
    });

    test('ne lie que les renvois connus', () {
      expect(reperesRenvois('voir l\'article 5 de la loi', {'30': '30'}), isEmpty);
      expect(reperesRenvois('article 30', const {}), isEmpty);
    });
  });
}

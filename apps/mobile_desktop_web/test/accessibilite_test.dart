// Accessibilité (§7.2, T-05) : cibles tactiles d'au moins 48 points, éléments
// actifs nommés pour les lecteurs d'écran, contraste du texte (WCAG AA), sur
// les écrans principaux, en mode clair et en mode sombre.
import 'package:douane_guinee_pro/donnees/stockage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'aide.dart';

void main() {
  const ecrans = {
    'tableau de bord': '/',
    'textes': '/textes',
    'sommaire du Code': '/textes/code-douanes-2015',
    'article 59': '/textes/code-douanes-2015/articles/59',
    'article 10 (renvois)': '/textes/code-douanes-2015/articles/10',
    'tarif': '/tarif',
    'chapitre 10': '/tarif/chapitres/10',
    'fiche marchandise': '/tarif/codes/0101.21.00.00',
    'dictionnaire': '/textes/dictionnaire',
    'document de la bibliothèque': '/textes/bibliotheque/src-arrete-517-2020-regimes',
    'recherche': '/recherche?q=riz',
    'favoris': '/favoris',
    'réglages': '/reglages',
    'inscription': '/inscription',
    'à propos (auteur et droits)': '/reglages/a-propos',
    'calculateur': '/calculateur?code=1902.11.00.00',
    'fiche 1902.11 (taux datés)': '/tarif/codes/1902.11.00.00',
  };

  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    for (final MapEntry(key: nom, value: emplacement) in ecrans.entries) {
      testWidgets('accessibilité, ${theme == ThemeMode.dark ? 'sombre' : 'clair'} : $nom', (tester) async {
        final semantique = tester.ensureSemantics();
        final base = await monterApplication(
          tester,
          emplacement: emplacement,
          reglages: Reglages(presentationVue: true, theme: theme),
        );
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await demonter(tester, base);
        semantique.dispose();
      });
    }
  }
}

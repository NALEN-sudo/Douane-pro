// Auteur, droits et identité guinéenne : drapeau, mention « © 2026 NALEN KEITA »,
// contact, signature des textes exportés.
import 'package:douane_guinee_pro/calcul/decimal.dart';
import 'package:douane_guinee_pro/calcul/moteur.dart';
import 'package:douane_guinee_pro/calcul/referentiel.dart';
import 'package:douane_guinee_pro/composants/filet_national.dart';
import 'package:douane_guinee_pro/composants/marque.dart';
import 'package:douane_guinee_pro/ecrans/calculateur.dart';
import 'package:douane_guinee_pro/outils/application.dart';
import 'package:douane_guinee_pro/theme/couleurs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'aide.dart';

Finder listePrincipale() =>
    find.byWidgetPredicate((w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical).first;

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  test('mention des droits et contact', () {
    expect(mentionDroits, '© 2026 NALEN KEITA. Tous droits réservés.');
    expect(telephoneAuteur, '+224 622 26 02 00');
    expect(lienTelephoneAuteur.toString(), 'tel:+224622260200');
    expect(signatureApplication, 'Douane Guinée Pro — © 2026 NALEN KEITA');
  });

  testWidgets('drapeau de la Guinée : rouge, jaune, vert, proportions 3:2', (tester) async {
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: DrapeauGuinee(largeur: 36)),
    ));
    expect(tester.getSize(find.byType(DrapeauGuinee)), const Size(36, 24));
    final bandes = tester.widgetList<ColoredBox>(
      find.descendant(of: find.byType(DrapeauGuinee), matching: find.byType(ColoredBox)),
    );
    expect([for (final b in bandes) b.color], [Couleurs.drapeauRouge, Couleurs.drapeauJaune, Couleurs.drapeauVert]);
  });

  testWidgets('filet national visible : trois bandes de la hauteur demandée', (tester) async {
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Align(alignment: Alignment.topCenter, child: SizedBox(width: 300, child: FiletNational(hauteur: 5))),
    ));
    final bandes = find.descendant(of: find.byType(FiletNational), matching: find.byType(ColoredBox));
    expect(bandes, findsNWidgets(3));
    for (final b in bandes.evaluate()) {
      expect(tester.getSize(find.byWidget(b.widget)), const Size(100, 5));
    }
  });

  testWidgets('tableau de bord : drapeau dans l\'en-tête, droits et contact en pied de page', (tester) async {
    final base = await monterApplication(tester);
    expect(find.byType(DrapeauGuinee), findsWidgets);
    expect(find.text('Guinée'), findsOneWidget);
    await tester.scrollUntilVisible(find.text(telephoneAuteur), 400, scrollable: listePrincipale());
    await tester.pumpAndSettle();
    expect(find.text(mentionDroits), findsOneWidget);
    expect(find.text('Conception et réalisation : $auteurApplication'), findsOneWidget);
    expect(find.byTooltip('Appeler $auteurApplication'), findsOneWidget);
    await demonter(tester, base);
  });

  testWidgets('réglages et à propos : droits, auteur, contact', (tester) async {
    final base = await monterApplication(tester, emplacement: '/reglages');
    await tester.scrollUntilVisible(find.text('Contacter l\'auteur'), 300, scrollable: listePrincipale());
    await tester.pumpAndSettle();
    expect(find.text(mentionDroits), findsOneWidget);
    expect(find.text(telephoneAuteur), findsOneWidget);
    await demonter(tester, base);

    final base2 = await monterApplication(tester, emplacement: '/reglages/a-propos');
    expect(find.text('Version $versionApplication · $mentionCopyright'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Auteur et droits'), 300, scrollable: listePrincipale());
    await tester.pumpAndSettle();
    expect(find.textContaining('Conception, réalisation et droits sur l\'application'), findsOneWidget);
    await demonter(tester, base2);
  });

  test('textes exportés du calculateur signés', () {
    final ref = ReferentielMemoire(
      version: 'démonstration',
      lignes: const [LigneFiscale(code: '0000.00.00.01', libelle: 'Démonstration', valeurs: {'DD': '10'})],
      regles: [
        RegleFiscale(
          code: 'DEMO-DD',
          sigle: 'DD',
          libelle: 'Droit de douane',
          sens: 'entree',
          type: 'ad_valorem',
          tauxSource: 'tarif',
          assiette: 'valeur_douane',
          ordre: 10,
          priorite: 10,
          statut: 'valide',
          source: 'DÉMONSTRATION',
          taux: Decimal.zero,
        ),
      ],
      regimes: const [
        RegimeFiscal(regime: '4000', codeAdditionnel: '000', libelle: 'Droit commun', nature: 'droit_commun'),
      ],
    );
    final r = calculer({
      'date': '2026-12-21',
      'articles': [
        {'code': '0000000001', 'fob': '1000'},
      ],
    }, ref);
    expect(resultatEnCsv(r), contains('$signatureApplication (application non officielle)'));
    expect(resultatEnTexte(r).trim().split('\n').last, signatureApplication);
  });
}

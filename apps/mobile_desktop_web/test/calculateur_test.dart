// Calculateur (module 09) dans l'application : saisie, résultat détaillé,
// enregistrement, réouverture et recalcul d'une simulation.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'aide.dart';

Future<void> toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

Finder champ(String libelle) => find.widgetWithText(TextField, libelle);

Future<void> saisir(WidgetTester tester, String libelle, String valeur) async {
  await tester.ensureVisible(champ(libelle).first);
  await tester.pumpAndSettle();
  await tester.enterText(champ(libelle).first, valeur);
  await tester.pumpAndSettle();
}

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;
  final disponible = paquetReel().fiscaliteDisponible;
  // paquet sans référentiel fiscal (schéma < 4) : tests ignorés
  final sauter = !disponible;

  testWidgets('calcul d\'un article au droit commun', (tester) async {
    final base = await monterApplication(tester, emplacement: '/calculateur');
    expect(find.textContaining('Estimation, pas une liquidation officielle'), findsOneWidget);
    await saisir(tester, 'Code tarifaire (10 chiffres)', '1902110000');
    expect(find.textContaining('1902.11.00.00 — '), findsOneWidget);
    await saisir(tester, 'Valeur FOB', '100 000 000');
    await saisir(tester, 'Fret', '5000000');
    await toucher(tester, find.widgetWithText(FilledButton, 'Calculer'));
    // droit de douane de 35 % (note circulaire 2024), TVA sur la valeur en douane + droits, redevance informatique
    expect(find.text('Calcul complet'), findsOneWidget);
    expect(find.text('36\u202F750\u202F000 GNF'), findsOneWidget);
    expect(find.text('26\u202F034\u202F750 GNF'), findsOneWidget);
    expect(find.text('100\u202F000 GNF'), findsWidgets);
    expect(find.text('65\u202F772\u202F250 GNF'), findsOneWidget);
    expect(find.text('Estimation non validée : règles « À vérifier ».'), findsOneWidget);
    // détail d'une ligne : source et interprétation
    await toucher(tester, find.text('Taxe sur la valeur ajoutée'));
    expect(find.text('Interprétation retenue'), findsOneWidget);
    expect(find.textContaining('Retenu : valeur en douane + tous les droits et taxes'), findsOneWidget);
    expect(find.textContaining('colonne TVA'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await demonter(tester, base);
  }, skip: sauter);

  testWidgets('code inconnu : calcul impossible', (tester) async {
    final base = await monterApplication(tester, emplacement: '/calculateur');
    await saisir(tester, 'Code tarifaire (10 chiffres)', '9999999999');
    expect(find.text('Code inconnu du tarif'), findsOneWidget);
    await saisir(tester, 'Valeur FOB', '1000');
    await toucher(tester, find.widgetWithText(FilledButton, 'Calculer'));
    expect(find.text('Calcul impossible'), findsOneWidget);
    expect(find.text('Code tarifaire inconnu du tarif'), findsOneWidget);
    await demonter(tester, base);
  }, skip: sauter);

  testWidgets('depuis la fiche marchandise : taux datés et calculateur prérempli', (tester) async {
    final base = await monterApplication(tester, emplacement: '/tarif/codes/1902.11.00.00');
    await tester.scrollUntilVisible(find.text('Taux selon les textes datés'), 300,
        scrollable: find.byWidgetPredicate((w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical).first);
    expect(find.text('À partir du 1er janvier 2024'), findsOneWidget);
    expect(find.text('35%'), findsOneWidget);
    await toucher(tester, find.text('Estimer les droits et taxes'));
    expect(find.textContaining('1902.11.00.00 — '), findsOneWidget);
    await demonter(tester, base);
  }, skip: sauter);

  testWidgets('simulation enregistrée, rouverte et recalculée', (tester) async {
    final base = await monterApplication(tester, emplacement: '/calculateur?code=0101.21.00.00');
    await saisir(tester, 'Valeur FOB', '999999');
    await toucher(tester, find.widgetWithText(FilledButton, 'Calculer'));
    expect(find.text('177\u202F496 GNF'), findsOneWidget); // arrondis au franc inférieur, + 100 000 de RI
    await toucher(tester, find.byTooltip('Enregistrer la simulation'));
    expect(find.byTooltip('Simulation enregistrée'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    await toucher(tester, find.text('Favoris').last);
    await toucher(tester, find.text('Simulations'));
    expect(find.text('0101.21.00.00'), findsOneWidget);
    await toucher(tester, find.text('0101.21.00.00'));
    expect(find.textContaining('Simulation enregistrée le'), findsOneWidget);
    expect(find.text('177\u202F496 GNF'), findsOneWidget);
    await toucher(tester, find.widgetWithText(FilledButton, 'Recalculer'));
    expect(find.text('177\u202F496 GNF'), findsOneWidget);
    await demonter(tester, base);
  }, skip: sauter);
}

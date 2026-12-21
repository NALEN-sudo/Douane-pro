import 'package:douane_guinee_pro/donnees/stockage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'aide.dart';

void main() {
  testWidgets('tableau de bord : recherche, accès aux modules, données', (tester) async {
    final base = await monterApplication(tester);
    expect(find.text('Douane Guinée Pro'), findsOneWidget);
    expect(find.text('Consulter'), findsOneWidget);
    expect(find.text('Code des douanes'), findsOneWidget);
    expect(find.text('Statut du personnel'), findsOneWidget);
    expect(find.text('Tarif SH 2022'), findsOneWidget);
    expect(find.textContaining('6\u202F379 lignes tarifaires'), findsOneWidget);
    expect(find.text('Dictionnaire'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    await demonter(tester, base);
  });

  testWidgets('article : texte, provenance, favori et historique (non-régression V1)', (tester) async {
    final base = await monterApplication(tester, emplacement: '/textes/code-douanes-2015/articles/1');
    expect(find.text('Article 1er'), findsWidgets);
    expect(find.textContaining('Analyse de risque', findRichText: true), findsWidgets);
    await tester.scrollUntilVisible(find.text('Provenance'), 300);
    expect(find.text('Provenance'), findsOneWidget);
    expect(find.textContaining('code-des-douanes-guinee-2015.pdf, pages 4 à 7'), findsOneWidget);

    await tester.tap(find.byTooltip('Ajouter aux favoris'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Retirer des favoris'), findsOneWidget);

    await tester.tap(find.text('Favoris').last);
    await tester.pumpAndSettle();
    expect(find.text('Article 1er'), findsOneWidget);
    await tester.tap(find.text('Historique'));
    await tester.pumpAndSettle();
    expect(find.text('Article 1er'), findsOneWidget);
    await demonter(tester, base);
  });

  testWidgets('article 59 : statut « À vérifier » et note de vérification', (tester) async {
    final base = await monterApplication(tester, emplacement: '/textes/code-douanes-2015/articles/59');
    expect(find.text('À vérifier'), findsWidgets);
    expect(find.textContaining('loi de finances 2017'), findsWidgets);
    await demonter(tester, base);
  });

  testWidgets('sommaire : accès par numéro « 356bis » (non-régression V1)', (tester) async {
    final base = await monterApplication(tester, emplacement: '/textes/code-douanes-2015');
    expect(find.text('TITRE PREMIER — Principes généraux'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '356bis');
    await tester.tap(find.text('Ouvrir'));
    await tester.pumpAndSettle();
    expect(find.text('Article 356 bis'), findsWidgets);
    await demonter(tester, base);
  });

  testWidgets('recherche globale avec surlignage (non-régression V1)', (tester) async {
    final base = await monterApplication(tester, emplacement: '/recherche?q=riz%20d%C3%A9cortiqu%C3%A9');
    expect(find.text('1006.20.00.00'), findsOneWidget);
    // Sur un écran étroit, la pastille est hors champ : la liste défile.
    final pastille = find.widgetWithText(ChoiceChip, 'Dictionnaire');
    await tester.ensureVisible(pastille);
    await tester.pumpAndSettle();
    await tester.tap(pastille);
    await tester.pumpAndSettle();
    expect(find.textContaining('Aucun résultat'), findsOneWidget);
    await demonter(tester, base);
  });

  testWidgets('fiche marchandise : valeurs imprimées, exonération, statut', (tester) async {
    final base = await monterApplication(tester, emplacement: '/tarif/codes/0101.21.00.00');
    expect(find.text('Reproducteurs de race pure'), findsOneWidget);
    expect(find.text('5\u202F%'), findsOneWidget);
    expect(find.text('Exonéré'), findsWidgets);
    expect(find.text('À vérifier'), findsWidgets);
    await demonter(tester, base);
  });

  testWidgets('bibliothèque : publication protégée sans texte', (tester) async {
    final base = await monterApplication(tester, emplacement: '/textes/bibliotheque/src-mainlevee');
    expect(find.text('Texte non reproduit'), findsOneWidget);
    await demonter(tester, base);
  });

  testWidgets('grand écran : rail de navigation et monogramme', (tester) async {
    final base = await monterApplication(tester, taille: const Size(1400, 900));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Application non officielle'), findsOneWidget);
    await demonter(tester, base);
  });

  testWidgets('premier lancement : présentation', (tester) async {
    final base = await monterApplication(tester, reglages: const Reglages());
    expect(find.text('Les textes douaniers, à portée de main'), findsOneWidget);
    expect(find.text('Passer'), findsOneWidget);
    await demonter(tester, base);
  });

  testWidgets('mode sombre et taille du texte (non-régression V1)', (tester) async {
    final base = await monterApplication(
      tester,
      reglages: const Reglages(presentationVue: true, theme: ThemeMode.dark, echelleTexte: 1.3),
    );
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
    final contexte = tester.element(find.text('Consulter'));
    expect(Theme.of(contexte).brightness, Brightness.dark);
    expect(MediaQuery.textScalerOf(contexte).scale(10), closeTo(13, 0.001));
    await demonter(tester, base);
  });
}

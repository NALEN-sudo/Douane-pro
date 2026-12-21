// Parcours d'utilisation : chaque test enchaîne des gestes réels (toucher,
// saisie, défilement, clavier) sur l'application alimentée par le paquet réel.
import 'package:douane_guinee_pro/donnees/stockage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'aide.dart';

Future<void> toucher(WidgetTester tester, Finder cible) async {
  await tester.ensureVisible(cible);
  await tester.pumpAndSettle();
  await tester.tap(cible);
  await tester.pumpAndSettle();
}

/// Liste verticale principale de l'écran (les champs de saisie ont aussi leur
/// propre zone de défilement, horizontale).
Finder listePrincipale() =>
    find.byWidgetPredicate((w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical).first;

/// Laisse disparaître le message éphémère (2 s), qui recouvre le bas de l'écran.
Future<void> attendreFinDuMessage(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

/// Presse-papiers simulé : renvoie une fonction qui lit le dernier texte copié.
String? Function() simulerPressePapiers(WidgetTester tester) {
  String? copie;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (appel) async {
    if (appel.method == 'Clipboard.setData') {
      copie = (appel.arguments as Map)['text'] as String?;
    }
    return null;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
  return () => copie;
}

void main() {
  // Un toucher qui n'atteint pas sa cible fait échouer le test.
  WidgetController.hitTestWarningShouldBeFatal = true;

  testWidgets('présentation : trois pages, puis le tableau de bord', (tester) async {
    final base = await monterApplication(tester, reglages: const Reglages());
    await toucher(tester, find.text('Suivant'));
    expect(find.text('Tout fonctionne sans connexion'), findsOneWidget);
    await toucher(tester, find.text('Suivant'));
    expect(find.text('Une application non officielle'), findsOneWidget);
    await toucher(tester, find.text('Commencer'));
    expect(find.text('Consulter'), findsOneWidget);
    await demonter(tester, base);
  });

  testWidgets('tableau de bord : textes récents de la bibliothèque', (tester) async {
    final base = await monterApplication(tester);
    await tester.scrollUntilVisible(find.text('Textes récents'), 300, scrollable: listePrincipale());
    expect(find.textContaining('Loi L/2026/010/CNT'), findsOneWidget);
    await toucher(tester, find.textContaining('Loi L/2026/010/CNT'));
    expect(find.text('Lois'), findsWidgets);
    await demonter(tester, base);
  });

  testWidgets('sommaire : dépliage jusqu\'à l\'article 1er', (tester) async {
    final base = await monterApplication(tester, emplacement: '/textes/code-douanes-2015');
    await toucher(tester, find.text('TITRE PREMIER — Principes généraux'));
    await toucher(tester, find.text('CHAPITRE PREMIER — Définitions'));
    await toucher(tester, find.text('Article 1er'));
    expect(find.text('Provenance'), findsOneWidget);
    await demonter(tester, base);
  });

  testWidgets('recherche dans un texte, puis recherches récentes', (tester) async {
    final base = await monterApplication(tester, emplacement: '/textes/code-douanes-2015');
    await toucher(tester, find.text('Rechercher dans ce texte'));
    expect(find.text('Dans : Code des douanes'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zone frontalière');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Article 1er · Code des douanes'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Tarif'), findsNothing);

    await toucher(tester, find.byTooltip('Effacer'));
    expect(find.text('Recherches récentes'), findsOneWidget);
    await toucher(tester, find.text('zone frontalière'));
    expect(find.text('Article 1er · Code des douanes'), findsOneWidget);

    await toucher(tester, find.byTooltip('Chercher partout'));
    expect(find.widgetWithText(ChoiceChip, 'Tarif'), findsOneWidget);
    await demonter(tester, base);
  });

  testWidgets('article : renvoi, article suivant, copie avec la source', (tester) async {
    final copie = simulerPressePapiers(tester);
    final base = await monterApplication(tester, emplacement: '/textes/code-douanes-2015/articles/10');
    await toucher(tester, find.byTooltip('Copier le texte'));
    expect(copie(), contains('Article 10'));
    expect(copie(), contains('Source : Loi L/2015/007/1'));
    expect(copie(), contains('Application non officielle'));

    await attendreFinDuMessage(tester);

    await toucher(tester, find.widgetWithText(ActionChip, 'Article 30'));
    // sur l'article 30 : boutons vers les articles 29 et 31
    expect(find.widgetWithText(OutlinedButton, 'Article 31'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, 'Article 30'), findsNothing);
    await toucher(tester, find.widgetWithText(OutlinedButton, 'Article 31'));
    // sur l'article 31 : boutons vers les articles 30 et 32
    expect(find.widgetWithText(OutlinedButton, 'Article 32'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Article 30'), findsOneWidget);
    await demonter(tester, base);
  });

  testWidgets(
    'article 59 : historique des versions (paquet au schéma 3)',
    (tester) async {
      final base = await monterApplication(tester, emplacement: '/textes/code-douanes-2015/articles/59');
      await toucher(tester, find.text('Historique des versions (2)'));
      expect(find.text('Texte d\'origine (Loi L/2015/007/1)'), findsOneWidget);
      expect(find.text('Version affichée'), findsOneWidget);
      expect(find.textContaining('code-des-douanes-guinee-2015.pdf'), findsWidgets);
      await demonter(tester, base);
    },
    skip: paquetReel().schema < 3,
  );

  testWidgets('tarif : recherche par code jusqu\'à la fiche', (tester) async {
    final base = await monterApplication(tester, emplacement: '/tarif');
    await tester.enterText(find.byType(TextField), '0101.21.00.00');
    await toucher(tester, find.text('Chercher'));
    expect(find.text('Reproducteurs de race pure'), findsOneWidget);
    await toucher(tester, find.text('Chapitre 01 — Animaux vivants'));
    expect(find.text('Chapitre 01'), findsOneWidget);
    await demonter(tester, base);
  });

  testWidgets('notes : ajout sur une fiche, liste et export', (tester) async {
    final copie = simulerPressePapiers(tester);
    final base = await monterApplication(tester, emplacement: '/tarif/codes/0101.21.00.00');
    await toucher(tester, find.widgetWithText(TextButton, 'Ajouter'));
    await tester.enterText(find.byType(TextField).last, 'Taux à confirmer avec la LFI 2026');
    await toucher(tester, find.text('Enregistrer'));
    expect(find.text('Taux à confirmer avec la LFI 2026'), findsOneWidget);

    await toucher(tester, find.text('Favoris').last);
    await toucher(tester, find.text('Notes'));
    expect(find.text('Taux à confirmer avec la LFI 2026'), findsOneWidget);
    await toucher(tester, find.text('Copier toutes les notes'));
    expect(copie(), contains('0101.21.00.00 — Reproducteurs de race pure'));
    expect(copie(), contains('Taux à confirmer avec la LFI 2026'));
    await demonter(tester, base);
  });

  testWidgets('historique : effacement après confirmation', (tester) async {
    final base = await monterApplication(tester, emplacement: '/textes/code-douanes-2015/articles/1');
    await toucher(tester, find.text('Favoris').last);
    await toucher(tester, find.text('Historique'));
    expect(find.text('Article 1er'), findsWidgets);
    await toucher(tester, find.text('Effacer l\'historique'));
    await toucher(tester, find.widgetWithText(FilledButton, 'Effacer l\'historique'));
    expect(find.text('Historique vide'), findsOneWidget);
    await demonter(tester, base);
  });

  testWidgets('dictionnaire : filtre', (tester) async {
    final base = await monterApplication(tester, emplacement: '/textes/dictionnaire');
    await tester.enterText(find.byType(TextField), 'risque');
    await tester.pumpAndSettle();
    expect(find.text('Analyse de risque'), findsOneWidget);
    expect(find.text('Gestion du risque'), findsOneWidget);
    expect(find.text('Bureau de douane'), findsNothing);
    await demonter(tester, base);
  });

  testWidgets('bibliothèque : filtre', (tester) async {
    final base = await monterApplication(tester, emplacement: '/textes');
    await tester.enterText(find.byType(TextField), 'circulaire');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Notes circulaires'), 300, scrollable: listePrincipale());
    expect(find.text('Notes circulaires'), findsOneWidget);
    expect(find.text('Arrêtés'), findsNothing);
    await demonter(tester, base);
  });

  testWidgets('bibliothèque : lecture page par page', (tester) async {
    final pages = paquetReel().pages('src-accord-evaluation-omc');
    final base = await monterApplication(
      tester,
      emplacement: '/textes/bibliotheque/src-accord-evaluation-omc/pages/${pages[0].numero}',
    );
    expect(find.text('Page ${pages[0].numero}'), findsOneWidget);
    await toucher(tester, find.widgetWithText(OutlinedButton, 'Page ${pages[1].numero}'));
    expect(find.text('Page ${pages[1].numero}'), findsWidgets);
    await demonter(tester, base);
  });

  testWidgets('réglages : thème sombre et taille du texte', (tester) async {
    final base = await monterApplication(tester, emplacement: '/reglages');
    await toucher(tester, find.text('Sombre'));
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode, ThemeMode.dark);

    expect(find.text('100 %'), findsOneWidget);
    await tester.drag(find.byType(Slider), const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(find.text('100 %'), findsNothing);
    await toucher(tester, find.text('Taille normale'));
    expect(find.text('100 %'), findsOneWidget);
    await demonter(tester, base);
  });

  testWidgets('ordinateur : Ctrl+K ouvre la recherche', (tester) async {
    final base = await monterApplication(tester, taille: const Size(1400, 900));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.text('Que cherchez-vous ?'), findsOneWidget);
    await demonter(tester, base);
  });
}

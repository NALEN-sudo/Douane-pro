// Inscription facultative au premier lancement : e-mail ou « Plus tard »,
// envoi au formulaire Google (simulé ici), reprise hors connexion, réglages.
import 'package:douane_guinee_pro/donnees/inscription.dart';
import 'package:douane_guinee_pro/donnees/stockage.dart';
import 'package:douane_guinee_pro/etat/fournisseurs.dart';
import 'package:douane_guinee_pro/outils/application.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'aide.dart';

const formulaireEssai = FormulaireInscription(
  idFormulaire: 'formulaire-essai',
  champEmail: 'entry.1',
  champInstallation: 'entry.2',
  champVersion: 'entry.3',
  champPlateforme: 'entry.4',
);

/// Envoi simulé : garde les champs reçus ; [reussite] simule la connexion.
class EnvoiSimule {
  final appels = <Map<String, String>>[];
  final adresses = <Uri>[];
  var reussite = true;

  Future<bool> call(Uri adresse, Map<String, String> champs) async {
    adresses.add(adresse);
    appels.add(champs);
    return reussite;
  }
}

Finder champEmail() => find.widgetWithText(TextField, 'Adresse e-mail');

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  test('adresses acceptées et refusées', () {
    expect(normaliserEmail('  Nalen.Keita@Exemple.GN '), 'nalen.keita@exemple.gn');
    expect(normaliserEmail('a@b.co'), 'a@b.co');
    for (final mauvaise in ['', 'nalen', 'nalen@', '@exemple.gn', 'nalen@exemple', 'na len@exemple.gn', 'a@b.c']) {
      expect(normaliserEmail(mauvaise), isNull, reason: mauvaise);
    }
  });

  test('réglages : inscription à proposer tant qu\'aucun choix n\'est enregistré', () {
    expect(Reglages.depuisCarte(const {}).inscriptionAProposer, isTrue);
    expect(Reglages.depuisCarte(const {'inscription_choix': 'plus_tard'}).inscriptionAProposer, isFalse);
    expect(const Reglages().inscriptionAProposer, isFalse);
  });

  group('service', () {
    test('envoi de l\'adresse, de l\'identifiant, de la version et du système, une seule fois', () async {
      final base = baseEnMemoire();
      addTearDown(base.close);
      final envoi = EnvoiSimule();
      final service = ServiceInscription(base: base, formulaire: formulaireEssai, envoyer: envoi.call);

      expect(await service.envoyerSiNecessaire(), isFalse, reason: 'écran pas encore passé');
      expect(envoi.appels, isEmpty);

      await service.memoriser(email: 'nalen@exemple.gn');
      expect(await service.envoyerSiNecessaire(), isTrue);
      expect(envoi.adresses.single.toString(), 'https://docs.google.com/forms/d/e/formulaire-essai/formResponse');
      final champs = envoi.appels.single;
      expect(champs['entry.1'], 'nalen@exemple.gn');
      expect(champs['entry.2'], matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(champs['entry.3'], versionApplication);
      expect(champs['entry.4'], isNotEmpty);
      expect((await service.etat()).envoyee, isTrue);

      expect(await service.envoyerSiNecessaire(), isTrue);
      expect(envoi.appels, hasLength(1), reason: 'déjà envoyée');
      expect(await service.identifiant(), champs['entry.2'], reason: 'identifiant stable');
    });

    test('« Plus tard » : installation comptée sans adresse ; hors connexion, envoi repris', () async {
      final base = baseEnMemoire();
      addTearDown(base.close);
      final envoi = EnvoiSimule()..reussite = false;
      final service = ServiceInscription(base: base, formulaire: formulaireEssai, envoyer: envoi.call);

      await service.memoriser();
      expect(await service.envoyerSiNecessaire(), isFalse);
      expect((await service.etat()).envoyee, isFalse);
      envoi.reussite = true;
      expect(await service.envoyerSiNecessaire(), isTrue);
      expect(envoi.appels, hasLength(2));
      expect(envoi.appels.last['entry.1'], '');
      expect((await service.etat()).choix, 'plus_tard');
    });

    test('formulaire non configuré : rien n\'est envoyé', () async {
      final base = baseEnMemoire();
      addTearDown(base.close);
      final envoi = EnvoiSimule();
      const vide = FormulaireInscription(
        idFormulaire: '',
        champEmail: '',
        champInstallation: '',
        champVersion: '',
        champPlateforme: '',
      );
      final service = ServiceInscription(base: base, formulaire: vide, envoyer: envoi.call);
      await service.memoriser(email: 'nalen@exemple.gn');
      expect(vide.configure, isFalse);
      expect(await service.envoyerSiNecessaire(), isFalse);
      expect(envoi.appels, isEmpty);
    });

    test('formulaire du projet configuré', () {
      expect(formulaireInscription.configure, isTrue);
      expect(
        formulaireInscription.adresseEnvoi.toString(),
        'https://docs.google.com/forms/d/e/1FAIpQLSe3v866X4u8QT3obZa2QbloAP1SAmWJFFEC0-fJnbKdkwW3JQ/formResponse',
      );
      for (final champ in [
        formulaireInscription.champEmail,
        formulaireInscription.champInstallation,
        formulaireInscription.champVersion,
        formulaireInscription.champPlateforme,
      ]) {
        expect(champ, matches(RegExp(r'^entry\.\d+$')));
      }
    });
  });

  group('écran', () {
    late EnvoiSimule envoi;
    setUp(() => envoi = EnvoiSimule());

    List<dynamic> substitutions() => [
          formulaireInscriptionProvider.overrideWithValue(formulaireEssai),
          envoiFormulaireProvider.overrideWithValue(envoi.call),
        ];

    testWidgets('premier lancement : adresse refusée puis validée, arrivée au tableau de bord', (tester) async {
      final base = await monterApplication(
        tester,
        reglages: const Reglages(presentationVue: true, inscriptionAProposer: true),
        substitutions: substitutions(),
      );
      expect(find.text('Bienvenue sur $nomApplication'), findsOneWidget);

      await tester.enterText(champEmail(), 'nalen@exemple');
      await tester.tap(find.widgetWithText(FilledButton, 'Valider'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Adresse e-mail invalide'), findsOneWidget);
      expect(envoi.appels, isEmpty);

      await tester.enterText(champEmail(), 'Nalen@Exemple.gn');
      await tester.tap(find.widgetWithText(FilledButton, 'Valider'));
      await tester.pumpAndSettle();
      expect(find.text('Consulter'), findsOneWidget);
      expect(find.text('Merci ! Votre inscription est enregistrée.'), findsOneWidget);
      expect(envoi.appels.single['entry.1'], 'nalen@exemple.gn');
      expect((await base.lireReglages())['inscription_choix'], 'email');
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await demonter(tester, base);
    });

    testWidgets('« Plus tard » : tableau de bord, installation comptée sans adresse', (tester) async {
      final base = await monterApplication(
        tester,
        reglages: const Reglages(presentationVue: true, inscriptionAProposer: true),
        substitutions: substitutions(),
      );
      await tester.tap(find.widgetWithText(TextButton, 'Plus tard'));
      await tester.pumpAndSettle();
      expect(find.text('Consulter'), findsOneWidget);
      expect(envoi.appels.single['entry.1'], '');
      await demonter(tester, base);
    });

    testWidgets('fin de la présentation : l\'inscription est proposée', (tester) async {
      final base = await monterApplication(
        tester,
        reglages: const Reglages(inscriptionAProposer: true),
        substitutions: substitutions(),
      );
      await tester.tap(find.text('Passer'));
      await tester.pumpAndSettle();
      expect(find.text('Bienvenue sur $nomApplication'), findsOneWidget);
      await demonter(tester, base);
    });

    testWidgets('réglages : état de l\'inscription, « Annuler » ne change rien', (tester) async {
      final base = await monterApplication(tester, emplacement: '/reglages', substitutions: substitutions());
      await tester.scrollUntilVisible(find.text('Mon inscription'), 300,
          scrollable: find.byWidgetPredicate((w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical).first);
      await tester.pumpAndSettle();
      expect(find.text('Aucune adresse : appuyez pour vous inscrire'), findsOneWidget);

      await tester.tap(find.text('Mon inscription'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Annuler'));
      await tester.pumpAndSettle();
      expect(envoi.appels, isEmpty);
      expect((await base.lireReglages())['inscription_choix'], isNull);

      await tester.tap(find.text('Mon inscription'));
      await tester.pumpAndSettle();
      await tester.enterText(champEmail(), 'nalen@exemple.gn');
      await tester.tap(find.widgetWithText(FilledButton, 'Valider'));
      await tester.pumpAndSettle();
      expect(find.text('nalen@exemple.gn · envoyée'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await demonter(tester, base);
    });

    testWidgets('formulaire non configuré : pas d\'écran d\'inscription au lancement', (tester) async {
      final base = await monterApplication(
        tester,
        reglages: const Reglages(presentationVue: true, inscriptionAProposer: true),
        substitutions: [
          formulaireInscriptionProvider.overrideWithValue(const FormulaireInscription(
            idFormulaire: '',
            champEmail: '',
            champInstallation: '',
            champVersion: '',
            champPlateforme: '',
          )),
        ],
      );
      expect(find.text('Consulter'), findsOneWidget);
      await demonter(tester, base);
    });
  });
}

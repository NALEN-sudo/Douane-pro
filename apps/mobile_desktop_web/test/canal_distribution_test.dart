// Canal de distribution : la version Google Play ne propose aucune mise à jour
// hors de Google Play (règle du magasin) ; la politique de confidentialité est
// accessible depuis les réglages et l'écran d'inscription.
import 'dart:convert';

import 'package:douane_guinee_pro/donnees/inscription.dart';
import 'package:douane_guinee_pro/donnees/mise_a_jour.dart';
import 'package:douane_guinee_pro/donnees/stockage.dart';
import 'package:douane_guinee_pro/etat/fournisseurs.dart';
import 'package:douane_guinee_pro/outils/application.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'aide.dart';

/// Serveur simulé qui annonce toujours une version plus récente.
ServiceMiseAJour servicePlusRecent() => ServiceMiseAJour(
      client: MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(jsonEncode({'version': '99.0.0', 'build': 999, 'notes': 'Version d\'essai', 'apk': {}})),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
      versionActuelle: '0.9.1',
    );

Finder defilementVertical() =>
    find.byWidgetPredicate((w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical).first;

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  test('canal par défaut : GitHub ; adresses de Google Play et de la politique de confidentialité', () {
    expect(canalCompilation, 'github');
    expect(lienGooglePlay, 'https://play.google.com/store/apps/details?id=com.douaneguineepro.app');
    expect(
      lienPolitiqueConfidentialite,
      'https://github.com/NALEN-sudo/Douane-pro/blob/main/POLITIQUE_CONFIDENTIALITE.md',
    );
  });

  test('version Google Play : aucune mise à jour proposée hors de Google Play', () async {
    Future<VersionPubliee?> verifier(String canal) {
      final conteneur = ProviderContainer(
        overrides: [
          canalDistributionProvider.overrideWithValue(canal),
          verificationAutomatiqueProvider.overrideWithValue(true),
          serviceMiseAJourProvider.overrideWithValue(servicePlusRecent()),
        ],
      );
      addTearDown(conteneur.dispose);
      return conteneur.read(miseAJourDisponibleProvider.future);
    }

    expect(await verifier('play'), isNull);
    expect((await verifier('github'))!.version, '99.0.0');
  });

  testWidgets('réglages de la version Google Play : mises à jour par Google Play, confidentialité', (tester) async {
    final base = await monterApplication(
      tester,
      emplacement: '/reglages',
      substitutions: [canalDistributionProvider.overrideWithValue('play')],
    );
    await tester.scrollUntilVisible(find.text('Mises à jour'), 300, scrollable: defilementVertical());
    expect(find.text('Version installée : $versionApplication · par Google Play'), findsOneWidget);
    expect(find.text('Rechercher une mise à jour'), findsNothing);
    await tester.scrollUntilVisible(find.text('Politique de confidentialité'), 300, scrollable: defilementVertical());
    expect(find.text('Données collectées, usage, suppression'), findsOneWidget);
    await demonter(tester, base);
  });

  testWidgets('réglages de la version GitHub : recherche de mise à jour et confidentialité', (tester) async {
    final base = await monterApplication(tester, emplacement: '/reglages');
    await tester.scrollUntilVisible(find.text('Rechercher une mise à jour'), 300, scrollable: defilementVertical());
    expect(find.text('Mises à jour'), findsNothing);
    await tester.scrollUntilVisible(find.text('Politique de confidentialité'), 300, scrollable: defilementVertical());
    await demonter(tester, base);
  });

  testWidgets('écran d\'inscription : lien vers la politique de confidentialité', (tester) async {
    final base = await monterApplication(
      tester,
      reglages: const Reglages(presentationVue: true, inscriptionAProposer: true),
      substitutions: [
        formulaireInscriptionProvider.overrideWithValue(
          const FormulaireInscription(
            idFormulaire: 'essai',
            champEmail: 'entry.1',
            champInstallation: 'entry.2',
            champVersion: 'entry.3',
            champPlateforme: 'entry.4',
          ),
        ),
        envoiFormulaireProvider.overrideWithValue((adresse, champs) async => true),
      ],
    );
    expect(find.text('Bienvenue sur $nomApplication'), findsOneWidget);
    // TextButton.icon : sous-classe de TextButton, d'où la recherche par le texte et l'icône
    expect(find.text('Politique de confidentialité', skipOffstage: false), findsOneWidget);
    expect(find.byIcon(Icons.privacy_tip_outlined, skipOffstage: false), findsOneWidget);
    await demonter(tester, base);
  });
}

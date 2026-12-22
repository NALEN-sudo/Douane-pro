// Mise à jour depuis l'application : description publiée, comparaison des
// versions, architecture du téléphone, téléchargement contrôlé, bandeau et
// feuille de mise à jour.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:douane_guinee_pro/donnees/mise_a_jour.dart';
import 'package:douane_guinee_pro/etat/fournisseurs.dart';
import 'package:douane_guinee_pro/outils/application.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'aide.dart';

final contenuApk = utf8.encode('APK de démonstration ' * 500);

Map<String, dynamic> description(String version) => {
      'version': version,
      'build': 99,
      'date': '2026-12-22',
      'notes': 'Nouveautés de démonstration.',
      'apk': {
        for (final archi in ['arm64-v8a', 'armeabi-v7a', 'universel'])
          archi: {
            'fichier': 'douane-guinee-pro-$archi.apk',
            'taille': contenuApk.length,
            'sha256': sha256.convert(contenuApk).toString(),
          },
      },
    };

/// Réponse JSON en UTF-8, comme la sert GitHub (le constructeur
/// `http.Response(String, …)` encoderait en Latin-1 par défaut).
http.Response reponseJson(Map<String, dynamic> contenu) => http.Response.bytes(
      utf8.encode(jsonEncode(contenu)),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  test('comparaison des versions', () {
    expect(comparerVersions('0.10.0', '0.9.2'), greaterThan(0));
    expect(comparerVersions('0.9.0', '0.9.0'), 0);
    expect(comparerVersions('0.9', '0.9.0'), 0);
    expect(comparerVersions('0.8.9', '0.9.0'), lessThan(0));
    expect(comparerVersions('1.0.0', '0.99.99'), greaterThan(0));
  });

  test('architecture du téléphone d\'après la version de Dart', () {
    expect(architectureDepuisVersionDart('3.12.0 (stable) on "android_arm64"'), 'arm64-v8a');
    expect(architectureDepuisVersionDart('3.12.0 (stable) on "android_arm"'), 'armeabi-v7a');
    expect(architectureDepuisVersionDart('3.12.0 (stable) on "android_x64"'), 'x86_64');
    expect(architectureDepuisVersionDart('3.12.0 (stable) on "linux_x64"'), 'universel');
  });

  test('description publiée : APK par architecture, sinon universel ; adresses', () {
    final v = VersionPubliee.depuisJson(description('9.9.9'));
    expect(v.apkPour('arm64-v8a')!.fichier, 'douane-guinee-pro-arm64-v8a.apk');
    expect(v.apkPour('x86_64')!.fichier, 'douane-guinee-pro-universel.apk');
    expect(
      v.adresseApk(v.apkPour('arm64-v8a')!).toString(),
      'https://github.com/NALEN-sudo/Douane-pro/releases/download/v9.9.9/douane-guinee-pro-arm64-v8a.apk',
    );
    expect(pagePublication('9.9.9').toString(), 'https://github.com/NALEN-sudo/Douane-pro/releases/tag/v9.9.9');
    expect(
      adresseDerniereVersion.toString(),
      'https://github.com/NALEN-sudo/Douane-pro/releases/latest/download/version.json',
    );
  });

  group('recherche', () {
    ServiceMiseAJour service(http.Response Function(http.Request) reponse) =>
        ServiceMiseAJour(client: MockClient((r) async => reponse(r)), versionActuelle: '0.9.0');

    test('version plus récente proposée', () async {
      final v = await service((r) {
        expect(r.url, adresseDerniereVersion);
        return reponseJson(description('0.9.1'));
      }).chercher();
      expect(v!.version, '0.9.1');
      expect(v.notes, 'Nouveautés de démonstration.');
    });

    test('même version ou plus ancienne : rien à proposer ; aucune publication : rien', () async {
      expect(await service((_) => reponseJson(description('0.9.0'))).chercher(), isNull);
      expect(await service((_) => reponseJson(description('0.8.0'))).chercher(), isNull);
      expect(await service((_) => http.Response('Not Found', 404)).chercher(), isNull);
    });

    test('erreurs : code inattendu, description illisible, pas de connexion', () async {
      await expectLater(service((_) => http.Response('', 500)).chercher(), throwsA(isA<EchecMiseAJour>()));
      await expectLater(service((_) => http.Response('{pas du json', 200)).chercher(), throwsA(isA<EchecMiseAJour>()));
      final horsLigne = ServiceMiseAJour(
        client: MockClient((_) async => throw const SocketException('hors ligne')),
        versionActuelle: '0.9.0',
      );
      await expectLater(horsLigne.chercher(), throwsA(isA<EchecMiseAJour>()));
    });
  });

  group('téléchargement', () {
    late Directory dossier;
    setUp(() => dossier = Directory.systemTemp.createTempSync('mise_a_jour_'));
    tearDown(() => dossier.deleteSync(recursive: true));

    test('fichier complet et intact : enregistré, progression jusqu\'au total', () async {
      final v = VersionPubliee.depuisJson(description('0.9.1'));
      final apk = v.apkPour('arm64-v8a')!;
      final service = ServiceMiseAJour(
        client: MockClient((r) async {
          expect(r.url, v.adresseApk(apk));
          return http.Response.bytes(contenuApk, 200);
        }),
      );
      final etapes = <int>[];
      final chemin = await service.telecharger(v, apk, dossier: dossier.path, progression: (recus, _) => etapes.add(recus));
      expect(File(chemin).readAsBytesSync(), contenuApk);
      expect(etapes.last, contenuApk.length);
    });

    test('fichier altéré : refusé et supprimé', () async {
      final v = VersionPubliee.depuisJson(description('0.9.1'));
      final apk = v.apkPour('arm64-v8a')!;
      final altere = [...contenuApk]..[10] = 0;
      final service = ServiceMiseAJour(client: MockClient((_) async => http.Response.bytes(altere, 200)));
      await expectLater(service.telecharger(v, apk, dossier: dossier.path), throwsA(isA<EchecMiseAJour>()));
      expect(File('${dossier.path}/${apk.fichier}').existsSync(), isFalse);
    });

    test('fichier introuvable sur le serveur : erreur claire', () async {
      final v = VersionPubliee.depuisJson(description('0.9.1'));
      final service = ServiceMiseAJour(client: MockClient((_) async => http.Response('', 404)));
      await expectLater(
        service.telecharger(v, v.apkPour('universel')!, dossier: dossier.path),
        throwsA(isA<EchecMiseAJour>().having((e) => e.message, 'message', contains('404'))),
      );
    });
  });

  testWidgets('bandeau sur le tableau de bord et feuille de mise à jour', (tester) async {
    final v = VersionPubliee.depuisJson(description('9.9.9'));
    final base = await monterApplication(
      tester,
      substitutions: [miseAJourDisponibleProvider.overrideWith((ref) async => v)],
    );
    expect(find.text('Nouvelle version 9.9.9 disponible'), findsOneWidget);
    expect(find.text('Vous avez la version $versionApplication.'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Mettre à jour'));
    await tester.pumpAndSettle();
    expect(find.text('Version 9.9.9'), findsOneWidget);
    expect(find.text('Nouveautés de démonstration.'), findsOneWidget);
    // hors Android (machine de test) : lien vers la page de téléchargement
    expect(find.text('Ouvrir la page de téléchargement'), findsOneWidget);
    await demonter(tester, base);
  });

  testWidgets('pas de bandeau sans nouvelle version ; recherche dans les réglages', (tester) async {
    final base = await monterApplication(tester);
    expect(find.textContaining('Nouvelle version'), findsNothing);
    await demonter(tester, base);

    final base2 = await monterApplication(tester, emplacement: '/reglages');
    await tester.scrollUntilVisible(find.text('Rechercher une mise à jour'), 300,
        scrollable: find.byWidgetPredicate((w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical).first);
    expect(find.text('Version installée : $versionApplication'), findsOneWidget);
    await demonter(tester, base2);
  });
}

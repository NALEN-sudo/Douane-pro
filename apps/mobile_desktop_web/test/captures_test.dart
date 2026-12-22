// Captures d'écran de contrôle visuel, produites avec les vraies polices.
// En intégration continue, elles sont jointes au journal (journal/captures/).
// Le test est ignoré si les polices n'ont pas été préparées.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:douane_guinee_pro/donnees/stockage.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import 'aide.dart';

const _polices = {
  'SourceSans3': ['Regular', 'Medium', 'Semibold', 'Bold'],
  'SourceSerif4': ['Regular', 'It', 'Semibold'],
};

String? _policeIcones() {
  final candidats = <String>[
    if (Platform.environment['FLUTTER_ROOT'] case final racine?)
      p.join(racine, 'bin', 'cache', 'artifacts', 'material_fonts', 'MaterialIcons-Regular.otf'),
  ];
  // flutter_tester se trouve sous <flutter>/bin/cache/artifacts/engine/<plate-forme>/
  var dossier = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 6; i++) {
    candidats.add(p.join(dossier.path, 'material_fonts', 'MaterialIcons-Regular.otf'));
    candidats.add(p.join(dossier.path, 'artifacts', 'material_fonts', 'MaterialIcons-Regular.otf'));
    dossier = dossier.parent;
  }
  return candidats.where((c) => File(c).existsSync()).firstOrNull;
}

Future<bool> _chargerPolices() async {
  for (final MapEntry(key: famille, value: styles) in _polices.entries) {
    final chargeur = FontLoader(famille);
    for (final style in styles) {
      final fichier = File('assets/polices/$famille-$style.ttf');
      if (!fichier.existsSync()) return false;
      chargeur.addFont(Future.value(ByteData.sublistView(fichier.readAsBytesSync())));
    }
    await chargeur.load();
  }
  final icones = _policeIcones();
  if (icones != null) {
    final chargeur = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(File(icones).readAsBytesSync())));
    await chargeur.load();
  }
  return true;
}

Future<void> _capturer(WidgetTester tester, GlobalKey cle, String nom, double densite) async {
  await tester.runAsync(() async {
    final limite = cle.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await limite.toImage(pixelRatio: densite);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final fichier = File('journal/captures/$nom.png');
    fichier.parent.createSync(recursive: true);
    fichier.writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  var polices = false;
  setUpAll(() async => polices = await _chargerPolices());

  const telephone = Size(390, 844);
  const ordinateur = Size(1366, 820);
  final ecrans = <(String, String?, Size, double, Reglages)>[
    ('accueil-telephone', null, telephone, 2, const Reglages(presentationVue: true)),
    ('accueil-sombre', null, telephone, 2, const Reglages(presentationVue: true, theme: ThemeMode.dark)),
    ('accueil-ordinateur', null, ordinateur, 1, const Reglages(presentationVue: true)),
    ('presentation', null, telephone, 2, const Reglages()),
    ('article-59', '/textes/code-douanes-2015/articles/59', telephone, 2, const Reglages(presentationVue: true)),
    ('article-10-ordinateur', '/textes/code-douanes-2015/articles/10?q=declaration', ordinateur, 1, const Reglages(presentationVue: true)),
    ('sommaire-code', '/textes/code-douanes-2015', ordinateur, 1, const Reglages(presentationVue: true)),
    ('recherche', '/recherche?q=zone%20frontali%C3%A8re', telephone, 2, const Reglages(presentationVue: true)),
    ('tarif', '/tarif', ordinateur, 1, const Reglages(presentationVue: true)),
    ('chapitre-10', '/tarif/chapitres/10', telephone, 2, const Reglages(presentationVue: true)),
    ('fiche-0101-21', '/tarif/codes/0101.21.00.00', telephone, 2, const Reglages(presentationVue: true, theme: ThemeMode.dark)),
    ('textes', '/textes', telephone, 2, const Reglages(presentationVue: true)),
    ('dictionnaire', '/textes/dictionnaire', telephone, 2, const Reglages(presentationVue: true)),
    ('inscription', '/inscription', telephone, 2, const Reglages(presentationVue: true)),
    ('fiche-1902-11', '/tarif/codes/1902.11.00.00', telephone, 2, const Reglages(presentationVue: true)),
  ];

  for (final (nom, emplacement, taille, densite, reglages) in ecrans) {
    testWidgets('capture : $nom', (tester) async {
      if (!polices) return; // polices non préparées : rien à capturer
      final cle = GlobalKey();
      final base = await monterApplication(
        tester,
        emplacement: emplacement,
        taille: taille,
        densite: densite,
        reglages: reglages,
        cleCapture: cle,
      );
      await _capturer(tester, cle, nom, densite);
      await demonter(tester, base);
    });
  }

  testWidgets('capture : calculateur (résultat)', (tester) async {
    if (!polices || !paquetReel().fiscaliteDisponible) return;
    final cle = GlobalKey();
    final base = await monterApplication(
      tester,
      emplacement: '/calculateur?code=1902.11.00.00',
      taille: telephone,
      densite: 2,
      cleCapture: cle,
    );
    final fob = find.widgetWithText(TextField, 'Valeur FOB');
    await tester.ensureVisible(fob);
    await tester.enterText(fob, '100000000');
    await tester.enterText(find.widgetWithText(TextField, 'Fret'), '5000000');
    final calculer = find.widgetWithText(FilledButton, 'Calculer');
    await tester.ensureVisible(calculer);
    await tester.pumpAndSettle();
    await tester.tap(calculer);
    await tester.pumpAndSettle();
    await _capturer(tester, cle, 'calculateur-resultat', 2);
    await demonter(tester, base);
  });
}

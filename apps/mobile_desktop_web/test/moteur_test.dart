// Moteur de calcul (module 09) : mêmes cas de test que le serveur
// (data/fixtures/calculs/cas_reference.json), sur le paquet réel, et règles de
// démonstration étiquetées pour ce que les sources ne contiennent pas
// (taxe par quantité, règles contradictoires).
import 'dart:convert';
import 'dart:io';

import 'package:douane_guinee_pro/calcul/decimal.dart';
import 'package:douane_guinee_pro/calcul/moteur.dart';
import 'package:douane_guinee_pro/calcul/referentiel.dart';
import 'package:flutter_test/flutter_test.dart';

import 'aide.dart';

const _champsLigne = ['sigle', 'regle', 'assiette_type', 'assiette', 'taux', 'montant_unitaire', 'montant', 'exonere'];

void _comparer(Map<String, dynamic> attendu, Map<String, Object?> obtenu) {
  expect(obtenu['statut'], attendu['statut']);
  final articles = obtenu['articles']! as List;
  final attendus = attendu['articles'] as List;
  expect(articles.length, attendus.length);
  for (var i = 0; i < attendus.length; i++) {
    final a = attendus[i] as Map<String, dynamic>;
    final o = articles[i] as Map<String, Object?>;
    expect(o['statut'], a['statut'], reason: 'article ${i + 1}');
    expect(o['erreurs'], a['erreurs']);
    expect(
      [for (final l in o['lignes']! as List) {for (final k in _champsLigne) k: (l as Map)[k]}],
      a['lignes'],
    );
    expect(
      [for (final n in o['non_calcules']! as List) '${(n as Map)['sigle']}:${n['raison']}'],
      [for (final n in a['non_calcules'] as List) '${(n as Map)['sigle']}:${n['raison']}'],
    );
    expect(o['total'], a['total']);
    expect(o['valeur_douane'], a['valeur_douane']);
    expect(o['valeur_fob'], a['valeur_fob']);
  }
  expect(
    [for (final r in obtenu['redevances']! as List) {'sigle': (r as Map)['sigle'], 'regle': r['regle'], 'montant': r['montant']}],
    attendu['redevances'],
  );
  for (final k in ['total_droits_taxes', 'valeur_totale', 'cout_total_estimatif']) {
    expect(obtenu[k], attendu[k], reason: k);
  }
}

void main() {
  final fichierCas = File('../../data/fixtures/calculs/cas_reference.json');
  final cas = fichierCas.existsSync()
      ? (jsonDecode(fichierCas.readAsStringSync()) as Map<String, dynamic>)['cas'] as List
      : const [];

  group('cas de référence (communs avec le serveur)', () {
    final paquet = paquetReel();
    final disponible = paquet.fiscaliteDisponible;
    test('les cas sont présents', () => expect(cas, hasLength(greaterThanOrEqualTo(14))));
    for (final c in cas) {
      final m = c as Map<String, dynamic>;
      test(m['nom'] as String, () {
        final r = calculer(m['entree'] as Map<String, dynamic>, paquet.referentielFiscal());
        // le résultat passe par JSON, comme une simulation enregistrée
        final json = jsonDecode(jsonEncode(r.toJson())) as Map<String, Object?>;
        _comparer(m['attendu'] as Map<String, dynamic>, json);
        expect(r.estimationNonValidee, isTrue);
        expect(r.referentiel, startsWith('paquet '));
        // relecture d'une simulation enregistrée : même contenu
        expect(ResultatCalcul.depuisJson(json.cast<String, dynamic>()).toJson(), r.toJson());
      }, skip: disponible ? false : 'paquet sans référentiel fiscal (schéma ${paquet.schema})');
    }
  });

  group('règles de démonstration', () {
    RegleFiscale regle(String code, String sigle,
            {String tauxSource = 'regle',
            Decimal? taux,
            Decimal? montant,
            String type = 'ad_valorem',
            String assiette = 'valeur_douane',
            int ordre = 10,
            String? debut,
            int priorite = 10}) =>
        RegleFiscale(
          code: code,
          sigle: sigle,
          libelle: sigle,
          sens: 'entree',
          type: type,
          tauxSource: tauxSource,
          taux: taux,
          montant: montant,
          assiette: assiette,
          ordre: ordre,
          debut: debut,
          priorite: priorite,
          statut: 'valide',
          source: 'DÉMONSTRATION',
        );

    ReferentielMemoire demo({List<RegleFiscale> plus = const [], List<RegimeFiscal> regimes = const []}) =>
        ReferentielMemoire(
          version: 'démonstration',
          lignes: const [
            LigneFiscale(code: '0000.00.00.01', libelle: 'Marchandise de démonstration', valeurs: {'DD': '10', 'TVA': '18%'}),
          ],
          regles: [
            regle('DEMO-DD', 'DD', tauxSource: 'tarif'),
            regle('DEMO-TVA', 'TVA', tauxSource: 'tarif', assiette: 'valeur_douane_plus_droits', ordre: 90),
            ...plus,
          ],
          regimes: [
            const RegimeFiscal(
                regime: '4000', codeAdditionnel: '000', libelle: 'Droit commun', texte: 'TTC', nature: 'droit_commun', statut: 'valide'),
            ...regimes,
          ],
        );

    Map<String, dynamic> entree([Map<String, dynamic> art = const {}, String date = '2026-01-15']) => {
          'date': date,
          'articles': [
            {'code': '0000.00.00.01', 'fob': '1000', ...art},
          ],
        };

    test('règles validées : calcul complet', () {
      final r = calculer(entree(), demo());
      expect(r.statut, 'complet');
      expect(r.estimationNonValidee, isFalse);
      expect([for (final l in r.articles.first.lignes) '${l.sigle}=${l.montant}'], ['DD=100', 'TVA=198']);
      expect(r.totalDroitsTaxes, '298');
    });

    test('taxe spécifique par quantité', () {
      final ref = demo(
        plus: [
          regle('DEMO-QTE', 'TSQ',
              type: 'specifique_quantite', montant: Decimal.lire('250.5'), assiette: 'quantite', ordre: 50),
        ],
        regimes: [
          const RegimeFiscal(
            regime: '4000',
            codeAdditionnel: '999',
            libelle: 'Démonstration',
            texte: 'TSQ',
            nature: 'liste',
            composantes: [
              {'sigle': 'TSQ'},
            ],
            statut: 'valide',
          ),
        ],
      );
      final r = calculer(entree({'code_additionnel': '999', 'quantite': '12'}), ref);
      final l = r.articles.first.lignes.single;
      expect([l.assiette, l.montantUnitaire, l.montant], ['12', '250.5', '3006']);
      final sansQuantite = calculer(entree({'code_additionnel': '999'}), ref);
      expect(sansQuantite.statut, 'incomplet');
      expect(sansQuantite.articles.first.nonCalcules.single.raison, 'quantite_manquante');
    });

    test('règles contradictoires, puis tranchées par la date ou la priorité', () {
      final contraire = regle('DEMO-DD-BIS', 'DD', taux: Decimal.lire('15'), debut: '2026-01-01');
      var r = calculer(entree(), demo(plus: [contraire]));
      expect(r.statut, 'incomplet');
      final nc = r.articles.first.nonCalcules.single;
      expect([nc.sigle, nc.raison, nc.regles.join(',')], ['DD', 'regles_contradictoires', 'DEMO-DD,DEMO-DD-BIS']);
      r = calculer(entree(const {}, '2025-12-31'), demo(plus: [contraire]));
      expect(r.statut, 'complet');
      final prioritaire = regle('DEMO-DD-TER', 'DD', taux: Decimal.lire('12'), debut: '2026-01-01', priorite: 20);
      r = calculer(entree(), demo(plus: [contraire, prioritaire]));
      expect([r.articles.first.lignes.first.regle, r.articles.first.lignes.first.montant], ['DEMO-DD-TER', '120']);
    });

    test('erreurs bloquantes', () {
      for (final (art, code) in [
        ({'fob': '-5'}, 'montant_invalide'),
        ({'fob': 'abc'}, 'montant_invalide'),
        ({'fob': null}, 'montant_invalide'),
        ({'code_additionnel': '123'}, 'regime_fiscal_inconnu'),
        ({'code': '12'}, 'code_inconnu'),
        ({'devise': 'XOF'}, 'taux_de_change_manquant'),
      ]) {
        final r = calculer(entree(art), demo());
        expect(r.statut, 'bloque', reason: code);
        expect(r.articles.first.erreurs, contains(code));
        expect(r.totalDroitsTaxes, isNull);
      }
      expect(calculer({'date': '2026-13-40', 'articles': entree()['articles']}, demo()).erreurs, ['date_invalide']);
      expect(calculer({'date': '2026-01-15', 'articles': []}, demo()).erreurs, ['aucun_article']);
    });

    test('avertissements : valeur simplifiée, incoterm', () {
      final r = calculer(entree({'incoterm': 'CIF', 'fret': '10'}), demo());
      expect({for (final a in r.avertissements) a.code}, containsAll(['valeur_simplifiee', 'incoterm_a_verifier']));
    });
  });
}

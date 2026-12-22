import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'composants/coquille.dart';
import 'composants/etats.dart';
import 'ecrans/accueil.dart';
import 'ecrans/article.dart';
import 'ecrans/bibliotheque.dart';
import 'ecrans/calculateur.dart';
import 'ecrans/dictionnaire.dart';
import 'ecrans/favoris.dart';
import 'ecrans/inscription.dart';
import 'ecrans/presentation.dart';
import 'ecrans/recherche.dart';
import 'ecrans/reglages.dart';
import 'ecrans/sommaire.dart';
import 'ecrans/tarif.dart';
import 'ecrans/textes.dart';

/// Plan de navigation. Toutes les pages, sauf la présentation et
/// l'inscription, partagent le même cadre (navigation et raccourcis) et la
/// même pile de pages.
GoRouter creerRouteur({required bool presentationVue, bool inscriptionAProposer = false}) {
  return GoRouter(
    initialLocation: !presentationVue
        ? '/presentation'
        : inscriptionAProposer
            ? '/inscription'
            : '/',
    errorBuilder: (context, etat) => const Scaffold(
      body: VueMessage(
        icone: Icons.link_off,
        titre: 'Page introuvable',
        message: 'Ce lien ne correspond à aucune page de l\'application.',
      ),
    ),
    routes: [
      GoRoute(path: '/presentation', builder: (context, etat) => const EcranPresentation()),
      GoRoute(
        path: '/inscription',
        builder: (context, etat) => EcranInscription(depuisReglages: etat.uri.queryParameters['depuis'] == 'reglages'),
      ),
      ShellRoute(
        builder: (context, etat, enfant) => Coquille(chemin: etat.uri.path, child: enfant),
        routes: [
          GoRoute(path: '/', builder: (context, etat) => const EcranAccueil()),
          GoRoute(
            path: '/recherche',
            builder: (context, etat) => EcranRecherche(
              requeteInitiale: etat.uri.queryParameters['q'] ?? '',
              categorieInitiale: etat.uri.queryParameters['dans'],
              texte: etat.uri.queryParameters['texte'],
            ),
          ),
          GoRoute(
            path: '/textes',
            builder: (context, etat) => const EcranTextes(),
            routes: [
              GoRoute(path: 'dictionnaire', builder: (context, etat) => const EcranDictionnaire()),
              GoRoute(
                path: 'bibliotheque/:code',
                builder: (context, etat) => EcranDocumentBibliotheque(code: etat.pathParameters['code']!),
                routes: [
                  GoRoute(
                    path: 'pages/:page',
                    builder: (context, etat) => EcranPageBibliotheque(
                      code: etat.pathParameters['code']!,
                      page: int.tryParse(etat.pathParameters['page']!) ?? 0,
                      requete: etat.uri.queryParameters['q'],
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: ':code',
                builder: (context, etat) => EcranSommaire(code: etat.pathParameters['code']!),
                routes: [
                  GoRoute(
                    path: 'articles/:numero',
                    builder: (context, etat) => EcranArticle(
                      code: etat.pathParameters['code']!,
                      numero: etat.pathParameters['numero']!,
                      requete: etat.uri.queryParameters['q'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/tarif',
            builder: (context, etat) => const EcranTarif(),
            routes: [
              GoRoute(
                path: 'chapitres/:numero',
                builder: (context, etat) => EcranChapitre(numero: int.tryParse(etat.pathParameters['numero']!) ?? 0),
              ),
              GoRoute(
                path: 'codes/:code',
                builder: (context, etat) => EcranFicheTarif(code: etat.pathParameters['code']!),
              ),
            ],
          ),
          GoRoute(
            path: '/calculateur',
            builder: (context, etat) => EcranCalculateur(
              codeInitial: etat.uri.queryParameters['code'],
              simulationId: int.tryParse(etat.uri.queryParameters['simulation'] ?? ''),
            ),
          ),
          GoRoute(
            path: '/favoris',
            builder: (context, etat) => EcranFavoris(onglet: etat.uri.queryParameters['onglet']),
          ),
          GoRoute(
            path: '/reglages',
            builder: (context, etat) => const EcranReglages(),
            routes: [
              GoRoute(path: 'a-propos', builder: (context, etat) => const EcranAPropos()),
            ],
          ),
        ],
      ),
    ],
  );
}

/// Chemins des pages, construits en un seul endroit.
abstract final class Chemins {
  static String article(String code, String numero, {String? requete}) {
    final q = requete == null || requete.isEmpty ? '' : '?q=${Uri.encodeQueryComponent(requete)}';
    return '/textes/$code/articles/${Uri.encodeComponent(numero)}$q';
  }

  static String sommaire(String code) => '/textes/$code';

  static String documentBibliotheque(String code) => '/textes/bibliotheque/$code';

  static String pageBibliotheque(String code, int page, {String? requete}) {
    final q = requete == null || requete.isEmpty ? '' : '?q=${Uri.encodeQueryComponent(requete)}';
    return '/textes/bibliotheque/$code/pages/$page$q';
  }

  static String chapitre(int numero) => '/tarif/chapitres/$numero';

  static String ficheTarif(String code) => '/tarif/codes/$code';

  static String calculateur({String? code}) =>
      code == null ? '/calculateur' : '/calculateur?code=${Uri.encodeQueryComponent(code)}';

  static String simulation(int id) => '/calculateur?simulation=$id';
}

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/couleurs.dart';

class _Destination {
  const _Destination(this.chemin, this.libelle, this.icone, this.iconeActive);

  final String chemin;
  final String libelle;
  final IconData icone;
  final IconData iconeActive;
}

const _destinations = [
  _Destination('/', 'Accueil', Icons.space_dashboard_outlined, Icons.space_dashboard),
  _Destination('/textes', 'Textes', Icons.menu_book_outlined, Icons.menu_book),
  _Destination('/tarif', 'Tarif', Icons.inventory_2_outlined, Icons.inventory_2),
  _Destination('/favoris', 'Favoris', Icons.bookmark_border, Icons.bookmark),
  _Destination('/reglages', 'Réglages', Icons.tune_outlined, Icons.tune),
];

/// Indice de la destination correspondant à un chemin (« /tarif/codes/… » → Tarif).
int indiceDestination(String chemin) {
  for (var i = _destinations.length - 1; i > 0; i--) {
    if (chemin == _destinations[i].chemin || chemin.startsWith('${_destinations[i].chemin}/')) {
      return i;
    }
  }
  return 0;
}

/// Ouvre la recherche globale depuis n'importe quel écran ; avec [texte],
/// la recherche porte sur les seuls articles de ce texte.
void ouvrirRecherche(BuildContext context, {String requete = '', String? texte}) {
  final parametres = {
    if (requete.isNotEmpty) 'q': requete,
    'texte': ?texte,
  };
  context.push(Uri(path: '/recherche', queryParameters: parametres.isEmpty ? null : parametres).toString());
}

/// Cadre commun : barre de navigation en bas sur téléphone, rail latéral sur
/// tablette et ordinateur, raccourcis clavier (Ctrl+K ou Ctrl+F : recherche).
class Coquille extends StatelessWidget {
  const Coquille({super.key, required this.chemin, required this.child});

  final String chemin;
  final Widget child;

  static const largeurRail = 840.0;

  void _aller(BuildContext context, int indice) => context.go(_destinations[indice].chemin);

  @override
  Widget build(BuildContext context) {
    final indice = indiceDestination(chemin);
    final largeur = MediaQuery.sizeOf(context).width;
    final theme = Theme.of(context);

    final contenu = CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () => ouvrirRecherche(context),
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () => ouvrirRecherche(context),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () => ouvrirRecherche(context),
      },
      child: Focus(autofocus: true, child: child),
    );

    if (largeur >= largeurRail) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              extended: largeur >= 1240,
              minExtendedWidth: 220,
              selectedIndex: indice,
              onDestinationSelected: (i) => _aller(context, i),
              labelType: largeur >= 1240 ? NavigationRailLabelType.none : NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.fromLTRB(8, 20, 8, 12),
                child: Column(
                  children: [
                    _Monogramme(etendu: largeur >= 1240),
                    const SizedBox(height: 16),
                    largeur >= 1240
                        ? SizedBox(
                            width: 196,
                            child: OutlinedButton.icon(
                              onPressed: () => ouvrirRecherche(context),
                              icon: const Icon(Icons.search),
                              label: const Text('Rechercher  Ctrl+K'),
                            ),
                          )
                        : IconButton(
                            tooltip: 'Rechercher (Ctrl+K)',
                            onPressed: () => ouvrirRecherche(context),
                            icon: const Icon(Icons.search),
                          ),
                  ],
                ),
              ),
              destinations: [
                for (final d in _destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icone),
                    selectedIcon: Icon(d.iconeActive),
                    label: Text(d.libelle),
                  ),
              ],
            ),
            VerticalDivider(width: 1, thickness: 1, color: theme.colorScheme.outlineVariant),
            Expanded(child: contenu),
          ],
        ),
      );
    }

    return Scaffold(
      body: contenu,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant))),
        child: NavigationBar(
          selectedIndex: indice,
          onDestinationSelected: (i) => _aller(context, i),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            for (final d in _destinations)
              NavigationDestination(icon: Icon(d.icone), selectedIcon: Icon(d.iconeActive), label: d.libelle),
          ],
        ),
      ),
    );
  }
}

/// Monogramme de l'application : « DGP » sur fond vert, filet doré.
class _Monogramme extends StatelessWidget {
  const _Monogramme({required this.etendu});

  final bool etendu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pastille = Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Couleurs.vertInstitutionnel,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Couleurs.dore, width: 1.5),
      ),
      child: Text(
        'DGP',
        style: theme.textTheme.labelLarge!.copyWith(
          color: Couleurs.blanc,
          fontFamily: 'SourceSerif4',
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    if (!etendu) return pastille;
    return SizedBox(
      width: 196,
      child: Row(
        children: [
          pastille,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Douane Guinée Pro', style: theme.textTheme.titleSmall),
                Text('Application non officielle', style: theme.textTheme.labelSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

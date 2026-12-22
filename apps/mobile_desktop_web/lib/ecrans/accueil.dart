import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/coquille.dart';
import '../composants/etats.dart';
import '../composants/filet_national.dart';
import '../composants/marque.dart';
import '../composants/mise_a_jour.dart';
import '../composants/liens_utilisateur.dart';
import '../donnees/utilisateur.dart';
import '../etat/fournisseurs.dart';
import '../outils/texte.dart';
import '../routes.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';
import 'textes.dart' show libelleType;

/// Tableau de bord : recherche universelle, accès aux modules, reprise de
/// lecture, favoris et version des données.
class EcranAccueil extends ConsumerWidget {
  const EcranAccueil({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final documents = ref.watch(documentsTextesProvider);
    final paquet = ref.watch(paquetProvider);
    final manifeste = ref.watch(manifesteProvider);
    final historique = ref.watch(historiqueProvider);
    final favoris = ref.watch(favorisProvider);
    final version = paquet.versionTarif();
    final recents = paquet.textesRecents();

    final acces = <_Acces>[
      for (final d in documents)
        _Acces(
          icone: d.code.startsWith('code') ? Icons.balance_outlined : Icons.badge_outlined,
          titre: d.titreCourt,
          detail: '${formatEntier(d.nombreArticles)} articles',
          chemin: Chemins.sommaire(d.code),
        ),
      if (version != null)
        _Acces(
          icone: Icons.inventory_2_outlined,
          titre: 'Tarif ${version.editionSh}',
          detail: '${formatEntier(paquet.nombreLignesTarifaires())} lignes tarifaires',
          chemin: '/tarif',
        ),
      if (paquet.fiscaliteDisponible)
        _Acces(
          icone: Icons.calculate_outlined,
          titre: 'Calculateur',
          detail: 'Estimer les droits et taxes',
          chemin: Chemins.calculateur(),
        ),
      _Acces(
        icone: Icons.translate_outlined,
        titre: 'Dictionnaire',
        detail: '${ref.watch(termesProvider).length} définitions',
        chemin: '/textes/dictionnaire',
      ),
      _Acces(
        icone: Icons.folder_copy_outlined,
        titre: 'Bibliothèque',
        detail: '${ref.watch(bibliothequeProvider).length} documents de référence',
        chemin: '/textes',
      ),
    ];

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _EnTete()),
          SliverToBoxAdapter(
            child: Colonne(
              largeur: 1100,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const BandeauMiseAJour(),
                    const TitreRubrique('Consulter'),
                    _GrilleAcces(acces: acces),
                    LayoutBuilder(
                      builder: (context, contraintes) {
                        final reprise = _Reprise(historique: historique);
                        final favorisListe = _FavorisRecents(favoris: favoris);
                        if (contraintes.maxWidth < 760) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [reprise, favorisListe],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: reprise),
                            const SizedBox(width: 24),
                            Expanded(child: favorisListe),
                          ],
                        );
                      },
                    ),
                    if (recents.isNotEmpty) ...[
                      const TitreRubrique('Textes récents'),
                      Card(
                        child: Column(
                          children: [
                            for (final (i, d) in recents.indexed) ...[
                              if (i > 0) const Divider(),
                              ListTile(
                                leading: const Icon(Icons.event_note_outlined),
                                title: Text(d.titre, maxLines: 2, overflow: TextOverflow.ellipsis),
                                subtitle: Text('${libelleType(d.type)} · ${formatDateIso(d.date)}'),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => context.push(Chemins.documentBibliotheque(d.code)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const TitreRubrique('Données hors connexion'),
                    _CarteDonnees(
                      version: manifeste.version,
                      creeLe: manifeste.creeLe,
                      avertissement: paquet.meta()['notice'],
                    ),
                    const SizedBox(height: 32),
                    const FiletNational(hauteur: 2),
                    const SizedBox(height: 16),
                    const MentionAuteur(centre: true),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EnTete extends StatefulWidget {
  @override
  State<_EnTete> createState() => _EtatEnTete();
}

class _EtatEnTete extends State<_EnTete> {
  final _champ = TextEditingController();

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  void _chercher() => ouvrirRecherche(context, requete: _champ.text.trim());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final haut = MediaQuery.paddingOf(context).top;
    return Container(
      color: Couleurs.vertInstitutionnel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: haut),
          Colonne(
            largeur: 1100,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      DrapeauGuinee(largeur: 30, contour: Couleurs.blanc.withValues(alpha: 0.5)),
                      const SizedBox(width: 10),
                      Text(
                        'Guinée',
                        style: theme.textTheme.titleSmall!.copyWith(color: Couleurs.dore, letterSpacing: 0.4),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Douane Guinée Pro',
                    style: theme.textTheme.headlineLarge!.copyWith(color: Couleurs.blanc),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Code des douanes, statut du personnel, tarif et références. Application non officielle.',
                    style: theme.textTheme.bodyMedium!.copyWith(color: Couleurs.blanc.withValues(alpha: 0.8)),
                  ),
                  const SizedBox(height: 20),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: TextField(
                      controller: _champ,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _chercher(),
                      style: theme.textTheme.bodyLarge!.copyWith(color: Couleurs.encre),
                      decoration: decorationChamp(
                        context,
                        indication: 'Article, mot, code SH, définition…',
                        icone: Icons.search,
                        surFondFonce: true,
                        suffixe: IconButton(
                          tooltip: 'Rechercher',
                          color: Couleurs.vertInstitutionnel,
                          onPressed: _chercher,
                          icon: const Icon(Icons.arrow_forward),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const FiletNational(hauteur: 5),
        ],
      ),
    );
  }
}

class _Acces {
  const _Acces({required this.icone, required this.titre, required this.detail, required this.chemin});

  final IconData icone;
  final String titre;
  final String detail;
  final String chemin;
}

class _GrilleAcces extends StatelessWidget {
  const _GrilleAcces({required this.acces});

  final List<_Acces> acces;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, contraintes) {
        final colonnes = contraintes.maxWidth >= 900 ? 3 : (contraintes.maxWidth >= 520 ? 2 : 1);
        const ecart = 12.0;
        final largeur = (contraintes.maxWidth - ecart * (colonnes - 1)) / colonnes;
        return Wrap(
          spacing: ecart,
          runSpacing: ecart,
          children: [
            for (final a in acces)
              SizedBox(
                width: largeur,
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.go(a.chemin),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(a.icone, color: theme.colorScheme.onPrimaryContainer),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(a.titre, style: theme.textTheme.titleMedium),
                                const SizedBox(height: 2),
                                Text(
                                  a.detail,
                                  style: theme.textTheme.bodySmall!.copyWith(
                                    fontFeatures: Polices.chiffresTabulaires,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Reprise extends StatelessWidget {
  const _Reprise({required this.historique});

  final AsyncValue<List<Consultation>> historique;

  @override
  Widget build(BuildContext context) {
    final elements = historique.value ?? const <Consultation>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TitreRubrique(
          'Reprendre',
          action: elements.isEmpty
              ? null
              : TextButton(onPressed: () => context.go('/favoris?onglet=historique'), child: const Text('Historique')),
        ),
        if (elements.isEmpty)
          const _Vide('Les articles, codes et documents consultés apparaîtront ici.')
        else
          Card(
            child: Column(
              children: [
                for (final (i, c) in elements.take(5).indexed) ...[
                  if (i > 0) const Divider(),
                  TuileElementUtilisateur(
                    nature: c.nature,
                    reference: c.reference,
                    titre: c.titre,
                    sousTitre: c.sousTitre,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _FavorisRecents extends StatelessWidget {
  const _FavorisRecents({required this.favoris});

  final AsyncValue<List<Favori>> favoris;

  @override
  Widget build(BuildContext context) {
    final elements = favoris.value ?? const <Favori>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TitreRubrique(
          'Favoris',
          action: elements.isEmpty
              ? null
              : TextButton(onPressed: () => context.go('/favoris'), child: const Text('Tous les favoris')),
        ),
        if (elements.isEmpty)
          const _Vide('Ajoutez un article, une ligne tarifaire ou un document à vos favoris avec l\'icône signet.')
        else
          Card(
            child: Column(
              children: [
                for (final (i, f) in elements.take(5).indexed) ...[
                  if (i > 0) const Divider(),
                  TuileElementUtilisateur(
                    nature: f.nature,
                    reference: f.reference,
                    titre: f.titre,
                    sousTitre: f.sousTitre,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _Vide extends StatelessWidget {
  const _Vide(this.texte);

  final String texte;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(texte, style: theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant)),
    );
  }
}

class _CarteDonnees extends StatelessWidget {
  const _CarteDonnees({required this.version, required this.creeLe, this.avertissement});

  final String version;
  final String creeLe;
  final String? avertissement;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.offline_pin_outlined, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Version $version, produite le ${formatDateIso(creeLe)}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Installées avec l\'application : la consultation et la recherche fonctionnent sans connexion.',
              style: theme.textTheme.bodyMedium,
            ),
            if (avertissement != null) ...[
              const SizedBox(height: 8),
              Text(avertissement!, style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => context.go('/reglages/a-propos'),
                child: const Text('Sources et statuts des données'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

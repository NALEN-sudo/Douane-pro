import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/coquille.dart';
import '../composants/etats.dart';
import '../composants/liens_utilisateur.dart';
import '../donnees/utilisateur.dart';
import '../etat/fournisseurs.dart';
import '../outils/application.dart';
import '../outils/texte.dart';
import '../routes.dart';
import '../theme/theme.dart';

/// Favoris, notes personnelles, historique de consultation et simulations du calculateur.
class EcranFavoris extends ConsumerWidget {
  const EcranFavoris({super.key, this.onglet});

  /// « notes », « historique » ou « simulations » pour ouvrir directement cet onglet.
  final String? onglet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final initial = switch (onglet) {
      'notes' => 1,
      'historique' => 2,
      'simulations' => 3,
      _ => 0,
    };
    return DefaultTabController(
      length: 4,
      initialIndex: initial,
      child: Scaffold(
        appBar: barreApplication(
          context,
          titre: const Text('Favoris'),
          actions: [
            IconButton(tooltip: 'Rechercher', onPressed: () => ouvrirRecherche(context), icon: const Icon(Icons.search)),
          ],
          bas: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [Tab(text: 'Favoris'), Tab(text: 'Notes'), Tab(text: 'Historique'), Tab(text: 'Simulations')],
          ),
        ),
        body: const TabBarView(
          children: [_OngletFavoris(), _OngletNotes(), _OngletHistorique(), _OngletSimulations()],
        ),
      ),
    );
  }
}

class _OngletFavoris extends ConsumerWidget {
  const _OngletFavoris();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoris = ref.watch(favorisProvider);
    return favoris.when(
      loading: () => const VueChargement(),
      error: (e, _) => VueMessage(icone: Icons.error_outline, titre: 'Favoris illisibles', message: '$e', erreur: true),
      data: (liste) {
        if (liste.isEmpty) {
          return const VueMessage(
            icone: Icons.bookmark_border,
            titre: 'Aucun favori',
            message: 'Utilisez l\'icône signet sur un article, une ligne tarifaire ou un document.',
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Colonne(
              child: Card(
                child: Column(
                  children: [
                    for (final (i, f) in liste.indexed) ...[
                      if (i > 0) const Divider(),
                      TuileElementUtilisateur(
                        nature: f.nature,
                        reference: f.reference,
                        titre: f.titre,
                        sousTitre: f.sousTitre,
                        suffixe: IconButton(
                          tooltip: 'Retirer des favoris',
                          icon: const Icon(Icons.bookmark_remove_outlined),
                          onPressed: () => ref.read(baseUtilisateurProvider).retirerFavori(f.nature, f.reference),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _OngletNotes extends ConsumerWidget {
  const _OngletNotes();

  String _export(List<Note> notes) => [
        'Notes personnelles — Douane Guinée Pro',
        '',
        for (final n in notes) ...[
          n.titre,
          'Modifiée le ${formatHorodatage(n.modifieeLe)}',
          n.contenu,
          '',
        ],
        signatureApplication,
      ].join('\n');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(notesProvider);
    final theme = Theme.of(context);
    return notes.when(
      loading: () => const VueChargement(),
      error: (e, _) => VueMessage(icone: Icons.error_outline, titre: 'Notes illisibles', message: '$e', erreur: true),
      data: (liste) {
        if (liste.isEmpty) {
          return const VueMessage(
            icone: Icons.edit_note,
            titre: 'Aucune note',
            message: 'Ajoutez une note personnelle depuis un article ou une fiche marchandise.',
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Colonne(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => copierTexte(context, _export(liste), message: 'Notes copiées'),
                        icon: const Icon(Icons.copy_all_outlined),
                        label: const Text('Copier toutes les notes'),
                      ),
                      Builder(
                        builder: (context) => OutlinedButton.icon(
                          onPressed: () => partagerTexte(context, _export(liste), sujet: 'Notes — Douane Guinée Pro'),
                          icon: const Icon(Icons.ios_share),
                          label: const Text('Exporter'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (final n in liste) ...[
                    Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TuileElementUtilisateur(
                            nature: n.nature,
                            reference: n.reference,
                            titre: n.titre,
                            sousTitre: 'Modifiée le ${formatHorodatage(n.modifieeLe)}',
                            suffixe: IconButton(
                              tooltip: 'Modifier la note',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => modifierNote(
                                context,
                                ref,
                                nature: n.nature,
                                reference: n.reference,
                                titre: n.titre,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                            child: Text(n.contenu, style: theme.textTheme.bodyLarge),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _OngletHistorique extends ConsumerWidget {
  const _OngletHistorique();

  Future<void> _effacer(BuildContext context, WidgetRef ref) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Effacer l\'historique ?'),
        content: const Text(
          'La liste des éléments consultés sera supprimée de cet appareil. '
          'Vos favoris et vos notes sont conservés.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Effacer l\'historique')),
        ],
      ),
    );
    if (confirme != true) return;
    await ref.read(baseUtilisateurProvider).effacerHistorique();
    if (context.mounted) afficherMessage(context, 'Historique effacé');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historique = ref.watch(historiqueProvider);
    return historique.when(
      loading: () => const VueChargement(),
      error: (e, _) => VueMessage(icone: Icons.error_outline, titre: 'Historique illisible', message: '$e', erreur: true),
      data: (liste) {
        if (liste.isEmpty) {
          return const VueMessage(
            icone: Icons.history,
            titre: 'Historique vide',
            message: 'Les articles, codes et documents consultés apparaîtront ici.',
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Colonne(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => _effacer(context, ref),
                      icon: const Icon(Icons.delete_sweep_outlined),
                      label: const Text('Effacer l\'historique'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Column(
                      children: [
                        for (final (i, c) in liste.indexed) ...[
                          if (i > 0) const Divider(),
                          TuileElementUtilisateur(
                            nature: c.nature,
                            reference: c.reference,
                            titre: c.titre,
                            sousTitre: [?c.sousTitre, formatHorodatage(c.consulteLe)].join(' · '),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _OngletSimulations extends ConsumerWidget {
  const _OngletSimulations();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final simulations = ref.watch(simulationsProvider);
    return simulations.when(
      loading: () => const VueChargement(),
      error: (e, _) =>
          VueMessage(icone: Icons.error_outline, titre: 'Simulations illisibles', message: '$e', erreur: true),
      data: (liste) {
        if (liste.isEmpty) {
          return VueMessage(
            icone: Icons.calculate_outlined,
            titre: 'Aucune simulation',
            message: 'Les estimations enregistrées depuis le calculateur apparaîtront ici.',
            action: FilledButton.icon(
              onPressed: () => context.push(Chemins.calculateur()),
              icon: const Icon(Icons.calculate_outlined),
              label: const Text('Ouvrir le calculateur'),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Colonne(
              child: Card(
                child: Column(
                  children: [
                    for (final (i, s) in liste.indexed) ...[
                      if (i > 0) const Divider(),
                      ListTile(
                        leading: const Icon(Icons.calculate_outlined),
                        title: Text(s.titre),
                        subtitle: Text(
                          'Déclaration du ${formatDateIso(s.dateDeclaration)} · '
                          '${s.total == null ? 'calcul impossible' : '${formatMontant(s.total)} GNF'}'
                          '${s.statut == 'incomplet' ? ' (incomplet)' : ''}',
                        ),
                        trailing: IconButton(
                          tooltip: 'Supprimer la simulation',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => ref.read(baseUtilisateurProvider).supprimerSimulation(s.id),
                        ),
                        onTap: () => context.push(Chemins.simulation(s.id)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}


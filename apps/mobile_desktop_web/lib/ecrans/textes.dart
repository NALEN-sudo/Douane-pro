import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/badge_statut.dart';
import '../composants/coquille.dart';
import '../composants/etats.dart';
import '../donnees/modeles.dart';
import '../etat/fournisseurs.dart';
import '../outils/texte.dart';
import '../routes.dart';
import '../theme/theme.dart';

/// Libellés des types de documents de la bibliothèque.
String libelleType(String type) => switch (type) {
      'accord_international' => 'Accords internationaux',
      'arrete' => 'Arrêtés',
      'code' => 'Codes',
      'decret' => 'Décrets',
      'formulaire' => 'Formulaires',
      'instruction' => 'Instructions',
      'loi' => 'Lois',
      'note_circulaire' => 'Notes circulaires',
      'organisation' => 'Organisation',
      'procedure' => 'Procédures',
      'publication_omd' => 'Publications de l\'OMD',
      'reglement_communautaire' => 'Règlements communautaires',
      'tarif' => 'Tarif',
      'texte_reglementaire' => 'Textes réglementaires',
      _ => casPhrase(type.replaceAll('_', ' ')),
    };

/// Bibliothèque juridique : textes consolidés, dictionnaire, documents de référence.
class EcranTextes extends ConsumerStatefulWidget {
  const EcranTextes({super.key});

  @override
  ConsumerState<EcranTextes> createState() => _EtatTextes();
}

class _EtatTextes extends ConsumerState<EcranTextes> {
  final _filtre = TextEditingController();
  var _termes = <String>[];

  @override
  void dispose() {
    _filtre.dispose();
    super.dispose();
  }

  bool _retenu(DocBiblio d) {
    if (_termes.isEmpty) return true;
    final cible = normaliser('${d.titre} ${d.reference} ${libelleType(d.type)}');
    return _termes.every((t) => cible.contains(t));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final documents = ref.watch(documentsTextesProvider);
    final bibliotheque = ref.watch(bibliothequeProvider).where(_retenu).toList();
    final parType = <String, List<DocBiblio>>{};
    for (final d in bibliotheque) {
      parType.putIfAbsent(d.type, () => []).add(d);
    }
    final types = parType.keys.toList()..sort((a, b) => libelleType(a).compareTo(libelleType(b)));

    return Scaffold(
      appBar: barreApplication(
        context,
        titre: const Text('Textes'),
        actions: [
          IconButton(tooltip: 'Rechercher', onPressed: () => ouvrirRecherche(context), icon: const Icon(Icons.search)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          Colonne(
            largeur: 860,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const TitreRubrique('Textes consultables article par article'),
                for (final d in documents) ...[
                  _CarteTexte(document: d),
                  const SizedBox(height: 12),
                ],
                Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    leading: const Icon(Icons.translate_outlined),
                    title: const Text('Dictionnaire douanier'),
                    subtitle: Text('${ref.watch(termesProvider).length} définitions de l\'article 1er du Code des douanes'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/textes/dictionnaire'),
                  ),
                ),
                TitreRubrique('Bibliothèque de référence (${ref.watch(bibliothequeProvider).length})'),
                Text(
                  'Lois, arrêtés, notes et guides publiés, avec leur texte (lu par reconnaissance de caractères '
                  'pour les documents scannés) et le lien vers la source.',
                  style: theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _filtre,
                  onChanged: (v) => setState(() => _termes = termesRecherche(v)),
                  decoration: decorationChamp(context, indication: 'Filtrer les documents', icone: Icons.filter_list),
                ),
                if (types.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: Text('Aucun document ne correspond au filtre.'),
                  ),
                for (final type in types) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 20, 0, 8),
                    child: Text(libelleType(type), style: theme.textTheme.titleMedium),
                  ),
                  Card(
                    child: Column(
                      children: [
                        for (final (i, d) in parType[type]!.indexed) ...[
                          if (i > 0) const Divider(),
                          ListTile(
                            leading: Icon(
                              d.referenceSeulement ? Icons.link : Icons.description_outlined,
                            ),
                            title: Text(d.titre),
                            subtitle: Text(
                              [
                                if (d.reference != d.titre) d.reference,
                                if (d.referenceSeulement)
                                  'Lien vers la source seulement'
                                else
                                  '${d.nombrePagesTexte} page${d.nombrePagesTexte > 1 ? 's' : ''}',
                              ].join(' · '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: BadgeStatut(statut: d.statut, libelle: d.statutLibelle),
                            onTap: () => context.push(Chemins.documentBibliotheque(d.code)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CarteTexte extends StatelessWidget {
  const _CarteTexte({required this.document});

  final DocumentTexte document;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(Chemins.sommaire(document.code)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(document.titre, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(document.reference, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  BadgeStatut(statut: document.statut, libelle: document.statutLibelle),
                  Text('${formatEntier(document.nombreArticles)} articles', style: theme.textTheme.bodySmall),
                  if (document.nombrePages != null)
                    Text('${document.nombrePages} pages dans le document source', style: theme.textTheme.bodySmall),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/badge_statut.dart';
import '../composants/coquille.dart';
import '../composants/etats.dart';
import '../composants/texte_surligne.dart';
import '../etat/fournisseurs.dart';
import '../outils/texte.dart';
import '../routes.dart';
import '../theme/theme.dart';

/// Dictionnaire douanier : définitions de l'article 1er du Code des douanes.
class EcranDictionnaire extends ConsumerStatefulWidget {
  const EcranDictionnaire({super.key});

  @override
  ConsumerState<EcranDictionnaire> createState() => _EtatDictionnaire();
}

class _EtatDictionnaire extends ConsumerState<EcranDictionnaire> {
  final _filtre = TextEditingController();
  var _termes = <String>[];

  @override
  void dispose() {
    _filtre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final documents = {for (final d in ref.watch(documentsTextesProvider)) d.code: d};
    final tous = ref.watch(termesProvider);
    final termes = _termes.isEmpty
        ? tous
        : tous.where((t) {
            final cible = normaliser('${t.terme} ${t.definition}');
            return _termes.every(cible.contains);
          }).toList();
    final surligne = styleSurlignage(context);

    return Scaffold(
      appBar: barreApplication(
        context,
        titre: const Text('Dictionnaire'),
        actions: [
          IconButton(tooltip: 'Rechercher', onPressed: () => ouvrirRecherche(context), icon: const Icon(Icons.search)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Colonne(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Définitions données par le Code des douanes (article 1er). '
                  'Chaque définition renvoie à son article.',
                  style: theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _filtre,
                  onChanged: (v) => setState(() => _termes = termesRecherche(v)),
                  decoration: decorationChamp(context, indication: 'Filtrer les définitions', icone: Icons.filter_list),
                ),
                const SizedBox(height: 16),
                if (termes.isEmpty) const Text('Aucune définition ne correspond au filtre.'),
                for (final t in termes) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            TextSpan(
                              style: theme.textTheme.titleLarge,
                              children: segmentsSurlignes(t.terme, _termes, surligne),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text.rich(
                            TextSpan(
                              style: theme.textTheme.bodyLarge!.copyWith(fontFamily: Polices.lecture, height: 1.55),
                              children: segmentsSurlignes(t.definition, _termes, surligne),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (t.numeroArticle != null)
                                TextButton(
                                  onPressed: () => context.push(Chemins.article(t.documentCode, t.numeroArticle!)),
                                  child: Text(
                                    '${documents[t.documentCode]?.titreCourt ?? t.documentCode}, '
                                    'article ${t.numeroArticle == '1' ? '1er' : t.numeroArticle}'
                                    '${t.numeroPoint == null ? '' : ', point ${t.numeroPoint}'}',
                                  ),
                                ),
                              if (t.statut == 'a_verifier') BadgeStatut(statut: t.statut, libelle: t.statutLibelle),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

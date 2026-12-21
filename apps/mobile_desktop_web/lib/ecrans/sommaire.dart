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

/// Sommaire d'un texte : titres, chapitres, sections… et accès par numéro d'article.
class EcranSommaire extends ConsumerStatefulWidget {
  const EcranSommaire({super.key, required this.code});

  final String code;

  @override
  ConsumerState<EcranSommaire> createState() => _EtatSommaire();
}

class _EtatSommaire extends ConsumerState<EcranSommaire> {
  final _numero = TextEditingController();
  String? _erreur;

  @override
  void dispose() {
    _numero.dispose();
    super.dispose();
  }

  void _aller() {
    final saisie = _numero.text.trim();
    if (saisie.isEmpty) return;
    final article = ref.read(paquetProvider).articleParSaisie(widget.code, saisie);
    if (article == null) {
      setState(() => _erreur = 'Aucun article « $saisie » dans ce texte.');
      return;
    }
    setState(() => _erreur = null);
    context.push(Chemins.article(widget.code, article.numero));
  }

  @override
  Widget build(BuildContext context) {
    final sommaire = ref.watch(sommaireProvider(widget.code));
    if (sommaire == null) {
      return Scaffold(appBar: barreApplication(context, titre: const Text('Texte')), body: const VueIntrouvable(quoi: 'Texte'));
    }
    final doc = sommaire.document;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: barreApplication(
        context,
        titre: Text(doc.titreCourt),
        actions: [
          IconButton(tooltip: 'Rechercher', onPressed: () => ouvrirRecherche(context), icon: const Icon(Icons.search)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Colonne(
            largeur: 860,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(doc.titre, style: theme.textTheme.headlineSmall),
                const SizedBox(height: 6),
                Text(doc.reference, style: theme.textTheme.bodyLarge),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    BadgeStatut(statut: doc.statut, libelle: doc.statutLibelle),
                    Text('${formatEntier(doc.nombreArticles)} articles', style: theme.textTheme.bodySmall),
                    if (doc.dateDocument != null)
                      Text('Texte du ${formatDateIso(doc.dateDocument)}', style: theme.textTheme.bodySmall),
                  ],
                ),
                if (doc.notes != null) ...[
                  const SizedBox(height: 10),
                  Text(doc.notes!, style: theme.textTheme.bodySmall),
                ],
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _numero,
                        textInputAction: TextInputAction.go,
                        onSubmitted: (_) => _aller(),
                        decoration: decorationChamp(
                          context,
                          indication: 'Aller à l\'article n° (ex. 356 bis)',
                          icone: Icons.tag,
                        ).copyWith(errorText: _erreur),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 52,
                      child: FilledButton(onPressed: _aller, child: const Text('Ouvrir')),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => ouvrirRecherche(context, texte: doc.code),
                    icon: const Icon(Icons.manage_search),
                    label: const Text('Rechercher dans ce texte'),
                  ),
                ),
                const TitreRubrique('Sommaire'),
                if (sommaire.articlesHorsNoeud.isNotEmpty)
                  Card(
                    child: Column(
                      children: [
                        for (final a in sommaire.articlesHorsNoeud) _TuileArticle(article: a),
                      ],
                    ),
                  ),
                if (sommaire.racines.isEmpty && sommaire.articlesHorsNoeud.isEmpty)
                  const Text('Ce texte ne comporte aucun article.'),
                if (sommaire.racines.isNotEmpty)
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (final (i, n) in sommaire.racines.indexed) ...[
                          if (i > 0) const Divider(),
                          _Noeud(noeud: n),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Noeud extends StatelessWidget {
  const _Noeud({required this.noeud});

  final NoeudSommaire noeud;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final premier = noeud.articles.isEmpty ? null : noeud.articles.first.numero;
    final dernier = noeud.articles.isEmpty ? null : noeud.articles.last.numero;
    final total = noeud.nombreArticles;
    return ExpansionTile(
      tilePadding: EdgeInsets.only(left: 16.0 + (noeud.niveau - 1).clamp(0, 5) * 12, right: 12),
      childrenPadding: EdgeInsets.zero,
      shape: const Border(),
      collapsedShape: const Border(),
      title: Text(
        noeud.titre.isEmpty ? noeud.libelle : '${noeud.libelle} — ${titreLisible(noeud.titre)}',
        style: noeud.niveau <= 1
            ? theme.textTheme.titleMedium
            : theme.textTheme.bodyLarge!.copyWith(fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        total == 0
            ? 'Aucun article'
            : premier != null && noeud.enfants.isEmpty
                ? (premier == dernier ? 'Article $premier' : 'Articles $premier à $dernier')
                : '${formatEntier(total)} article${total > 1 ? 's' : ''}',
        style: theme.textTheme.bodySmall,
      ),
      children: [
        for (final a in noeud.articles) _TuileArticle(article: a, retrait: noeud.niveau),
        for (final e in noeud.enfants) _Noeud(noeud: e),
      ],
    );
  }
}

class _TuileArticle extends StatelessWidget {
  const _TuileArticle({required this.article, this.retrait = 0});

  final ArticleResume article;
  final int retrait;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.only(left: 28.0 + retrait.clamp(0, 5) * 12, right: 16),
      title: Text(article.libelle),
      trailing: article.statut == 'a_verifier'
          ? BadgeStatut(statut: article.statut, libelle: article.statutLibelle)
          : null,
      onTap: () => context.push(Chemins.article(article.documentCode, article.numero)),
    );
  }
}

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/etats.dart';
import '../composants/texte_surligne.dart';
import '../donnees/modeles.dart';
import '../etat/fournisseurs.dart';
import '../outils/texte.dart';
import '../routes.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';

/// Recherche globale : textes, tarif, dictionnaire et bibliothèque.
class EcranRecherche extends ConsumerStatefulWidget {
  const EcranRecherche({super.key, this.requeteInitiale = '', this.categorieInitiale});

  final String requeteInitiale;
  final String? categorieInitiale;

  @override
  ConsumerState<EcranRecherche> createState() => _EtatRecherche();
}

class _EtatRecherche extends ConsumerState<EcranRecherche> {
  late final TextEditingController _champ;
  final _focus = FocusNode();
  Timer? _delai;
  late String _requete;
  late Categorie _categorie;

  @override
  void initState() {
    super.initState();
    _requete = widget.requeteInitiale.trim();
    _champ = TextEditingController(text: widget.requeteInitiale);
    _categorie = Categorie.values.where((c) => c.name == widget.categorieInitiale).firstOrNull ?? Categorie.tout;
  }

  @override
  void dispose() {
    _delai?.cancel();
    _champ.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _saisie(String texte) {
    _delai?.cancel();
    _delai = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _requete = texte.trim());
    });
  }

  void _valider(String texte) {
    _delai?.cancel();
    setState(() => _requete = texte.trim());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final resultats = _requete.isEmpty ? null : ref.watch(rechercheProvider((_requete, _categorie)));

    return Scaffold(
      appBar: barreApplication(
        context,
        titre: TextField(
          controller: _champ,
          focusNode: _focus,
          autofocus: widget.requeteInitiale.isEmpty,
          textInputAction: TextInputAction.search,
          onChanged: _saisie,
          onSubmitted: _valider,
          style: theme.textTheme.bodyLarge,
          decoration: InputDecoration(
            hintText: 'Rechercher un article, un mot, un code SH…',
            border: InputBorder.none,
            suffixIcon: _champ.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Effacer',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _champ.clear();
                      _valider('');
                      _focus.requestFocus();
                    },
                  ),
          ),
        ),
        bas: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                for (final c in Categorie.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(c.libelle),
                      selected: _categorie == c,
                      onSelected: (_) => setState(() => _categorie = c),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      body: resultats == null
          ? const VueMessage(
              icone: Icons.search,
              titre: 'Que cherchez-vous ?',
              message: 'Un numéro d\'article (« art. 59 »), des mots du texte (« zone frontalière »), '
                  'un code SH (« 0101.21 ») ou un terme du dictionnaire. Les accents sont facultatifs.',
            )
          : _Resultats(
              resultats: resultats,
              categorie: _categorie,
              choisirCategorie: (c) => setState(() => _categorie = c),
            ),
    );
  }
}

class _Resultats extends ConsumerWidget {
  const _Resultats({required this.resultats, required this.categorie, required this.choisirCategorie});

  final ResultatsRecherche resultats;
  final Categorie categorie;
  final ValueChanged<Categorie> choisirCategorie;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = resultats;
    final requete = r.requete;
    if (r.total == 0 && r.articleDirect == null && r.ligneDirecte == null) {
      return VueMessage(
        icone: Icons.search_off,
        titre: 'Aucun résultat pour « $requete »',
        message: categorie == Categorie.tout
            ? 'Essayez un mot plus court ou un autre terme.'
            : 'Essayez dans toutes les catégories.',
        action: categorie == Categorie.tout
            ? null
            : OutlinedButton(onPressed: () => choisirCategorie(Categorie.tout), child: const Text('Chercher partout')),
      );
    }
    final tout = categorie == Categorie.tout;
    final theme = Theme.of(context);

    Widget rubrique<T>(String titre, Categorie c, Rubrique<T> rub, Widget Function(T) tuile) {
      if (rub.total == 0) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TitreRubrique(
            '$titre (${formatEntier(rub.total)})',
            marge: const EdgeInsets.fromLTRB(0, 20, 0, 8),
            action: tout && rub.total > rub.elements.length
                ? TextButton(onPressed: () => choisirCategorie(c), child: const Text('Tout afficher'))
                : null,
          ),
          Card(
            child: Column(
              children: [
                for (final (i, e) in rub.elements.indexed) ...[
                  if (i > 0) const Divider(),
                  tuile(e),
                ],
              ],
            ),
          ),
          if (!tout && rub.total > rub.elements.length)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${rub.elements.length} premiers résultats sur ${formatEntier(rub.total)}. Précisez la recherche pour affiner.',
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        Colonne(
          largeur: 860,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (r.simplifiee)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    'Recherche simplifiée (index plein texte indisponible) : les accents comptent.',
                    style: theme.textTheme.bodySmall!.copyWith(color: theme.colorScheme.error),
                  ),
                ),
              if (r.articleDirect != null) ...[
                const TitreRubrique('Article demandé', marge: EdgeInsets.fromLTRB(0, 20, 0, 8)),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.article_outlined),
                    title: Text(r.articleDirect!.libelle),
                    subtitle: Text(
                      ref.watch(documentsTextesProvider)
                              .where((d) => d.code == r.articleDirect!.documentCode)
                              .firstOrNull
                              ?.titreCourt ??
                          '',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push(Chemins.article(r.articleDirect!.documentCode, r.articleDirect!.numero)),
                  ),
                ),
              ],
              if (r.ligneDirecte != null) ...[
                const TitreRubrique('Ligne tarifaire', marge: EdgeInsets.fromLTRB(0, 20, 0, 8)),
                Card(child: _TuileTarif(ligne: r.ligneDirecte!, extrait: r.ligneDirecte!.libelle)),
              ],
              rubrique<ResultatArticle>(
                'Textes',
                Categorie.textes,
                r.articles,
                (e) => ListTile(
                  title: Text('${e.article.libelle} · ${e.documentTitreCourt}'),
                  subtitle: ExtraitBalise(e.extrait),
                  trailing: BadgeStatutCompact(statut: e.article.statut),
                  onTap: () => context.push(Chemins.article(e.article.documentCode, e.article.numero, requete: requete)),
                ),
              ),
              rubrique<ResultatTarif>(
                'Tarif',
                Categorie.tarif,
                r.tarif,
                (e) => _TuileTarif(ligne: e.ligne, extrait: e.extrait),
              ),
              rubrique<ResultatTerme>(
                'Dictionnaire',
                Categorie.dictionnaire,
                r.termes,
                (e) => ListTile(
                  title: Text(e.terme.terme),
                  subtitle: ExtraitBalise(e.extrait),
                  onTap: () => context.push('/textes/dictionnaire'),
                ),
              ),
              rubrique<ResultatPage>(
                'Bibliothèque',
                Categorie.bibliotheque,
                r.pages,
                (e) => ListTile(
                  title: Text('${e.documentTitre} · page ${e.page}', maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: ExtraitBalise(e.extrait),
                  onTap: () => context.push(Chemins.pageBibliotheque(e.documentCode, e.page, requete: requete)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TuileTarif extends StatelessWidget {
  const _TuileTarif({required this.ligne, required this.extrait});

  final LigneTarif ligne;
  final String extrait;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: SizedBox(
        width: 112,
        child: Text(
          ligne.code,
          style: theme.textTheme.titleSmall!.copyWith(fontFeatures: Polices.chiffresTabulaires),
        ),
      ),
      title: ExtraitBalise(extrait, maxLignes: 2, style: theme.textTheme.bodyMedium),
      subtitle: ligne.estPosition
          ? const Text('Position')
          : Text(
              ligne.droitDeDouane == null ? 'Chapitre ${ligne.chapitre}' : 'DD ${ligne.droitDeDouane}',
            ),
      onTap: () => context.push(
        ligne.estPosition ? Chemins.chapitre(ligne.chapitre) : Chemins.ficheTarif(ligne.code),
      ),
    );
  }
}

/// Pastille réduite pour les listes : rien pour « Importé », un repère pour « À vérifier ».
class BadgeStatutCompact extends StatelessWidget {
  const BadgeStatutCompact({super.key, required this.statut});

  final String statut;

  @override
  Widget build(BuildContext context) {
    if (statut != 'a_verifier') return const SizedBox.shrink();
    return Tooltip(
      message: 'À vérifier',
      child: Icon(
        Icons.error_outline,
        size: 18,
        color: Theme.of(context).brightness == Brightness.dark ? Couleurs.dore : Couleurs.doreProfond,
      ),
    );
  }
}

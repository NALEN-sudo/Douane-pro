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
  const EcranRecherche({super.key, this.requeteInitiale = '', this.categorieInitiale, this.texte});

  final String requeteInitiale;
  final String? categorieInitiale;

  /// Code d'un texte juridique auquel limiter la recherche (« dans ce texte »).
  final String? texte;

  @override
  ConsumerState<EcranRecherche> createState() => _EtatRecherche();
}

class _EtatRecherche extends ConsumerState<EcranRecherche> {
  late final TextEditingController _champ;
  final _focus = FocusNode();
  Timer? _delai;
  late String _requete;
  late Categorie _categorie;
  String? _texte;

  @override
  void initState() {
    super.initState();
    _texte = widget.texte;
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
    _noter();
  }

  /// Garde la recherche dans l'historique des recherches (validée ou suivie d'un clic).
  void _noter() {
    if (_requete.isNotEmpty) ref.read(baseUtilisateurProvider).noterRecherche(_requete);
  }

  void _reprendre(String requete) {
    _champ.text = requete;
    _champ.selection = TextSelection.collapsed(offset: requete.length);
    _valider(requete);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final resultats = _requete.isEmpty ? null : ref.watch(rechercheProvider((_requete, _categorie, _texte)));
    final titreTexte = _texte == null
        ? null
        : ref.watch(documentsTextesProvider).where((d) => d.code == _texte).firstOrNull?.titreCourt ?? _texte;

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
            hintText: titreTexte == null ? 'Rechercher un article, un mot, un code SH…' : 'Rechercher dans ce texte…',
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
        // Rangée de filtres : 48 points de haut pour chaque puce (cible tactile
        // minimale), dont 32 points visibles.
        bas: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              children: [
                if (titreTexte != null)
                  InputChip(
                    avatar: const Icon(Icons.menu_book_outlined, size: 18),
                    label: Text('Dans : $titreTexte'),
                    deleteButtonTooltipMessage: 'Chercher partout',
                    onDeleted: () => setState(() {
                      _texte = null;
                      _categorie = Categorie.tout;
                    }),
                  )
                else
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
          ? _RecherchesRecentes(reprendre: _reprendre)
          : _Resultats(
              resultats: resultats,
              categorie: _categorie,
              choisirCategorie: (c) => setState(() => _categorie = c),
              noter: _noter,
            ),
    );
  }
}

/// Sans saisie : recherches récentes, sinon une aide.
class _RecherchesRecentes extends ConsumerWidget {
  const _RecherchesRecentes({required this.reprendre});

  final ValueChanged<String> reprendre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recentes = ref.watch(recherchesRecentesProvider).value ?? const [];
    const aide = VueMessage(
      icone: Icons.search,
      titre: 'Que cherchez-vous ?',
      message: 'Un numéro d\'article (« art. 59 »), des mots du texte (« zone frontalière »), '
          'un code SH (« 0101.21 ») ou un terme du dictionnaire. Les accents sont facultatifs.',
    );
    if (recentes.isEmpty) return aide;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        Colonne(
          largeur: 860,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TitreRubrique(
                'Recherches récentes',
                marge: const EdgeInsets.fromLTRB(0, 20, 0, 8),
                action: TextButton(
                  onPressed: () => ref.read(baseUtilisateurProvider).effacerRecherches(),
                  child: const Text('Effacer'),
                ),
              ),
              Card(
                child: Column(
                  children: [
                    for (final (i, r) in recentes.indexed) ...[
                      if (i > 0) const Divider(),
                      ListTile(
                        leading: const Icon(Icons.history),
                        title: Text(r.requete),
                        trailing: const Icon(Icons.north_west),
                        onTap: () => reprendre(r.requete),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Les accents sont facultatifs. Exemples : « art. 59 », « zone frontalière », « 0101.21 ».',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Resultats extends ConsumerWidget {
  const _Resultats({
    required this.resultats,
    required this.categorie,
    required this.choisirCategorie,
    required this.noter,
  });

  final ResultatsRecherche resultats;
  final Categorie categorie;
  final ValueChanged<Categorie> choisirCategorie;
  final VoidCallback noter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void ouvrir(String chemin) {
      noter();
      context.push(chemin);
    }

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
                    onTap: () => ouvrir(Chemins.article(r.articleDirect!.documentCode, r.articleDirect!.numero)),
                  ),
                ),
              ],
              if (r.ligneDirecte != null) ...[
                const TitreRubrique('Ligne tarifaire', marge: EdgeInsets.fromLTRB(0, 20, 0, 8)),
                Card(child: _TuileTarif(ligne: r.ligneDirecte!, extrait: r.ligneDirecte!.libelle, avant: noter)),
              ],
              rubrique<ResultatArticle>(
                'Textes',
                Categorie.textes,
                r.articles,
                (e) => ListTile(
                  title: Text('${e.article.libelle} · ${e.documentTitreCourt}'),
                  subtitle: ExtraitBalise(e.extrait),
                  trailing: BadgeStatutCompact(statut: e.article.statut),
                  onTap: () => ouvrir(Chemins.article(e.article.documentCode, e.article.numero, requete: requete)),
                ),
              ),
              rubrique<ResultatTarif>(
                'Tarif',
                Categorie.tarif,
                r.tarif,
                (e) => _TuileTarif(ligne: e.ligne, extrait: e.extrait, avant: noter),
              ),
              rubrique<ResultatTerme>(
                'Dictionnaire',
                Categorie.dictionnaire,
                r.termes,
                (e) => ListTile(
                  title: Text(e.terme.terme),
                  subtitle: ExtraitBalise(e.extrait),
                  onTap: () => ouvrir('/textes/dictionnaire'),
                ),
              ),
              rubrique<ResultatPage>(
                'Bibliothèque',
                Categorie.bibliotheque,
                r.pages,
                (e) => ListTile(
                  title: Text('${e.documentTitre} · page ${e.page}', maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: ExtraitBalise(e.extrait),
                  onTap: () => ouvrir(Chemins.pageBibliotheque(e.documentCode, e.page, requete: requete)),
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
  const _TuileTarif({required this.ligne, required this.extrait, this.avant});

  final LigneTarif ligne;
  final String extrait;
  final VoidCallback? avant;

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
      onTap: () {
        avant?.call();
        context.push(ligne.estPosition ? Chemins.chapitre(ligne.chapitre) : Chemins.ficheTarif(ligne.code));
      },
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

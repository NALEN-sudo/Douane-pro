import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../composants/badge_statut.dart';
import '../composants/coquille.dart';
import '../composants/etats.dart';
import '../composants/liens_utilisateur.dart';
import '../composants/texte_juridique.dart';
import '../donnees/modeles.dart';
import '../donnees/utilisateur.dart';
import '../etat/fournisseurs.dart';
import '../outils/application.dart';
import '../outils/sources.dart';
import '../outils/texte.dart';
import '../routes.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';

/// Consultation d'un article : texte, provenance, renvois, versions, note.
class EcranArticle extends ConsumerStatefulWidget {
  const EcranArticle({super.key, required this.code, required this.numero, this.requete});

  final String code;
  final String numero;

  /// Recherche d'origine : ses termes sont surlignés dans le texte.
  final String? requete;

  @override
  ConsumerState<EcranArticle> createState() => _EtatArticle();
}

class _EtatArticle extends ConsumerState<EcranArticle> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _noterConsultation());
  }

  @override
  void didUpdateWidget(EcranArticle ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.code != widget.code || ancien.numero != widget.numero) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _noterConsultation());
    }
  }

  void _noterConsultation() {
    if (!mounted) return;
    final article = ref.read(articleProvider((widget.code, widget.numero)));
    if (article == null) return;
    ref.read(baseUtilisateurProvider).noterConsultation(
          nature: Nature.article,
          reference: article.resume.reference,
          titre: article.resume.libelle,
          sousTitre: article.document.titreCourt,
        );
  }

  void _ouvrirArticle(ArticleResume a) => context.pushReplacement(Chemins.article(a.documentCode, a.numero));

  String _texteACopier(ArticleComplet a) {
    final paragraphes = analyserHtml(a.contenuHtml).map((p) => p.classe == 'bl' ? '• ${p.texte}' : p.texte);
    return [
      '${a.document.titreCourt} — ${a.resume.libelle}',
      '',
      ...paragraphes,
      '',
      'Source : ${a.document.reference}. Version : ${a.versionLibelle}. Statut : ${a.resume.statutLibelle}.',
      'Application non officielle. Seule la version publiée au Journal officiel fait foi.',
      signatureApplication,
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final article = ref.watch(articleProvider((widget.code, widget.numero)));
    if (article == null) {
      return Scaffold(
        appBar: barreApplication(context, titre: const Text('Article')),
        body: const VueIntrouvable(quoi: 'Article'),
      );
    }
    final termes = widget.requete == null ? const <String>[] : termesRecherche(widget.requete!);
    final renvois = <String, String>{
      for (final r in article.renvois) ...{r.texte: r.cible.numero, r.cible.numero: r.cible.numero},
    };
    final versions = article.nombreVersions > 1 ? ref.watch(paquetProvider).versions(article.resume.id) : const <VersionArticle>[];

    return CallbackShortcuts(
      bindings: {
        if (article.precedent != null)
          const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): () => _ouvrirArticle(article.precedent!),
        if (article.suivant != null)
          const SingleActivator(LogicalKeyboardKey.arrowRight, alt: true): () => _ouvrirArticle(article.suivant!),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: barreApplication(
            context,
            // Sur téléphone, le nom du texte figure au-dessus du titre de l'article.
            titre: MediaQuery.sizeOf(context).width < 600 ? const SizedBox.shrink() : Text(article.document.titreCourt),
            actions: [
              BoutonFavori(
                nature: Nature.article,
                reference: article.resume.reference,
                titre: article.resume.libelle,
                sousTitre: article.document.titreCourt,
              ),
              IconButton(
                tooltip: 'Copier le texte',
                icon: const Icon(Icons.copy_all_outlined),
                onPressed: () => copierTexte(context, _texteACopier(article), message: 'Article copié'),
              ),
              Builder(
                builder: (context) => IconButton(
                  tooltip: 'Partager',
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () => partagerTexte(context, _texteACopier(article), sujet: article.resume.libelle),
                ),
              ),
              IconButton(
                tooltip: 'Rechercher',
                onPressed: () => ouvrirRecherche(context),
                icon: const Icon(Icons.search),
              ),
            ],
          ),
          body: SelectionArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
              children: [
                Colonne(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _EnTeteArticle(article: article),
                      if (article.noteEditoriale != null) ...[
                        const SizedBox(height: 16),
                        _Avertissement(texte: article.noteEditoriale!),
                      ],
                      const SizedBox(height: 20),
                      TexteJuridique(
                        html: article.contenuHtml,
                        renvois: renvois,
                        termes: termes,
                        surRenvoi: (numero) => context.push(Chemins.article(article.document.code, numero)),
                      ),
                      if (article.renvois.isNotEmpty || article.citePar.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        _Renvois(article: article),
                      ],
                      const SizedBox(height: 20),
                      _Provenance(article: article),
                      if (versions.length > 1) ...[
                        const SizedBox(height: 16),
                        _Versions(versions: versions),
                      ],
                      const SizedBox(height: 16),
                      BlocNote(
                        nature: Nature.article,
                        reference: article.resume.reference,
                        titre: '${article.resume.libelle} (${article.document.titreCourt})',
                      ),
                      const SizedBox(height: 20),
                      _Navigation(article: article, ouvrir: _ouvrirArticle),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EnTeteArticle extends StatelessWidget {
  const _EnTeteArticle({required this.article});

  final ArticleComplet article;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          article.document.titreCourt,
          style: theme.textTheme.titleSmall!.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 2),
        Text(article.resume.libelle, style: theme.textTheme.displaySmall),
        const SizedBox(height: 8),
        Container(width: 48, height: 2, color: Couleurs.dore),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            BadgeStatut(statut: article.resume.statut, libelle: article.resume.statutLibelle),
            Text(article.versionLibelle, style: theme.textTheme.bodySmall),
          ],
        ),
      ],
    );
  }
}

class _Avertissement extends StatelessWidget {
  const _Avertissement({required this.texte});

  final String texte;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sombre = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: sombre ? const Color(0xFF2A2514) : Couleurs.dorePale,
        border: const Border(left: BorderSide(color: Couleurs.dore, width: 3)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 20, color: sombre ? Couleurs.dore : Couleurs.doreProfond),
          const SizedBox(width: 10),
          Expanded(child: Text(texte, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _Renvois extends StatelessWidget {
  const _Renvois({required this.article});

  final ArticleComplet article;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget puces(String titre, List<ArticleResume> articles) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titre, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in articles)
                    ActionChip(
                      label: Text(a.libelle),
                      onPressed: () => context.push(Chemins.article(a.documentCode, a.numero)),
                    ),
                ],
              ),
            ],
          ),
        );
    final vus = <int>{};
    final cibles = [for (final r in article.renvois) if (vus.add(r.cible.id)) r.cible];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        if (cibles.isNotEmpty) puces('Cet article renvoie à', cibles),
        if (article.citePar.isNotEmpty) puces('Cité par', article.citePar),
      ],
    );
  }
}

class _Provenance extends ConsumerWidget {
  const _Provenance({required this.article});

  final ArticleComplet article;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final paquet = ref.watch(paquetProvider);
    final source = lienDocumentOriginal(
      paquet,
      fichier: article.fichierSource,
      empreinte: article.empreinteSource,
      page: article.pagePdfDebut,
    );
    final pages = article.pagePdfDebut == null
        ? null
        : article.pagePdfFin == null || article.pagePdfFin == article.pagePdfDebut
            ? 'page ${article.pagePdfDebut}'
            : 'pages ${article.pagePdfDebut} à ${article.pagePdfFin}';
    final application = article.valableDu != null
        ? 'Depuis le ${formatDateIso(article.valableDu)}${article.valableAu == null ? '' : ' jusqu\'au ${formatDateIso(article.valableAu)}'}'
        : 'Non précisée dans la source';

    TableRow ligne(String libelle, String valeur) => TableRow(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Text(libelle, style: theme.textTheme.bodySmall),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Text(valeur, style: theme.textTheme.bodyMedium),
            ),
          ],
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Provenance', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Table(
              columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
              defaultVerticalAlignment: TableCellVerticalAlignment.top,
              children: [
                ligne('Texte  ', article.document.reference),
                ligne('Version  ', article.versionLibelle),
                ligne('Statut  ', '${article.resume.statutLibelle} : ${BadgeStatut.explication(article.resume.statut)}'),
                ligne('Application  ', application),
                if (article.fichierSource != null)
                  ligne('Fichier source  ', [article.fichierSource!, ?pages].join(', ')),
                if (article.pageImprimeeDebut != null)
                  ligne('Page imprimée  ', '${article.pageImprimeeDebut}'),
                if (article.empreinteSource != null)
                  ligne('Empreinte  ', 'SHA-256 ${article.empreinteSource!.substring(0, 16)}…'),
              ],
            ),
            if (source != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: TextButton.icon(
                  onPressed: () => launchUrl(source.adresse, mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: Text(source.libelle),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Versions extends StatelessWidget {
  const _Versions({required this.versions});

  final List<VersionArticle> versions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: const Icon(Icons.history),
        title: Text('Historique des versions (${versions.length})', style: theme.textTheme.titleMedium),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          for (final v in versions.reversed) ...[
            const Divider(),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(v.libelle, style: theme.textTheme.titleSmall),
                BadgeStatut(statut: v.statut, libelle: v.statutLibelle),
                if (v.courante) Text('Version affichée', style: theme.textTheme.bodySmall),
              ],
            ),
            if (v.fichierSource != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  [v.fichierSource!, if (v.pagePdfDebut != null) 'page ${v.pagePdfDebut}'].join(', '),
                  style: theme.textTheme.bodySmall,
                ),
              ),
            if (!v.courante) ...[
              const SizedBox(height: 8),
              TexteJuridique(html: v.contenuHtml),
            ],
          ],
        ],
      ),
    );
  }
}

class _Navigation extends StatelessWidget {
  const _Navigation({required this.article, required this.ouvrir});

  final ArticleComplet article;
  final void Function(ArticleResume) ouvrir;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (article.precedent != null)
          Expanded(
            child: Tooltip(
              message: 'Alt+←',
              child: OutlinedButton.icon(
                onPressed: () => ouvrir(article.precedent!),
                icon: const Icon(Icons.chevron_left),
                label: Text(article.precedent!.libelle, overflow: TextOverflow.ellipsis),
              ),
            ),
          )
        else
          const Spacer(),
        const SizedBox(width: 12),
        if (article.suivant != null)
          Expanded(
            child: Tooltip(
              message: 'Alt+→',
              child: OutlinedButton(
                onPressed: () => ouvrir(article.suivant!),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(child: Text(article.suivant!.libelle, overflow: TextOverflow.ellipsis)),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          )
        else
          const Spacer(),
      ],
    );
  }
}

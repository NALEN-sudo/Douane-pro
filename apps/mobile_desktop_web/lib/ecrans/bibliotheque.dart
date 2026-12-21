import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../composants/badge_statut.dart';
import '../composants/coquille.dart';
import '../composants/etats.dart';
import '../composants/liens_utilisateur.dart';
import '../composants/texte_surligne.dart';
import '../donnees/utilisateur.dart';
import '../etat/fournisseurs.dart';
import '../outils/texte.dart';
import '../routes.dart';
import '../theme/theme.dart';
import 'textes.dart' show libelleType;

String _libelleDroits(String droits) => switch (droits) {
      'texte_officiel' => 'Texte officiel publié (reproduction libre des textes juridiques)',
      'texte_juridique_international' => 'Texte juridique international : conditions de reproduction à vérifier',
      'reference_seulement' => 'Publication sous droits réservés : seul le lien vers la source est fourni',
      _ => droits,
    };

/// Fiche d'un document de la bibliothèque et liste de ses pages.
class EcranDocumentBibliotheque extends ConsumerStatefulWidget {
  const EcranDocumentBibliotheque({super.key, required this.code});

  final String code;

  @override
  ConsumerState<EcranDocumentBibliotheque> createState() => _EtatDocument();
}

class _EtatDocument extends ConsumerState<EcranDocumentBibliotheque> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final doc = ref.read(paquetProvider).documentBibliotheque(widget.code);
      if (doc == null) return;
      ref.read(baseUtilisateurProvider).noterConsultation(
            nature: Nature.document,
            reference: doc.code,
            titre: doc.titre,
            sousTitre: libelleType(doc.type),
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    final paquet = ref.watch(paquetProvider);
    final doc = paquet.documentBibliotheque(widget.code);
    if (doc == null) {
      return Scaffold(appBar: barreApplication(context, titre: const Text('Document')), body: const VueIntrouvable(quoi: 'Document'));
    }
    final pages = paquet.pages(doc.code);
    final theme = Theme.of(context);
    final url = doc.urlSource == null ? null : Uri.tryParse(doc.urlSource!);

    TableRow ligne(String libelle, String valeur) => TableRow(
          children: [
            Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Text(libelle, style: theme.textTheme.bodySmall)),
            Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Text(valeur, style: theme.textTheme.bodyMedium)),
          ],
        );

    return Scaffold(
      appBar: barreApplication(
        context,
        titre: Text(libelleType(doc.type)),
        actions: [
          BoutonFavori(nature: Nature.document, reference: doc.code, titre: doc.titre, sousTitre: libelleType(doc.type)),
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
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  children: [BadgeStatut(statut: doc.statut, libelle: doc.statutLibelle)],
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Table(
                          columnWidths: const {0: IntrinsicColumnWidth(), 1: FlexColumnWidth()},
                          children: [
                            ligne('Référence  ', doc.reference),
                            if (doc.date != null) ligne('Date  ', formatDateIso(doc.date)),
                            ligne('Droits  ', _libelleDroits(doc.droits)),
                            if (doc.fichier != null)
                              ligne(
                                'Fichier  ',
                                [doc.fichier!, if (doc.nombrePages != null) '${doc.nombrePages} pages'].join(', '),
                              ),
                            if (doc.empreinte != null) ligne('Empreinte  ', 'SHA-256 ${doc.empreinte!.substring(0, 16)}…'),
                          ],
                        ),
                        if (doc.notes != null) ...[
                          const SizedBox(height: 8),
                          Text(doc.notes!, style: theme.textTheme.bodySmall),
                        ],
                        if (url != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: TextButton.icon(
                              onPressed: () => launchUrl(url, mode: LaunchMode.externalApplication),
                              icon: const Icon(Icons.open_in_new, size: 18),
                              label: Text('Ouvrir la source (${url.host})'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (doc.referenceSeulement)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: VueMessage(
                      icone: Icons.lock_outline,
                      titre: 'Texte non reproduit',
                      message: 'Cette publication est protégée par des droits de reproduction : '
                          'consultez-la à sa source.',
                    ),
                  )
                else ...[
                  TitreRubrique('Pages (${pages.length})'),
                  if (pages.isEmpty)
                    const Text('Aucune page de texte disponible pour ce document.')
                  else
                    Card(
                      child: Column(
                        children: [
                          for (final (i, p) in pages.indexed) ...[
                            if (i > 0) const Divider(),
                            ListTile(
                              leading: SizedBox(
                                width: 40,
                                child: Text(
                                  '${p.numero}',
                                  style: theme.textTheme.titleSmall!.copyWith(fontFeatures: Polices.chiffresTabulaires),
                                ),
                              ),
                              title: Text(
                                p.debut.isEmpty ? '(page sans texte)' : p.debut,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium,
                              ),
                              subtitle: p.ocr ? const Text('Texte lu par reconnaissance de caractères') : null,
                              onTap: () => context.push(Chemins.pageBibliotheque(doc.code, p.numero)),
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

/// Texte d'une page d'un document de la bibliothèque.
class EcranPageBibliotheque extends ConsumerWidget {
  const EcranPageBibliotheque({super.key, required this.code, required this.page, this.requete});

  final String code;
  final int page;
  final String? requete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(paquetProvider).page(code, page);
    if (p == null) {
      return Scaffold(appBar: barreApplication(context, titre: const Text('Page')), body: const VueIntrouvable(quoi: 'Page'));
    }
    final theme = Theme.of(context);
    final termes = requete == null ? const <String>[] : termesRecherche(requete!);
    void aller(int numero) => context.pushReplacement(Chemins.pageBibliotheque(code, numero, requete: requete));

    return CallbackShortcuts(
      bindings: {
        if (p.precedente != null) const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): () => aller(p.precedente!),
        if (p.suivante != null) const SingleActivator(LogicalKeyboardKey.arrowRight, alt: true): () => aller(p.suivante!),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: barreApplication(
            context,
            titre: Text('Page ${p.numero}'),
            actions: [
              BoutonFavori(
                nature: Nature.page,
                reference: '$code/${p.numero}',
                titre: '${p.document.titre}, page ${p.numero}',
                sousTitre: libelleType(p.document.type),
              ),
              IconButton(
                tooltip: 'Copier le texte',
                icon: const Icon(Icons.copy_all_outlined),
                onPressed: () => copierTexte(
                  context,
                  '${p.document.titre}, page ${p.numero}\n\n${p.texte}\n\nSource : ${p.document.reference}.',
                ),
              ),
            ],
          ),
          body: SelectionArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
              children: [
                Colonne(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(p.document.titre, style: theme.textTheme.titleLarge),
                      const SizedBox(height: 6),
                      Text(p.document.reference, style: theme.textTheme.bodySmall),
                      if (p.ocr) ...[
                        const SizedBox(height: 12),
                        Text(
                          'Texte lu par reconnaissance de caractères'
                          '${p.confianceOcr == null ? '' : ' (confiance ${p.confianceOcr!.round()} %)'}'
                          ' : non relu, à vérifier contre le document.',
                          style: theme.textTheme.bodySmall!.copyWith(color: theme.colorScheme.error),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Text.rich(
                        TextSpan(
                          style: theme.textTheme.bodyLarge!.copyWith(fontFamily: Polices.lecture, height: 1.55),
                          children: segmentsSurlignes(p.texte, termes, styleSurlignage(context)),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          if (p.precedente != null)
                            OutlinedButton.icon(
                              onPressed: () => aller(p.precedente!),
                              icon: const Icon(Icons.chevron_left),
                              label: Text('Page ${p.precedente}'),
                            ),
                          const Spacer(),
                          if (p.suivante != null)
                            OutlinedButton(
                              onPressed: () => aller(p.suivante!),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [Text('Page ${p.suivante}'), const Icon(Icons.chevron_right)],
                              ),
                            ),
                        ],
                      ),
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

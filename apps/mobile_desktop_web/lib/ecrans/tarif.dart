import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../composants/badge_statut.dart';
import '../composants/coquille.dart';
import '../composants/etats.dart';
import '../composants/liens_utilisateur.dart';
import '../donnees/modeles.dart';
import '../donnees/utilisateur.dart';
import '../etat/fournisseurs.dart';
import '../outils/application.dart';
import '../outils/texte.dart';
import '../routes.dart';
import '../theme/couleurs.dart';
import '../theme/theme.dart';

/// Valeur d'une taxe pour l'affichage : taux décimal, « Exonéré », ou valeur imprimée.
String valeurAffichee(ValeurTaxe v) {
  if (v.exonere) return 'Exonéré';
  final taux = v.tauxPourcent;
  if (taux != null) return formatTauxDecimal(taux);
  return v.valeurImprimee;
}

/// Nomenclature tarifaire : sections et chapitres du tarif, légende des colonnes.
class EcranTarif extends ConsumerStatefulWidget {
  const EcranTarif({super.key});

  @override
  ConsumerState<EcranTarif> createState() => _EtatTarif();
}

class _EtatTarif extends ConsumerState<EcranTarif> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _chercher() {
    final saisie = _code.text.trim();
    if (saisie.isEmpty) return;
    final fiche = chiffresCode(saisie) == null ? null : ref.read(paquetProvider).fiche(saisie);
    if (fiche != null && !fiche.ligne.estPosition) {
      context.push(Chemins.ficheTarif(fiche.ligne.code));
    } else {
      context.push('/recherche?q=${Uri.encodeQueryComponent(saisie)}&dans=${Categorie.tarif.name}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final paquet = ref.watch(paquetProvider);
    final version = paquet.versionTarif();
    final sections = ref.watch(sectionsTarifProvider);
    final taxes = paquet.typesTaxes();

    return Scaffold(
      appBar: barreApplication(
        context,
        titre: const Text('Tarif'),
        actions: [
          IconButton(tooltip: 'Rechercher', onPressed: () => ouvrirRecherche(context), icon: const Icon(Icons.search)),
        ],
      ),
      body: version == null
          ? const VueMessage(icone: Icons.inventory_2_outlined, titre: 'Aucun tarif dans les données installées')
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                Colonne(
                  largeur: 860,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(version.titre, style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          BadgeStatut(statut: version.statut, libelle: version.statutLibelle),
                          Text(
                            '${formatEntier(paquet.nombreLignesTarifaires())} lignes tarifaires',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                      if (version.notes != null) ...[
                        const SizedBox(height: 10),
                        Text(version.notes!, style: theme.textTheme.bodySmall),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _code,
                              textInputAction: TextInputAction.search,
                              onSubmitted: (_) => _chercher(),
                              decoration: decorationChamp(
                                context,
                                indication: 'Code SH (0101.21.00.00) ou désignation',
                                icone: Icons.qr_code_2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(height: 52, child: FilledButton(onPressed: _chercher, child: const Text('Chercher'))),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: ExpansionTile(
                          shape: const Border(),
                          collapsedShape: const Border(),
                          leading: const Icon(Icons.view_column_outlined),
                          title: Text('Colonnes du tarif', style: theme.textTheme.titleMedium),
                          subtitle: Text(taxes.map((t) => t.code).join(' · '), style: theme.textTheme.bodySmall),
                          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          children: [for (final t in taxes) _LegendeTaxe(taxe: t)],
                        ),
                      ),
                      const TitreRubrique('Sections et chapitres'),
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            for (final (i, s) in sections.indexed) ...[
                              if (i > 0) const Divider(),
                              ExpansionTile(
                                shape: const Border(),
                                collapsedShape: const Border(),
                                title: Text('Section ${s.romain}', style: theme.textTheme.titleMedium),
                                subtitle: Text(titreLisible(s.titre), style: theme.textTheme.bodyMedium),
                                children: [
                                  for (final c in s.chapitres)
                                    ListTile(
                                      leading: SizedBox(
                                        width: 36,
                                        child: Text(
                                          c.numeroAffiche,
                                          style: theme.textTheme.titleSmall!.copyWith(
                                            fontFeatures: Polices.chiffresTabulaires,
                                          ),
                                        ),
                                      ),
                                      title: Text(c.titre),
                                      trailing: const Icon(Icons.chevron_right),
                                      onTap: () => context.push(Chemins.chapitre(c.numero)),
                                    ),
                                ],
                              ),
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

class _LegendeTaxe extends StatelessWidget {
  const _LegendeTaxe({required this.taxe});

  final TypeTaxe taxe;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 48, child: Text(taxe.code, style: theme.textTheme.titleSmall)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${taxe.libelle}${taxe.flux == 'sortie' ? ' (à la sortie)' : ''}',
                      style: theme.textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                    ),
                    if (taxe.statut == 'a_verifier') BadgeStatut(statut: taxe.statut, libelle: 'À vérifier'),
                  ],
                ),
                if (taxe.note != null) Text(taxe.note!, style: theme.textTheme.bodySmall),
                if (taxe.sources.isNotEmpty)
                  Text('Sources : ${taxe.sources.join(' ; ')}', style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Positions et lignes tarifaires d'un chapitre.
class EcranChapitre extends ConsumerWidget {
  const EcranChapitre({super.key, required this.numero});

  final int numero;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chapitre = ref.watch(paquetProvider).chapitre(numero);
    if (chapitre == null) {
      return Scaffold(appBar: barreApplication(context, titre: const Text('Chapitre')), body: const VueIntrouvable(quoi: 'Chapitre'));
    }
    final lignes = ref.watch(lignesChapitreProvider(numero));
    final theme = Theme.of(context);

    final elements = <Widget>[];
    String? parents;
    for (final l in lignes) {
      if (l.estPosition) {
        parents = null;
        elements.add(Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 64,
                child: Text(l.code, style: theme.textTheme.titleSmall!.copyWith(fontFeatures: Polices.chiffresTabulaires)),
              ),
              Expanded(child: Text(l.libelle, style: theme.textTheme.titleSmall)),
            ],
          ),
        ));
        continue;
      }
      final groupe = l.libellesParents.join(' › ');
      if (groupe.isNotEmpty && groupe != parents) {
        elements.add(Padding(
          padding: const EdgeInsets.fromLTRB(80, 8, 16, 2),
          child: Text(groupe, style: theme.textTheme.bodySmall!.copyWith(fontStyle: FontStyle.italic)),
        ));
      }
      parents = groupe;
      elements.add(_LigneChapitre(ligne: l));
    }

    return Scaffold(
      appBar: barreApplication(
        context,
        titre: Text('Chapitre ${chapitre.numeroAffiche}'),
        actions: [
          IconButton(tooltip: 'Rechercher', onPressed: () => ouvrirRecherche(context), icon: const Icon(Icons.search)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(8, 16, 8, 32),
        children: [
          Colonne(
            largeur: 960,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (chapitre.sectionRomain != null)
                        Text(
                          'Section ${chapitre.sectionRomain} · ${titreLisible(chapitre.sectionTitre ?? '')}',
                          style: theme.textTheme.bodySmall,
                        ),
                      const SizedBox(height: 4),
                      Text(chapitre.titre, style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 4),
                      Text(
                        'Valeurs du TEC tel que publié${chapitre.pagePdf == null ? '' : ' (à partir de la page ${chapitre.pagePdf} du PDF)'}. '
                        'Colonne de droite : droit de douane (DD) imprimé.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (chapitre.notes != null || chapitre.sectionNotes != null) ...[
                  const SizedBox(height: 12),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: ExpansionTile(
                      shape: const Border(),
                      collapsedShape: const Border(),
                      leading: const Icon(Icons.sticky_note_2_outlined),
                      title: Text('Notes de section et de chapitre', style: theme.textTheme.titleMedium),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (chapitre.sectionNotes != null) ...[
                          Text('Section ${chapitre.sectionRomain ?? ''}', style: theme.textTheme.titleSmall),
                          const SizedBox(height: 4),
                          SelectableText(chapitre.sectionNotes!, style: theme.textTheme.bodyMedium),
                          const SizedBox(height: 12),
                        ],
                        if (chapitre.notes != null) ...[
                          Text('Chapitre ${chapitre.numeroAffiche}', style: theme.textTheme.titleSmall),
                          const SizedBox(height: 4),
                          SelectableText(chapitre.notes!, style: theme.textTheme.bodyMedium),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                ...elements,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LigneChapitre extends StatelessWidget {
  const _LigneChapitre({required this.ligne});

  final LigneTarif ligne;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chiffres = theme.textTheme.bodyMedium!.copyWith(fontFeatures: Polices.chiffresTabulaires);
    return InkWell(
      onTap: () => context.push(Chemins.ficheTarif(ligne.code)),
      child: Container(
        // Cible tactile d'au moins 48 points (accessibilité).
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 112, child: Text(ligne.code, style: chiffres.copyWith(fontWeight: FontWeight.w600))),
            Expanded(child: Text(ligne.libelle, style: theme.textTheme.bodyMedium)),
            const SizedBox(width: 12),
            SizedBox(
              width: 56,
              child: Text(
                ligne.droitDeDouane ?? '',
                textAlign: TextAlign.right,
                style: chiffres,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fiche marchandise : désignation, classement, droits et taxes imprimés, source.
class EcranFicheTarif extends ConsumerStatefulWidget {
  const EcranFicheTarif({super.key, required this.code});

  final String code;

  @override
  ConsumerState<EcranFicheTarif> createState() => _EtatFiche();
}

class _EtatFiche extends ConsumerState<EcranFicheTarif> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final fiche = ref.read(paquetProvider).fiche(widget.code);
      if (fiche == null) return;
      ref.read(baseUtilisateurProvider).noterConsultation(
            nature: Nature.tarif,
            reference: fiche.ligne.code,
            titre: '${fiche.ligne.code} — ${fiche.ligne.libelle}',
            sousTitre: fiche.ligne.libellePosition,
          );
    });
  }

  String _texteACopier(FicheTarif f) => [
        '${f.ligne.code} — ${f.ligne.libelle}',
        if (f.ligne.libellePosition != null) 'Position ${f.ligne.position} : ${f.ligne.libellePosition}',
        for (final v in f.valeurs) '${v.taxe.code} (${v.taxe.libelle}) : ${v.valeurImprimee}',
        'Source : ${f.version?.titre ?? 'tarif'}${f.ligne.pagePdf == null ? '' : ', page ${f.ligne.pagePdf}'}. '
            'Statut : ${f.version?.statutLibelle ?? BadgeStatut.libelleDe(f.ligne.statut)}.',
        'Application non officielle. Seule la version publiée au Journal officiel fait foi.',
        signatureApplication,
      ].join('\n');

  @override
  Widget build(BuildContext context) {
    final fiche = ref.watch(paquetProvider).fiche(widget.code);
    if (fiche == null) {
      return Scaffold(
        appBar: barreApplication(context, titre: const Text('Ligne tarifaire')),
        body: const VueIntrouvable(quoi: 'Code tarifaire'),
      );
    }
    final l = fiche.ligne;
    final theme = Theme.of(context);
    final chiffres = Polices.chiffresTabulaires;

    return Scaffold(
      appBar: barreApplication(
        context,
        titre: const Text('Fiche marchandise'),
        actions: [
          BoutonFavori(nature: Nature.tarif, reference: l.code, titre: '${l.code} — ${l.libelle}', sousTitre: l.libellePosition),
          IconButton(
            tooltip: 'Copier',
            icon: const Icon(Icons.copy_all_outlined),
            onPressed: () => copierTexte(context, _texteACopier(fiche), message: 'Fiche copiée'),
          ),
        ],
      ),
      body: SelectionArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
          children: [
            Colonne(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l.code,
                    style: theme.textTheme.displaySmall!.copyWith(fontFeatures: chiffres),
                  ),
                  const SizedBox(height: 8),
                  Container(width: 48, height: 2, color: Couleurs.dore),
                  const SizedBox(height: 12),
                  Text(l.libelle, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 12),
                  if (l.libellePosition != null)
                    Text('Position ${l.position} : ${l.libellePosition}', style: theme.textTheme.bodyLarge),
                  if (l.libellesParents.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(l.libellesParents.join(' › '), style: theme.textTheme.bodyMedium),
                    ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () => context.push(Chemins.chapitre(fiche.chapitre.numero)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        'Chapitre ${fiche.chapitre.numeroAffiche} — ${fiche.chapitre.titre}',
                        style: theme.textTheme.bodyMedium!.copyWith(
                          color: theme.colorScheme.primary,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 16,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      BadgeStatut(statut: l.statut, libelle: BadgeStatut.libelleDe(l.statut)),
                      if (l.unite != null) Text('Unité : ${l.unite}', style: theme.textTheme.bodyMedium),
                      if (l.categorie != null) Text('Catégorie : ${l.categorie}', style: theme.textTheme.bodyMedium),
                    ],
                  ),
                  const TitreRubrique('Droits et taxes imprimés'),
                  Card(
                    child: Column(
                      children: [
                        for (final (i, v) in fiche.valeurs.indexed) ...[
                          if (i > 0) const Divider(),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(width: 48, child: Text(v.taxe.code, style: theme.textTheme.titleSmall)),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${v.taxe.libelle}${v.taxe.flux == 'sortie' ? ' (à la sortie)' : ''}',
                                        style: theme.textTheme.bodyMedium,
                                      ),
                                      if (v.note != null) Text(v.note!, style: theme.textTheme.bodySmall),
                                      if (v.taxe.statut == 'a_verifier' && v.taxe.note != null)
                                        Text(v.taxe.note!, style: theme.textTheme.bodySmall),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      valeurAffichee(v),
                                      style: theme.textTheme.titleMedium!.copyWith(fontFeatures: chiffres),
                                    ),
                                    if (!v.exonere && v.tauxPourcent != null && v.valeurImprimee != valeurAffichee(v))
                                      Text('imprimé « ${v.valeurImprimee} »', style: theme.textTheme.bodySmall),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Valeurs telles qu\'imprimées dans le tarif publié par la DGD'
                    '${l.pagePdf == null ? '' : ' (page ${l.pagePdf} du PDF)'}, '
                    'à confirmer contre les textes en vigueur (loi de finances, notes circulaires).',
                    style: theme.textTheme.bodySmall,
                  ),
                  _TauxDates(code: l.code),
                  if (ref.watch(paquetProvider).fiscaliteDisponible && !l.estPosition) ...[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () => context.push(Chemins.calculateur(code: l.code)),
                      icon: const Icon(Icons.calculate_outlined),
                      label: const Text('Estimer les droits et taxes'),
                    ),
                  ],
                  const SizedBox(height: 16),
                  BlocNote(nature: Nature.tarif, reference: l.code, titre: '${l.code} — ${l.libelle}'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Taux de la ligne selon les règles datées (notes circulaires) : quand une
/// note modifie un taux du tarif, la valeur en vigueur à la date du jour est
/// signalée, avec sa source.
class _TauxDates extends ConsumerWidget {
  const _TauxDates({required this.code});

  final String code;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paquet = ref.watch(paquetProvider);
    final d = DateTime.now();
    final jour = '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final taux = paquet.tauxDates(code, jour);
    // seulement les droits touchés par une liste datée (DD 2024, TAI, TCP)
    final sigles = {for (final t in taux) if (t.debut != null || t.fin != null) t.sigle};
    final affiches = [for (final t in taux) if (sigles.contains(t.sigle)) t];
    if (affiches.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    String periode(TauxDate t) {
      if (t.debut == null && t.fin == null) return 'Tarif imprimé, sans date';
      if (t.debut != null && t.fin != null) return 'Du ${formatDateIso(t.debut)} au ${formatDateIso(t.fin)}';
      if (t.debut != null) return 'À partir du ${formatDateIso(t.debut)}';
      return 'Jusqu\'au ${formatDateIso(t.fin)}';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TitreRubrique('Taux selon les textes datés'),
        Card(
          child: Column(
            children: [
              for (final (i, t) in affiches.indexed) ...[
                if (i > 0) const Divider(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 48, child: Text(t.sigle, style: theme.textTheme.titleSmall)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(periode(t), style: theme.textTheme.bodyMedium),
                            Text(t.source, style: theme.textTheme.bodySmall),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                BadgeStatut(statut: t.statut, libelle: BadgeStatut.libelleDe(t.statut)),
                                Text(
                                  t.enVigueur ? 'Applicable aujourd\'hui' : 'Non applicable aujourd\'hui',
                                  style: theme.textTheme.labelMedium,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        t.valeur,
                        style: theme.textTheme.titleMedium!.copyWith(fontFeatures: Polices.chiffresTabulaires),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'À dates égales, la note circulaire prime sur le tarif imprimé. Le calculateur applique la règle en vigueur '
            'à la date de la déclaration.',
            style: theme.textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}


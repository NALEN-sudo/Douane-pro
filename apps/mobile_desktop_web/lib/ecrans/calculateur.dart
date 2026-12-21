import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../calcul/moteur.dart';
import '../calcul/referentiel.dart';
import '../composants/badge_statut.dart';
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

/// Calculateur douanier (module 09) : estimation des droits et taxes d'une
/// déclaration, hors connexion, avec les règles datées du paquet de données.
/// Le résultat est une estimation, jamais une liquidation officielle.
class EcranCalculateur extends ConsumerStatefulWidget {
  const EcranCalculateur({super.key, this.codeInitial, this.simulationId});

  /// Code tarifaire du premier article (depuis une fiche marchandise).
  final String? codeInitial;

  /// Simulation enregistrée à rouvrir.
  final int? simulationId;

  @override
  ConsumerState<EcranCalculateur> createState() => _EtatCalculateur();
}

String _aujourdhui() {
  final d = DateTime.now();
  return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

class _SaisieArticle {
  _SaisieArticle({String code = ''}) : code = TextEditingController(text: code);

  final TextEditingController code;
  final fob = TextEditingController();
  final fret = TextEditingController();
  final assurance = TextEditingController();
  final autres = TextEditingController();
  final poidsNet = TextEditingController();
  final quantite = TextEditingController();
  String devise = 'GNF';
  String regime = '4000';
  String codeAdditionnel = '000';

  Map<String, dynamic> versEntree() => {
        'code': code.text.trim(),
        'regime': regime,
        'code_additionnel': codeAdditionnel,
        'devise': devise,
        'fob': fob.text.trim(),
        if (fret.text.trim().isNotEmpty) 'fret': fret.text.trim(),
        if (assurance.text.trim().isNotEmpty) 'assurance': assurance.text.trim(),
        if (autres.text.trim().isNotEmpty) 'autres_frais': autres.text.trim(),
        if (poidsNet.text.trim().isNotEmpty) 'poids_net': poidsNet.text.trim(),
        if (quantite.text.trim().isNotEmpty) 'quantite': quantite.text.trim(),
      };

  factory _SaisieArticle.depuis(Map<String, dynamic> a) {
    final s = _SaisieArticle(code: (a['code'] ?? '').toString());
    s.fob.text = (a['fob'] ?? '').toString();
    s.fret.text = (a['fret'] ?? '').toString();
    s.assurance.text = (a['assurance'] ?? '').toString();
    s.autres.text = (a['autres_frais'] ?? '').toString();
    s.poidsNet.text = (a['poids_net'] ?? '').toString();
    s.quantite.text = (a['quantite'] ?? '').toString();
    s.devise = (a['devise'] ?? 'GNF').toString();
    s.regime = (a['regime'] ?? '4000').toString();
    s.codeAdditionnel = (a['code_additionnel'] ?? '000').toString();
    return s;
  }

  void dispose() {
    for (final c in [code, fob, fret, assurance, autres, poidsNet, quantite]) {
      c.dispose();
    }
  }
}

class _SaisieDevise {
  _SaisieDevise({String code = '', String taux = ''})
      : code = TextEditingController(text: code),
        taux = TextEditingController(text: taux);

  final TextEditingController code;
  final TextEditingController taux;

  void dispose() {
    code.dispose();
    taux.dispose();
  }
}

class _EtatCalculateur extends ConsumerState<EcranCalculateur> {
  String _date = _aujourdhui();
  final List<_SaisieDevise> _devises = [];
  final List<_SaisieArticle> _articles = [];
  ResultatCalcul? _resultat;
  Map<String, dynamic>? _entree;
  SimulationEnregistree? _simulation;
  bool _enregistree = false;
  final _cleResultat = GlobalKey();

  @override
  void initState() {
    super.initState();
    _articles.add(_SaisieArticle(code: widget.codeInitial ?? ''));
    if (widget.simulationId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _ouvrirSimulation(widget.simulationId!));
    }
  }

  /// Les contrôleurs retirés sont libérés après l'image suivante : le champ qui
  /// les utilise est encore monté pendant la reconstruction.
  void _libererPlusTard(Iterable<void Function()> liberations) {
    final l = liberations.toList();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final f in l) {
        f();
      }
    });
  }

  @override
  void dispose() {
    for (final a in _articles) {
      a.dispose();
    }
    for (final d in _devises) {
      d.dispose();
    }
    super.dispose();
  }

  Future<void> _ouvrirSimulation(int id) async {
    final s = await ref.read(baseUtilisateurProvider).simulation(id);
    if (!mounted || s == null) return;
    final entree = jsonDecode(s.entree) as Map<String, dynamic>;
    _libererPlusTard([for (final a in _articles) a.dispose, for (final d in _devises) d.dispose]);
    setState(() {
      _simulation = s;
      _enregistree = true;
      _date = (entree['date'] ?? _aujourdhui()).toString();
      _articles
        ..clear()
        ..addAll([for (final a in entree['articles'] as List) _SaisieArticle.depuis((a as Map).cast<String, dynamic>())]);
      _devises
        ..clear()
        ..addAll([
          for (final e in ((entree['taux_de_change'] as Map?) ?? const {}).entries)
            _SaisieDevise(code: e.key.toString(), taux: e.value.toString()),
        ]);
      _entree = entree;
      _resultat = ResultatCalcul.depuisJson(jsonDecode(s.resultat) as Map<String, dynamic>);
    });
  }

  List<String> get _codesDevises => [
        'GNF',
        for (final d in _devises)
          if (RegExp(r'^[A-Za-z]{3}$').hasMatch(d.code.text.trim()) && d.code.text.trim().toUpperCase() != 'GNF')
            d.code.text.trim().toUpperCase(),
      ];

  void _calculer() {
    FocusScope.of(context).unfocus();
    final entree = <String, dynamic>{
      'date': _date,
      'taux_de_change': {
        for (final d in _devises)
          if (d.code.text.trim().isNotEmpty) d.code.text.trim().toUpperCase(): d.taux.text.trim(),
      },
      'articles': [for (final a in _articles) a.versEntree()],
    };
    final resultat = calculer(entree, ref.read(paquetProvider).referentielFiscal());
    setState(() {
      _entree = entree;
      _resultat = resultat;
      _enregistree = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _cleResultat.currentContext;
      if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 250));
    });
  }

  Future<void> _choisirDate() async {
    final actuelle = DateTime.tryParse(_date) ?? DateTime.now();
    final choisie = await showDatePicker(
      context: context,
      initialDate: actuelle,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Date de la déclaration',
    );
    if (choisie == null) return;
    setState(() {
      _date = '${choisie.year.toString().padLeft(4, '0')}-${choisie.month.toString().padLeft(2, '0')}-'
          '${choisie.day.toString().padLeft(2, '0')}';
    });
  }

  String _titreSimulation() {
    final codes = [for (final a in _articles) normaliserCode(a.code.text) ?? a.code.text.trim()];
    return codes.length == 1 ? codes.first : '${codes.first} et ${codes.length - 1} autre${codes.length > 2 ? 's' : ''}';
  }

  Future<void> _enregistrer() async {
    final r = _resultat;
    final e = _entree;
    if (r == null || e == null) return;
    await ref.read(baseUtilisateurProvider).enregistrerSimulation(
          titre: _titreSimulation(),
          dateDeclaration: (e['date'] ?? '').toString(),
          entree: jsonEncode(e),
          resultat: jsonEncode(r.toJson()),
          statut: r.statut,
          total: r.totalDroitsTaxes,
          referentiel: r.referentiel,
        );
    if (!mounted) return;
    setState(() => _enregistree = true);
    afficherMessage(context, 'Simulation enregistrée');
  }

  Future<void> _exporterCsv() async {
    final r = _resultat;
    if (r == null) return;
    final csv = resultatEnCsv(r);
    final nom = 'estimation-droits-${r.date ?? _date}.csv';
    final boite = context.findRenderObject() as RenderBox?;
    try {
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(Uint8List.fromList(utf8.encode('\uFEFF$csv')), mimeType: 'text/csv', name: nom)],
        subject: 'Estimation des droits et taxes',
        sharePositionOrigin: boite == null ? null : boite.localToGlobal(Offset.zero) & boite.size,
      ));
    } catch (_) {
      if (mounted) await copierTexte(context, csv, message: 'Partage indisponible : le tableau CSV a été copié');
    }
  }

  @override
  Widget build(BuildContext context) {
    final paquet = ref.watch(paquetProvider);
    final theme = Theme.of(context);
    if (!paquet.fiscaliteDisponible) {
      return Scaffold(
        appBar: barreApplication(context, titre: const Text('Calculateur')),
        body: const VueMessage(
          icone: Icons.calculate_outlined,
          titre: 'Calculateur indisponible',
          message: 'Le paquet de données installé ne contient pas encore les règles fiscales (version 2026.12.3 ou '
              'suivante nécessaire).',
        ),
      );
    }
    final regimes = paquet.regimesDouaniers();
    final r = _resultat;
    return Scaffold(
      appBar: barreApplication(
        context,
        titre: const Text('Calculateur'),
        actions: [
          if (r != null) ...[
            IconButton(
              tooltip: _enregistree ? 'Simulation enregistrée' : 'Enregistrer la simulation',
              icon: Icon(_enregistree ? Icons.bookmark_added : Icons.bookmark_add_outlined),
              onPressed: _enregistree ? null : _enregistrer,
            ),
            IconButton(tooltip: 'Exporter (CSV)', icon: const Icon(Icons.table_view_outlined), onPressed: _exporterCsv),
            IconButton(
              tooltip: 'Copier le détail',
              icon: const Icon(Icons.copy_all_outlined),
              onPressed: () => copierTexte(context, resultatEnTexte(r), message: 'Détail copié'),
            ),
          ],
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 48),
        children: [
          Colonne(
            largeur: 860,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _Avertissement(),
                if (_simulation != null) _BandeauSimulation(simulation: _simulation!),
                const TitreRubrique('Déclaration'),
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.event_outlined),
                        title: const Text('Date de la déclaration'),
                        subtitle: Text(formatDateIso(_date)),
                        trailing: const Icon(Icons.edit_calendar_outlined),
                        onTap: _choisirDate,
                      ),
                      const Divider(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Text('Taux de change', style: theme.textTheme.titleSmall),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'Francs guinéens pour une unité de devise, au taux publié par la BCRG le jour ouvrable '
                          'précédant l\'enregistrement de la déclaration (Code des douanes, art. 38).',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      for (final (i, d) in _devises.indexed)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 96,
                                child: TextField(
                                  controller: d.code,
                                  textCapitalization: TextCapitalization.characters,
                                  maxLength: 3,
                                  decoration: const InputDecoration(labelText: 'Devise', hintText: 'USD', counterText: ''),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  controller: d.taux,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(labelText: 'GNF pour 1 unité', hintText: '8650,25'),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Retirer cette devise',
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () {
                                  setState(() => _libererPlusTard([_devises.removeAt(i).dispose]));
                                },
                              ),
                            ],
                          ),
                        ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                          child: TextButton.icon(
                            onPressed: () => setState(() => _devises.add(_SaisieDevise())),
                            icon: const Icon(Icons.add),
                            label: const Text('Ajouter une devise'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                TitreRubrique('Articles (${_articles.length})'),
                for (final (i, a) in _articles.indexed)
                  _CarteArticle(
                    key: ObjectKey(a),
                    numero: i + 1,
                    saisie: a,
                    regimes: regimes,
                    devises: _codesDevises,
                    supprimer: _articles.length > 1
                        ? () => setState(() => _libererPlusTard([_articles.removeAt(i).dispose]))
                        : null,
                    modifie: () => setState(() {}),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _articles.add(_SaisieArticle())),
                    icon: const Icon(Icons.add),
                    label: const Text('Ajouter un article'),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _calculer,
                  icon: const Icon(Icons.calculate_outlined),
                  label: Text(r == null ? 'Calculer' : 'Recalculer'),
                ),
                if (r != null) ...[
                  const SizedBox(height: 8),
                  KeyedSubtree(key: _cleResultat, child: VueResultat(resultat: r)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Avertissement extends StatelessWidget {
  const _Avertissement();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sombre = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: sombre ? const Color(0xFF3A3118) : Couleurs.dorePale,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: sombre ? const Color(0xFFF1E2B0) : Couleurs.doreProfond),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Estimation, pas une liquidation officielle. Les règles appliquées viennent des textes réunis dans '
              'l\'application et restent « À vérifier » tant qu\'un expert ne les a pas validées : chaque montant '
              'indique sa source.',
              style: theme.textTheme.bodyMedium!.copyWith(color: sombre ? const Color(0xFFF1E2B0) : Couleurs.doreProfond),
            ),
          ),
        ],
      ),
    );
  }
}

class _BandeauSimulation extends StatelessWidget {
  const _BandeauSimulation({required this.simulation});

  final SimulationEnregistree simulation;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card(
        child: ListTile(
          leading: const Icon(Icons.history_outlined),
          title: Text('Simulation enregistrée le ${formatHorodatage(simulation.creeLe)}'),
          subtitle: Text(
            'Règles : ${simulation.referentiel}. « Recalculer » applique les règles du paquet installé à la même '
            'date de déclaration.',
          ),
        ),
      ),
    );
  }
}

class _CarteArticle extends ConsumerWidget {
  const _CarteArticle({
    super.key,
    required this.numero,
    required this.saisie,
    required this.regimes,
    required this.devises,
    required this.supprimer,
    required this.modifie,
  });

  final int numero;
  final _SaisieArticle saisie;
  final List<CodeRegime> regimes;
  final List<String> devises;
  final VoidCallback? supprimer;
  final VoidCallback modifie;

  Widget _champ(TextEditingController c, String libelle, {String? aide, String? suffixe}) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: libelle, helperText: aide, suffixText: suffixe),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paquet = ref.watch(paquetProvider);
    final theme = Theme.of(context);
    final code = normaliserCode(saisie.code.text);
    final ligne = code == null ? null : paquet.referentielFiscal().ligne(code);
    final jeux = paquet.regimesFiscaux(saisie.regime);
    if (jeux.isNotEmpty && !jeux.any((j) => j.codeAdditionnel == saisie.codeAdditionnel)) {
      saisie.codeAdditionnel = jeux.first.codeAdditionnel;
    }
    final jeu = jeux.where((j) => j.codeAdditionnel == saisie.codeAdditionnel).firstOrNull;
    if (!devises.contains(saisie.devise)) saisie.devise = 'GNF';
    final unite = saisie.devise;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('Article $numero', style: theme.textTheme.titleMedium)),
                if (supprimer != null)
                  IconButton(tooltip: 'Retirer l\'article $numero', icon: const Icon(Icons.delete_outline), onPressed: supprimer),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: saisie.code,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Code tarifaire (10 chiffres)',
                      hintText: '1902.11.00.00',
                      helperText: saisie.code.text.trim().isEmpty
                          ? null
                          : ligne == null
                              ? 'Code inconnu du tarif'
                              : '${ligne.code} — ${ligne.libelle}',
                      helperMaxLines: 2,
                    ),
                    onChanged: (_) => modifie(),
                  ),
                  if (ligne != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => context.push(Chemins.ficheTarif(ligne.code)),
                        child: const Text('Voir la fiche marchandise'),
                      ),
                    ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: regimes.any((r) => r.code == saisie.regime) ? saisie.regime : null,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Régime douanier'),
                    items: [
                      for (final r in regimes)
                        DropdownMenuItem(
                          value: r.code,
                          child: Text('${r.code} — ${r.libelle}', maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      saisie.regime = v;
                      modifie();
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('code-${saisie.regime}'),
                    initialValue: jeu?.codeAdditionnel,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Code additionnel'),
                    items: [
                      for (final j in jeux)
                        DropdownMenuItem(
                          value: j.codeAdditionnel,
                          child: Text('${j.codeAdditionnel} — ${j.libelle}', maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      saisie.codeAdditionnel = v;
                      modifie();
                    },
                  ),
                  if (jeu != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Droits dus : ${jeu.texte ?? '—'}${jeu.nature == 'particulier' ? ' (régime particulier, non calculé)' : ''}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('devise-${devises.join()}'),
                    initialValue: saisie.devise,
                    decoration: const InputDecoration(labelText: 'Devise des montants'),
                    items: [for (final d in devises) DropdownMenuItem(value: d, child: Text(d))],
                    onChanged: (v) {
                      if (v == null) return;
                      saisie.devise = v;
                      modifie();
                    },
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, c) {
                      final champs = [
                        _champ(saisie.fob, 'Valeur FOB', suffixe: unite),
                        _champ(saisie.fret, 'Fret', suffixe: unite),
                        _champ(saisie.assurance, 'Assurance', suffixe: unite),
                        _champ(saisie.autres, 'Autres frais', aide: 'Art. 31 du Code', suffixe: unite),
                        _champ(saisie.poidsNet, 'Poids net', suffixe: 'kg'),
                        _champ(saisie.quantite, 'Quantité', suffixe: ligne?.unite),
                      ];
                      final parLigne = c.maxWidth >= 600 ? 3 : (c.maxWidth >= 380 ? 2 : 1);
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final ch in champs)
                            SizedBox(width: (c.maxWidth - 12 * (parLigne - 1)) / parLigne, child: ch),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Résultat

const _libellesAssiette = {
  'valeur_douane': 'valeur en douane',
  'fob': 'valeur FOB',
  'valeur_douane_plus_droits': 'valeur en douane + droits',
  'poids_net_tonnes': 'poids net (t)',
  'quantite': 'quantité',
};

String _detailLigne(LigneCalcul l) {
  if (l.exonere) return 'Exonéré (tarif : « ex »)';
  final assiette = _libellesAssiette[l.assietteType] ?? l.assietteType ?? '';
  if (l.montantUnitaire != null) {
    return '${formatMontant(l.assiette)} ($assiette) × ${formatMontant(l.montantUnitaire)} GNF';
  }
  return '${formatMontant(l.assiette)} GNF ($assiette) × ${formatTauxDecimal(l.taux ?? '')}';
}

String _gnf(String? montant) => montant == null ? '—' : '${formatMontant(montant)} GNF';

class VueResultat extends StatelessWidget {
  const VueResultat({super.key, required this.resultat});

  final ResultatCalcul resultat;

  @override
  Widget build(BuildContext context) {
    final r = resultat;
    final theme = Theme.of(context);
    final chiffres = Polices.chiffresTabulaires;
    final reserves = [...r.avertissements];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TitreRubrique('Résultat'),
        _StatutCalcul(resultat: r),
        if (r.statut != 'bloque')
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _Total(libelle: 'Valeur en douane (ou FOB à l\'exportation)', montant: r.valeurTotale),
                  const SizedBox(height: 8),
                  _Total(libelle: 'Total des droits et taxes', montant: r.totalDroitsTaxes, fort: true),
                  const SizedBox(height: 8),
                  _Total(libelle: 'Coût total estimatif', montant: r.coutTotalEstimatif),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'Règles en vigueur le ${formatDateIso(r.date)} · ${r.referentiel}',
            style: theme.textTheme.bodySmall,
          ),
        ),
        for (final a in r.articles)
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Article ${a.numero}${a.code == null ? '' : ' · ${a.code}'}', style: theme.textTheme.titleMedium),
                  if (a.libelle != null) Text(a.libelle!, style: theme.textTheme.bodyMedium),
                  if (a.regime != null)
                    Text('Régime ${a.regime}, code additionnel ${a.codeAdditionnel}', style: theme.textTheme.bodySmall),
                  if (a.erreurs.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    for (final e in a.erreurs)
                      _LigneAlerte(icone: Icons.block, texte: messagesCalcul[e] ?? e, couleur: theme.colorScheme.error),
                  ] else ...[
                    const SizedBox(height: 4),
                    Text(
                      a.sens == 'sortie' ? 'Valeur FOB : ${_gnf(a.valeurFob)}' : 'Valeur en douane : ${_gnf(a.valeurDouane)}',
                      style: theme.textTheme.bodyMedium!.copyWith(fontFeatures: chiffres),
                    ),
                    if (a.devise != null && a.devise != 'GNF')
                      Text(
                        '1 ${a.devise} = ${formatMontant(a.tauxDeChange)} GNF',
                        style: theme.textTheme.bodySmall!.copyWith(fontFeatures: chiffres),
                      ),
                    const Divider(height: 20),
                    if (a.lignes.isEmpty && a.nonCalcules.isEmpty)
                      Text('Aucun droit ni taxe dû pour ce régime (franchise).', style: theme.textTheme.bodyMedium),
                    for (final l in a.lignes) _LigneDroit(ligne: l),
                    for (final n in a.nonCalcules)
                      _LigneAlerte(
                        icone: Icons.error_outline,
                        texte: '${n.sigle} — ${n.libelle} : non calculé. ${n.message}.',
                        couleur: Couleurs.doreProfond,
                      ),
                    const Divider(height: 20),
                    _Total(libelle: 'Total de l\'article', montant: a.total),
                  ],
                ],
              ),
            ),
          ),
        if (r.redevances.isNotEmpty || r.redevancesNonCalculees.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Par déclaration', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  for (final x in r.redevances)
                    _LigneDroit(
                      ligne: LigneCalcul(
                        sigle: x.sigle,
                        libelle: x.libelle,
                        regle: x.regle,
                        origineTaux: 'regle',
                        montant: x.montant,
                        exonere: false,
                        source: x.source,
                        statutRegle: x.statutRegle,
                        interpretation: x.interpretation,
                      ),
                      detail: 'Montant fixe par déclaration',
                    ),
                  for (final n in r.redevancesNonCalculees)
                    _LigneAlerte(
                      icone: Icons.error_outline,
                      texte: '${n.sigle} — ${n.libelle} : non calculé. ${n.message}.',
                      couleur: Couleurs.doreProfond,
                    ),
                ],
              ),
            ),
          ),
        if (reserves.isNotEmpty)
          Card(
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              leading: const Icon(Icons.rule_outlined),
              title: Text('Réserves et interprétations (${reserves.length})'),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              children: [
                for (final w in reserves)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      w.regle == null ? w.message : '${w.regle} : ${w.message}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _StatutCalcul extends StatelessWidget {
  const _StatutCalcul({required this.resultat});

  final ResultatCalcul resultat;

  @override
  Widget build(BuildContext context) {
    final r = resultat;
    final theme = Theme.of(context);
    final sombre = theme.brightness == Brightness.dark;
    final nonCalcules = r.articles.fold<int>(0, (n, a) => n + a.nonCalcules.length) + r.redevancesNonCalculees.length;
    final (Color fond, Color encre, IconData icone, String titre, String texte) = switch (r.statut) {
      'complet' => (
          sombre ? Couleurs.vertSombre : Couleurs.vertPale,
          sombre ? Couleurs.vertLumineux : Couleurs.vertSecondaire,
          Icons.check_circle_outline,
          'Calcul complet',
          'Tous les droits et taxes dus selon les règles réunies ont été calculés.',
        ),
      'incomplet' => (
          sombre ? const Color(0xFF3A3118) : Couleurs.dorePale,
          sombre ? const Color(0xFFF1E2B0) : Couleurs.doreProfond,
          Icons.error_outline,
          'Calcul incomplet',
          '$nonCalcules droit${nonCalcules > 1 ? 's' : ''} ou taxe${nonCalcules > 1 ? 's' : ''} non calculé'
              '${nonCalcules > 1 ? 's' : ''} : le total est un minimum.',
        ),
      _ => (
          sombre ? const Color(0xFF3B1D1D) : Couleurs.rougePale,
          sombre ? Couleurs.rougeLumineux : Couleurs.rougeAlerte,
          Icons.block,
          'Calcul impossible',
          [for (final e in r.erreurs) messagesCalcul[e] ?? e, 'Corrigez les articles signalés ci-dessous.'].join('. '),
        ),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(8)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, color: encre),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titre, style: theme.textTheme.titleMedium!.copyWith(color: encre)),
                Text(texte, style: theme.textTheme.bodyMedium!.copyWith(color: encre)),
                if (r.estimationNonValidee)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Estimation non validée : règles « À vérifier ».',
                      style: theme.textTheme.bodySmall!.copyWith(color: encre),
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

class _Total extends StatelessWidget {
  const _Total({required this.libelle, required this.montant, this.fort = false});

  final String libelle;
  final String? montant;
  final bool fort;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = (fort ? theme.textTheme.titleLarge : theme.textTheme.titleMedium)!
        .copyWith(fontFeatures: Polices.chiffresTabulaires);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(libelle, style: theme.textTheme.bodyLarge)),
        const SizedBox(width: 12),
        Flexible(child: Text(_gnf(montant), style: style, textAlign: TextAlign.end)),
      ],
    );
  }
}

class _LigneDroit extends StatelessWidget {
  const _LigneDroit({required this.ligne, this.detail});

  final LigneCalcul ligne;
  final String? detail;

  void _details(BuildContext context) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${ligne.sigle} — ${ligne.libelle}', style: theme.textTheme.titleLarge),
              const SizedBox(height: 8),
              BadgeStatut(statut: ligne.statutRegle, libelle: BadgeStatut.libelleDe(ligne.statutRegle)),
              if (ligne.regle != null) ...[
                const SizedBox(height: 12),
                Text('Règle : ${ligne.regle}', style: theme.textTheme.bodyMedium),
              ],
              const SizedBox(height: 12),
              Text('Source', style: theme.textTheme.titleSmall),
              Text(ligne.source, style: theme.textTheme.bodyMedium),
              if (ligne.interpretation != null) ...[
                const SizedBox(height: 12),
                Text('Interprétation retenue', style: theme.textTheme.titleSmall),
                Text(ligne.interpretation!, style: theme.textTheme.bodyMedium),
              ],
              const SizedBox(height: 12),
              Text(
                'Montant arrondi au franc inférieur (Code des douanes, art. 154).',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => _details(context),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          // le montant partage la ligne du libellé : la pastille de statut garde
          // toute la largeur, même sur un petit écran ou avec un grand texte
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 48, child: Text(ligne.sigle, style: theme.textTheme.titleSmall)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: Text(ligne.libelle, style: theme.textTheme.bodyMedium)),
                        const SizedBox(width: 12),
                        Text(
                          _gnf(ligne.montant),
                          style: theme.textTheme.titleSmall!.copyWith(fontFeatures: Polices.chiffresTabulaires),
                        ),
                      ],
                    ),
                    Text(
                      detail ?? _detailLigne(ligne),
                      style: theme.textTheme.bodySmall!.copyWith(fontFeatures: Polices.chiffresTabulaires),
                    ),
                    const SizedBox(height: 4),
                    BadgeStatut(statut: ligne.statutRegle, libelle: BadgeStatut.libelleDe(ligne.statutRegle)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LigneAlerte extends StatelessWidget {
  const _LigneAlerte({required this.icone, required this.texte, required this.couleur});

  final IconData icone;
  final String texte;
  final Color couleur;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sombre = theme.brightness == Brightness.dark;
    final c = sombre && couleur == Couleurs.doreProfond ? const Color(0xFFF1E2B0) : couleur;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: 20, color: c),
          const SizedBox(width: 8),
          Expanded(child: Text(texte, style: theme.textTheme.bodyMedium!.copyWith(color: c))),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Exports

String _csv(Iterable<Object?> champs) => [
      for (final c in champs)
        () {
          final t = (c ?? '').toString();
          return RegExp(r'[;"\n]').hasMatch(t) ? '"${t.replaceAll('"', '""')}"' : t;
        }(),
    ].join(';');

/// Tableau CSV (séparateur « ; », montants en GNF avec virgule décimale).
String resultatEnCsv(ResultatCalcul r) {
  String n(String? v) => v == null ? '' : v.replaceAll('.', ',');
  final lignes = <String>[
    _csv(['Estimation des droits et taxes — pas une liquidation officielle']),
    _csv(['Date de la déclaration', r.date ?? '']),
    _csv(['Règles', r.referentiel]),
    _csv(['Statut', r.statut]),
    '',
    _csv(['Article', 'Code', 'Sigle', 'Libellé', 'Assiette', 'Base (GNF ou quantité)', 'Taux (%)',
      'Montant unitaire (GNF)', 'Montant (GNF)', 'Règle', 'Statut de la règle', 'Source']),
    for (final a in r.articles) ...[
      for (final l in a.lignes)
        _csv([a.numero, a.code, l.sigle, l.libelle, l.exonere ? 'exonéré' : l.assietteType, n(l.assiette), n(l.taux),
          n(l.montantUnitaire), n(l.montant), l.regle, BadgeStatut.libelleDe(l.statutRegle), l.source]),
      for (final x in a.nonCalcules)
        _csv([a.numero, a.code, x.sigle, x.libelle, 'non calculé', '', '', '', '', x.regles.join(' '), '', x.message]),
      for (final e in a.erreurs) _csv([a.numero, a.code, '', 'Article bloqué', '', '', '', '', '', '', '', messagesCalcul[e] ?? e]),
    ],
    for (final x in r.redevances)
      _csv(['', '', x.sigle, x.libelle, 'par déclaration', '', '', '', n(x.montant), x.regle,
        BadgeStatut.libelleDe(x.statutRegle), x.source]),
    '',
    _csv(['Valeur en douane (GNF)', n(r.valeurTotale)]),
    _csv(['Total des droits et taxes (GNF)', n(r.totalDroitsTaxes)]),
    _csv(['Coût total estimatif (GNF)', n(r.coutTotalEstimatif)]),
    '',
    _csv(['$signatureApplication (application non officielle)']),
  ];
  return '${lignes.join('\r\n')}\r\n';
}

/// Détail lisible, à coller dans un message.
String resultatEnTexte(ResultatCalcul r) {
  final b = StringBuffer()
    ..writeln('Estimation des droits et taxes (pas une liquidation officielle)')
    ..writeln('Déclaration du ${formatDateIso(r.date)} — règles : ${r.referentiel}');
  for (final a in r.articles) {
    b.writeln();
    b.writeln('Article ${a.numero} : ${a.code ?? '?'}${a.libelle == null ? '' : ' — ${a.libelle}'}');
    for (final e in a.erreurs) {
      b.writeln('  Bloqué : ${messagesCalcul[e] ?? e}');
    }
    if (a.valeurDouane != null) b.writeln('  Valeur en douane : ${_gnf(a.valeurDouane)}');
    for (final l in a.lignes) {
      b.writeln('  ${l.sigle} ${l.libelle} : ${_gnf(l.montant)} (${_detailLigne(l)})');
    }
    for (final x in a.nonCalcules) {
      b.writeln('  ${x.sigle} non calculé : ${x.message}');
    }
  }
  for (final x in r.redevances) {
    b.writeln('${x.sigle} ${x.libelle} (par déclaration) : ${_gnf(x.montant)}');
  }
  b
    ..writeln()
    ..writeln('Total des droits et taxes : ${_gnf(r.totalDroitsTaxes)}${r.statut == 'incomplet' ? ' (incomplet)' : ''}')
    ..writeln('Règles « À vérifier ». Application non officielle.')
    ..writeln(signatureApplication);
  return b.toString();
}

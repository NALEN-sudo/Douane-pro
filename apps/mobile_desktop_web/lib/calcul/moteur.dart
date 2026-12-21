import 'decimal.dart';
import 'referentiel.dart';

/// Moteur de calcul des droits et taxes (module 09) — estimation, jamais une
/// liquidation officielle.
///
/// Même algorithme que `backend/app/fiscal_engine/moteur.py`, contrôlé par les
/// mêmes cas de test (`data/fixtures/calculs/cas_reference.json`). Toute
/// modification se fait des deux côtés.
///
/// - arithmétique décimale exacte ; chaque droit est arrondi au franc
///   inférieur, pour chaque article (Code des douanes, art. 154) ;
/// - règles choisies à la date de la déclaration ; la priorité la plus haute
///   l'emporte ; même priorité et taux différents = règles contradictoires ;
/// - taux, assiette ou règle manquants : droit non calculé, résultat incomplet ;
/// - donnée d'entrée inutilisable : article bloqué.

const droitCommunEntree = ['DD', 'TAI', 'TCP', 'RTL', 'AC', 'PC', 'CA', 'TVA'];
const droitCommunSortie = ['DFE'];
const _ordreParDefaut = 95;

const messagesCalcul = {
  'code_inconnu': 'Code tarifaire inconnu du tarif',
  'regime_fiscal_inconnu': 'Combinaison régime / code additionnel absente de l\'arrêté A/2020/517 (annexe C)',
  'regime_particulier':
      'Régime fiscal particulier (convention, paiement « adj », assiette particulière) : non calculé',
  'taux_de_change_manquant': 'Taux de change manquant pour la devise de l\'article',
  'montant_invalide': 'Montant invalide (nombre positif attendu)',
  'date_invalide': 'Date de déclaration invalide (AAAA-MM-JJ attendu)',
  'aucun_article': 'Aucun article à calculer',
  'assiette_inconnue': 'Assiette non précisée par les sources',
  'taux_sans_unite': 'Valeur du tarif sans unité',
  'taux_absent': 'Taux non trouvé',
  'aucune_regle': 'Aucune règle trouvée pour ce droit ou cette taxe',
  'regle_expiree':
      'Aucune règle en vigueur à la date de la déclaration (règle expirée ou pas encore applicable)',
  'regles_contradictoires': 'Règles contradictoires (même priorité, taux différents)',
  'poids_manquant': 'Poids net manquant',
  'quantite_manquante': 'Quantité manquante',
  'interpretation': 'Interprétation retenue, à vérifier',
  'valeur_simplifiee': 'Valeur en douane simplifiée (FOB + fret + assurance + autres frais) : elle ne remplace pas '
      'les règles légales de détermination de la valeur (Code des douanes, art. 30 à 37)',
  'incoterm_a_verifier': 'Incoterm incluant déjà fret et assurance : vérifier qu\'ils ne sont pas comptés deux fois',
  'regime_a_verifier': 'Droits dus selon l\'arrêté A/2020/517 (annexe C), non validés',
};

// -----------------------------------------------------------------------------
// Résultat (mêmes clés JSON que le serveur)

class LigneCalcul {
  const LigneCalcul({
    required this.sigle,
    required this.libelle,
    this.regle,
    required this.origineTaux,
    this.assietteType,
    this.assiette,
    this.taux,
    this.montantUnitaire,
    required this.montant,
    required this.exonere,
    required this.source,
    required this.statutRegle,
    this.interpretation,
  });

  final String sigle;
  final String libelle;
  final String? regle;
  final String origineTaux;
  final String? assietteType;
  final String? assiette;
  final String? taux;
  final String? montantUnitaire;
  final String montant;
  final bool exonere;
  final String source;
  final String statutRegle;
  final String? interpretation;

  Map<String, Object?> toJson() => {
        'sigle': sigle,
        'libelle': libelle,
        'regle': regle,
        'origine_taux': origineTaux,
        'assiette_type': assietteType,
        'assiette': assiette,
        'taux': taux,
        'montant_unitaire': montantUnitaire,
        'montant': montant,
        'exonere': exonere,
        'source': source,
        'statut_regle': statutRegle,
        'interpretation': interpretation,
      };

  factory LigneCalcul.depuisJson(Map<String, dynamic> j) => LigneCalcul(
        sigle: j['sigle'] as String,
        libelle: j['libelle'] as String,
        regle: j['regle'] as String?,
        origineTaux: j['origine_taux'] as String,
        assietteType: j['assiette_type'] as String?,
        assiette: j['assiette'] as String?,
        taux: j['taux'] as String?,
        montantUnitaire: j['montant_unitaire'] as String?,
        montant: j['montant'] as String,
        exonere: j['exonere'] as bool,
        source: j['source'] as String,
        statutRegle: j['statut_regle'] as String,
        interpretation: j['interpretation'] as String?,
      );
}

class NonCalcule {
  const NonCalcule({
    required this.sigle,
    required this.libelle,
    required this.raison,
    required this.message,
    this.regles = const [],
  });

  final String sigle;
  final String libelle;
  final String raison;
  final String message;
  final List<String> regles;

  Map<String, Object?> toJson() =>
      {'sigle': sigle, 'libelle': libelle, 'raison': raison, 'message': message, 'regles': regles};

  factory NonCalcule.depuisJson(Map<String, dynamic> j) => NonCalcule(
        sigle: j['sigle'] as String,
        libelle: (j['libelle'] as String?) ?? j['sigle'] as String,
        raison: j['raison'] as String,
        message: j['message'] as String,
        regles: [for (final r in (j['regles'] as List? ?? const [])) r as String],
      );
}

class ArticleCalcul {
  ArticleCalcul({required this.numero});

  final int numero;
  String? code;
  String? libelle;
  String? regime;
  String? codeAdditionnel;
  String? sens;
  String? devise;
  String? tauxDeChange;
  String? valeurFob;
  String? valeurDouane;
  final List<LigneCalcul> lignes = [];
  final List<NonCalcule> nonCalcules = [];
  String? total;
  final List<String> erreurs = [];
  String? statut;
  final List<RegleFiscale> _reglesAppliquees = [];

  Map<String, Object?> toJson() => {
        'numero': numero,
        'code': code,
        'libelle': libelle,
        'regime': regime,
        'code_additionnel': codeAdditionnel,
        'sens': sens,
        'devise': devise,
        'taux_de_change': tauxDeChange,
        'valeur_fob': valeurFob,
        'valeur_douane': valeurDouane,
        'lignes': [for (final l in lignes) l.toJson()],
        'non_calcules': [for (final n in nonCalcules) n.toJson()],
        'total': total,
        'erreurs': erreurs,
        'statut': statut,
      };

  factory ArticleCalcul.depuisJson(Map<String, dynamic> j) {
    final a = ArticleCalcul(numero: (j['numero'] as num).toInt())
      ..code = j['code'] as String?
      ..libelle = j['libelle'] as String?
      ..regime = j['regime'] as String?
      ..codeAdditionnel = j['code_additionnel'] as String?
      ..sens = j['sens'] as String?
      ..devise = j['devise'] as String?
      ..tauxDeChange = j['taux_de_change'] as String?
      ..valeurFob = j['valeur_fob'] as String?
      ..valeurDouane = j['valeur_douane'] as String?
      ..total = j['total'] as String?
      ..statut = j['statut'] as String?;
    a.lignes.addAll([for (final l in j['lignes'] as List) LigneCalcul.depuisJson(l as Map<String, dynamic>)]);
    a.nonCalcules.addAll([for (final n in j['non_calcules'] as List) NonCalcule.depuisJson(n as Map<String, dynamic>)]);
    a.erreurs.addAll([for (final e in j['erreurs'] as List) e as String]);
    return a;
  }
}

class Redevance {
  const Redevance({
    required this.sigle,
    required this.libelle,
    required this.regle,
    required this.source,
    required this.montant,
    required this.statutRegle,
    this.interpretation,
  });

  final String sigle;
  final String libelle;
  final String regle;
  final String source;
  final String montant;
  final String statutRegle;
  final String? interpretation;

  Map<String, Object?> toJson() => {
        'sigle': sigle,
        'libelle': libelle,
        'regle': regle,
        'source': source,
        'montant': montant,
        'statut_regle': statutRegle,
        'interpretation': interpretation,
      };

  factory Redevance.depuisJson(Map<String, dynamic> j) => Redevance(
        sigle: j['sigle'] as String,
        libelle: j['libelle'] as String,
        regle: j['regle'] as String,
        source: j['source'] as String,
        montant: j['montant'] as String,
        statutRegle: j['statut_regle'] as String,
        interpretation: j['interpretation'] as String?,
      );
}

class Avertissement {
  const Avertissement({required this.code, this.regle, required this.message});

  final String code;
  final String? regle;
  final String message;

  Map<String, Object?> toJson() => {'code': code, 'regle': regle, 'message': message};

  factory Avertissement.depuisJson(Map<String, dynamic> j) =>
      Avertissement(code: j['code'] as String, regle: j['regle'] as String?, message: j['message'] as String);
}

class ResultatCalcul {
  const ResultatCalcul({
    required this.statut,
    required this.estimationNonValidee,
    this.date,
    required this.referentiel,
    required this.articles,
    required this.redevances,
    required this.redevancesNonCalculees,
    this.valeurTotale,
    this.totalDroitsTaxes,
    this.coutTotalEstimatif,
    required this.erreurs,
    required this.avertissements,
  });

  /// complet | incomplet | bloque
  final String statut;
  final bool estimationNonValidee;
  final String? date;
  final String referentiel;
  final List<ArticleCalcul> articles;
  final List<Redevance> redevances;
  final List<NonCalcule> redevancesNonCalculees;
  final String? valeurTotale;
  final String? totalDroitsTaxes;
  final String? coutTotalEstimatif;
  final List<String> erreurs;
  final List<Avertissement> avertissements;

  Map<String, Object?> toJson() => {
        'statut': statut,
        'estimation': true,
        'estimation_non_validee': estimationNonValidee,
        'date': date,
        'referentiel': referentiel,
        'articles': [for (final a in articles) a.toJson()],
        'redevances': [for (final r in redevances) r.toJson()],
        'redevances_non_calculees': [for (final r in redevancesNonCalculees) r.toJson()],
        'valeur_totale': valeurTotale,
        'total_droits_taxes': totalDroitsTaxes,
        'cout_total_estimatif': coutTotalEstimatif,
        'erreurs': erreurs,
        'avertissements': [for (final a in avertissements) a.toJson()],
      };

  factory ResultatCalcul.depuisJson(Map<String, dynamic> j) => ResultatCalcul(
        statut: j['statut'] as String,
        estimationNonValidee: j['estimation_non_validee'] as bool,
        date: j['date'] as String?,
        referentiel: j['referentiel'] as String,
        articles: [for (final a in j['articles'] as List) ArticleCalcul.depuisJson(a as Map<String, dynamic>)],
        redevances: [for (final r in j['redevances'] as List) Redevance.depuisJson(r as Map<String, dynamic>)],
        redevancesNonCalculees: [
          for (final r in (j['redevances_non_calculees'] as List? ?? const []))
            NonCalcule.depuisJson(r as Map<String, dynamic>),
        ],
        valeurTotale: j['valeur_totale'] as String?,
        totalDroitsTaxes: j['total_droits_taxes'] as String?,
        coutTotalEstimatif: j['cout_total_estimatif'] as String?,
        erreurs: [for (final e in j['erreurs'] as List) e as String],
        avertissements: [
          for (final a in j['avertissements'] as List) Avertissement.depuisJson(a as Map<String, dynamic>),
        ],
      );
}

// -----------------------------------------------------------------------------
// Calcul

class _EntreeInvalide implements Exception {
  const _EntreeInvalide(this.code);
  final String code;
}

/// Lit un montant : texte ou nombre entier, positif ; vide = null.
Decimal? _dec(Object? v, {bool obligatoire = false}) {
  if (v == null || (v is String && v.trim().isEmpty)) {
    if (obligatoire) throw const _EntreeInvalide('montant_invalide');
    return null;
  }
  if (v is bool || v is double) throw const _EntreeInvalide('montant_invalide');
  final d = Decimal.essayer(v.toString());
  if (d == null) throw const _EntreeInvalide('montant_invalide');
  return d;
}

String? _dateIso(Object? v) {
  final t = v?.toString() ?? '';
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(t);
  if (m == null) return null;
  final a = int.parse(m.group(1)!), mo = int.parse(m.group(2)!), j = int.parse(m.group(3)!);
  final d = DateTime.utc(a, mo, j);
  if (d.year != a || d.month != mo || d.day != j || a < 1) return null;
  return t;
}

/// (taux, exonéré, raison) d'après la valeur imprimée dans le tarif.
(Decimal?, bool, String?) _tauxTarif(String sigle, String? imprime) {
  if (imprime == null || imprime.trim().isEmpty) return (null, false, 'taux_absent');
  final p = imprime.trim();
  if (p.toLowerCase() == 'ex') return (Decimal.zero, true, null);
  final m = RegExp(r'^(\d+(?:[.,]\d+)?)\s*%$').firstMatch(p);
  if (m != null) return (Decimal.lire(m.group(1)!), false, null);
  // colonne DD : taux en % (arrêté d'application du TEC, art. 8)
  if (sigle == 'DD' && RegExp(r'^\d+(?:[.,]\d+)?$').hasMatch(p)) return (Decimal.lire(p), false, null);
  return (null, false, 'taux_sans_unite');
}

ResultatCalcul calculer(Map<String, dynamic> entree, Referentiel ref) {
  final erreursGlobales = <String>[];
  final jour = _dateIso(entree['date']);
  if (jour == null) erreursGlobales.add('date_invalide');
  final tauxChange = <String, Decimal>{};
  final saisieChange = entree['taux_de_change'];
  if (saisieChange is Map) {
    for (final e in saisieChange.entries) {
      Decimal? v;
      try {
        v = _dec(e.value);
      } on _EntreeInvalide {
        v = null;
      }
      if (v != null && v > Decimal.zero) tauxChange[e.key.toString().toUpperCase()] = v;
    }
  }
  final saisies = [for (final a in (entree['articles'] as List? ?? const [])) (a as Map).cast<String, dynamic>()];
  if (saisies.isEmpty) erreursGlobales.add('aucun_article');

  final regles = ref.regles();
  final articles = <ArticleCalcul>[];
  final avertissements = <String, Avertissement>{};
  void avertir(String code, [String? regle, String? message]) {
    avertissements.putIfAbsent(
      '$code|${regle ?? ''}',
      () => Avertissement(code: code, regle: regle, message: message ?? messagesCalcul[code]!),
    );
  }

  avertir('valeur_simplifiee');
  final regimesUtilises = <RegimeFiscal>[];

  for (final (i, s) in saisies.indexed) {
    final a = ArticleCalcul(numero: i + 1);
    articles.add(a);
    if (jour == null) a.erreurs.add('date_invalide');
    final code = normaliserCode((s['code'] ?? '').toString());
    final ligne = code == null ? null : ref.ligne(code);
    if (ligne == null) {
      a.erreurs.add('code_inconnu');
    } else {
      a.code = ligne.code;
      a.libelle = ligne.libelle;
    }
    final regime = _texte(s['regime'], '4000');
    final codeAdd = _texte(s['code_additionnel'], '000');
    a.regime = regime;
    a.codeAdditionnel = codeAdd;
    final sens = ['1', '2', '3'].contains(regime.isEmpty ? '' : regime[0]) ? 'sortie' : 'entree';
    a.sens = sens;
    final jeu = ref.regimeFiscal(regime, codeAdd);
    if (jeu == null) {
      a.erreurs.add('regime_fiscal_inconnu');
    } else if (jeu.nature == 'particulier' || jeu.nature == 'inconnue') {
      a.erreurs.add('regime_particulier');
    }
    final devise = _texte(s['devise'], 'GNF').toUpperCase();
    a.devise = devise;
    Decimal? change;
    if (devise == 'GNF') {
      change = Decimal.un;
    } else {
      change = tauxChange[devise];
      if (change == null) a.erreurs.add('taux_de_change_manquant');
    }
    Decimal fob, fret, assurance, autres;
    Decimal? poidsNet, quantite;
    try {
      fob = _dec(s['fob'], obligatoire: true)!;
      fret = _dec(s['fret']) ?? Decimal.zero;
      assurance = _dec(s['assurance']) ?? Decimal.zero;
      autres = _dec(s['autres_frais']) ?? Decimal.zero;
      poidsNet = _dec(s['poids_net']);
      quantite = _dec(s['quantite']);
    } on _EntreeInvalide catch (e) {
      a.erreurs.add(e.code);
      fob = fret = assurance = autres = Decimal.zero;
      poidsNet = quantite = null;
    }
    final incoterm = _texte(s['incoterm'], '').toUpperCase();
    if (['CIF', 'CAF', 'CIP', 'CPT'].contains(incoterm) && (fret > Decimal.zero || assurance > Decimal.zero)) {
      avertir('incoterm_a_verifier');
    }
    if (a.erreurs.isNotEmpty) {
      a.statut = 'bloque';
      continue;
    }
    a.tauxDeChange = change.toString();
    final valeurFob = fob * change!;
    final valeurDouane = (fob + fret + assurance + autres) * change;
    a.valeurFob = valeurFob.toString();
    a.valeurDouane = valeurDouane.toString();
    regimesUtilises.add(jeu!);

    // sigles à calculer et taux imprimés avec le régime fiscal
    final explicites = <String, Map<String, String>>{};
    var sigles = <String>[];
    if (jeu.nature == 'franchise') {
      sigles = [];
    } else if (jeu.nature == 'droit_commun') {
      for (final sg in sens == 'sortie' ? droitCommunSortie : droitCommunEntree) {
        if (sg == 'TAI' || sg == 'TCP') {
          // mesures complémentaires : seulement pour les lignes figurant sur une liste
          if (!regles.any((r) => r.sigle == sg && r.tauxSource == 'liste' && ref.tauxListe(r.code, ligne!.code) != null)) {
            continue;
          }
        } else if (!ligne!.valeurs.containsKey(sg)) {
          continue; // « TTC » : les droits et taxes inscrits au tarif pour cette ligne
        }
        sigles.add(sg);
      }
    } else {
      for (final c in jeu.composantes) {
        sigles.add(c['sigle']!);
        explicites[c['sigle']!] = c;
      }
    }
    int ordre(String sg) {
      final ordres = [for (final r in regles) if (r.sigle == sg && r.sens == sens) r.ordre];
      return ordres.isEmpty ? _ordreParDefaut : ordres.reduce((x, y) => x < y ? x : y);
    }

    final uniques = <String>[];
    for (final sg in sigles) {
      if (!uniques.contains(sg)) uniques.add(sg);
    }
    uniques.sort((x, y) {
      final c = ordre(x).compareTo(ordre(y));
      return c != 0 ? c : sigles.indexOf(x).compareTo(sigles.indexOf(y));
    });
    var cumul = Decimal.zero;
    for (final sg in uniques) {
      final l = _calculerSigle(sg, sens, ligne!, jour!, regles, ref, explicites[sg], jeu, valeurDouane, valeurFob, cumul,
          poidsNet, quantite, a);
      if (l != null) {
        a.lignes.add(l);
        cumul = cumul + Decimal.lire(l.montant);
      }
    }
    a.total = cumul.toString();
    a.statut = a.nonCalcules.isNotEmpty ? 'incomplet' : 'complet';
  }

  // redevances perçues par déclaration (redevance informatique)
  final redevances = <Redevance>[];
  final redevancesNc = <NonCalcule>[];
  final reglesRedevances = <RegleFiscale>[];
  if (jour != null && articles.isNotEmpty) {
    final siglesDecl = <String>[];
    for (final r in regles) {
      if (r.sens == 'declaration' && !siglesDecl.contains(r.sigle)) siglesDecl.add(r.sigle);
    }
    for (final sg in siglesDecl) {
      final cands = [for (final r in regles) if (r.sigle == sg && r.sens == 'declaration') r];
      final valides = [for (final r in cands) if (r.enVigueur(jour)) r];
      if (valides.isEmpty) {
        redevancesNc.add(NonCalcule(
          sigle: sg,
          libelle: ref.libelleSigle(sg) ?? sg,
          raison: 'regle_expiree',
          message: messagesCalcul['regle_expiree']!,
          regles: [for (final r in cands) r.code]..sort(),
        ));
        continue;
      }
      final top = valides.map((r) => r.priorite).reduce((x, y) => x > y ? x : y);
      final meilleures = [for (final r in valides) if (r.priorite == top) r]..sort((x, y) => x.code.compareTo(y.code));
      if ({for (final r in meilleures) r.montant?.toString()}.length > 1) {
        redevancesNc.add(NonCalcule(
          sigle: sg,
          libelle: ref.libelleSigle(sg) ?? sg,
          raison: 'regles_contradictoires',
          message: messagesCalcul['regles_contradictoires']!,
          regles: [for (final r in meilleures) r.code],
        ));
        continue;
      }
      final r = meilleures.first;
      reglesRedevances.add(r);
      if (r.interpretation != null) avertir('interpretation', r.code, r.interpretation);
      redevances.add(Redevance(
        sigle: sg,
        libelle: r.libelle,
        regle: r.code,
        source: r.source,
        montant: (r.montant ?? Decimal.zero).plancher().toString(),
        statutRegle: r.statut,
        interpretation: r.interpretation,
      ));
    }
  }

  final bloque = erreursGlobales.isNotEmpty || articles.any((a) => a.erreurs.isNotEmpty);
  final incomplet = articles.any((a) => a.nonCalcules.isNotEmpty) || redevancesNc.isNotEmpty;
  final statut = bloque ? 'bloque' : (incomplet ? 'incomplet' : 'complet');
  String? total, valeur, cout;
  if (!bloque) {
    var totalDec = Decimal.zero, valeurDec = Decimal.zero;
    for (final a in articles) {
      totalDec = totalDec + Decimal.lire(a.total!);
      valeurDec = valeurDec + Decimal.lire(a.sens == 'entree' ? a.valeurDouane! : a.valeurFob!);
    }
    for (final r in redevances) {
      totalDec = totalDec + Decimal.lire(r.montant);
    }
    total = totalDec.toString();
    valeur = valeurDec.toString();
    cout = (valeurDec + totalDec).toString();
  }
  for (final a in articles) {
    for (final l in a.lignes) {
      if (l.interpretation != null) avertir('interpretation', l.regle ?? l.sigle, l.interpretation);
    }
  }
  if (regimesUtilises.any((j) => j.nature == 'liste' || j.nature == 'franchise')) avertir('regime_a_verifier');
  final nonValide = articles.any((a) => a._reglesAppliquees.any((r) => r.statut != 'valide')) ||
      reglesRedevances.any((r) => r.statut != 'valide') ||
      regimesUtilises.any((j) => j.statut != 'valide');
  return ResultatCalcul(
    statut: statut,
    estimationNonValidee: nonValide,
    date: jour,
    referentiel: ref.version,
    articles: articles,
    redevances: redevances,
    redevancesNonCalculees: redevancesNc,
    valeurTotale: valeur,
    totalDroitsTaxes: total,
    coutTotalEstimatif: cout,
    erreurs: erreursGlobales,
    avertissements: avertissements.values.toList(),
  );
}

String _texte(Object? v, String defaut) {
  final t = v?.toString().trim() ?? '';
  return t.isEmpty ? defaut : t;
}

void _nonCalcule(ArticleCalcul a, String sg, String raison, Referentiel ref,
    {List<String> regles = const [], String? detail}) {
  a.nonCalcules.add(NonCalcule(
    sigle: sg,
    libelle: ref.libelleSigle(sg) ?? sg,
    raison: raison,
    message: messagesCalcul[raison]! + (detail != null ? ' : « $detail »' : ''),
    regles: regles,
  ));
}

LigneCalcul? _calculerSigle(
  String sg,
  String sens,
  LigneFiscale ligne,
  String jour,
  List<RegleFiscale> regles,
  Referentiel ref,
  Map<String, String>? explicite,
  RegimeFiscal jeu,
  Decimal valeurDouane,
  Decimal valeurFob,
  Decimal cumul,
  Decimal? poidsNet,
  Decimal? quantite,
  ArticleCalcul a,
) {
  final candidates = [
    for (final r in regles)
      if (r.sigle == sg && r.sens == sens && (r.tauxSource != 'liste' || ref.tauxListe(r.code, ligne.code) != null)) r,
  ];
  final valides = [for (final r in candidates) if (r.enVigueur(jour)) r];
  RegleFiscale? regle;
  if (valides.isNotEmpty) {
    final top = valides.map((r) => r.priorite).reduce((x, y) => x > y ? x : y);
    final meilleures = [for (final r in valides) if (r.priorite == top) r]..sort((x, y) => x.code.compareTo(y.code));
    if (explicite == null && meilleures.length > 1) {
      final taux = <String>{};
      for (final r in meilleures) {
        if (r.tauxSource == 'tarif') {
          taux.add('T:${_tauxTarif(sg, ligne.valeurs[sg]).$1}');
        } else if (r.tauxSource == 'liste') {
          taux.add('T:${ref.tauxListe(r.code, ligne.code)}');
        } else {
          taux.add('R:${r.taux}/${r.montant}');
        }
      }
      if (taux.length > 1) {
        _nonCalcule(a, sg, 'regles_contradictoires', ref, regles: [for (final r in meilleures) r.code]);
        return null;
      }
    }
    regle = meilleures.first;
  }

  final expliciteTaux = explicite?['taux_pourcent'] != null ? Decimal.lire(explicite!['taux_pourcent']!) : null;
  final expliciteMontant = explicite?['montant'] != null ? Decimal.lire(explicite!['montant']!) : null;
  var exonere = false;
  String origine, typ, assiette, source, statutRegle;
  String? interpretation;
  Decimal? taux, montantUnitaire;
  if (expliciteTaux != null || expliciteMontant != null) {
    origine = 'regime_fiscal';
    if (expliciteMontant != null) {
      final unite = explicite!['unite'] ?? '';
      typ = unite.contains('tonne') ? 'specifique_poids' : 'inconnu';
      assiette = regle != null && regle.type == typ
          ? regle.assiette
          : (typ == 'specifique_poids' ? 'poids_net_tonnes' : 'inconnue');
    } else {
      typ = 'ad_valorem';
      final aImp = explicite!['assiette'];
      assiette = aImp == 'FOB'
          ? 'fob'
          : aImp == 'CAF'
              ? 'valeur_douane'
              : (regle != null && regle.type == 'ad_valorem' ? regle.assiette : 'inconnue');
    }
    taux = expliciteTaux;
    montantUnitaire = expliciteMontant;
    source = 'Arrêté A/2020/517, annexe C, régime ${jeu.regime}-${jeu.codeAdditionnel} : « ${jeu.texte} »';
    statutRegle = jeu.statut;
    interpretation = regle != null && assiette == regle.assiette ? regle.interpretation : null;
  } else {
    if (candidates.isEmpty) {
      _nonCalcule(a, sg, 'aucune_regle', ref);
      return null;
    }
    if (regle == null) {
      _nonCalcule(a, sg, 'regle_expiree', ref, regles: [for (final r in candidates) r.code]..sort());
      return null;
    }
    origine = regle.tauxSource;
    typ = regle.type;
    assiette = regle.assiette;
    source = regle.source;
    statutRegle = regle.statut;
    interpretation = regle.interpretation;
    switch (regle.tauxSource) {
      case 'tarif':
        final (t, ex, raison) = _tauxTarif(sg, ligne.valeurs[sg]);
        if (raison != null) {
          _nonCalcule(a, sg, raison, ref, regles: [regle.code], detail: ligne.valeurs[sg]);
          return null;
        }
        taux = t;
        exonere = ex;
      case 'liste':
        taux = ref.tauxListe(regle.code, ligne.code);
      case 'regle':
        taux = regle.taux;
        montantUnitaire = regle.montant;
      default: // regime_fiscal sans taux imprimé
        _nonCalcule(a, sg, 'taux_absent', ref, regles: [regle.code]);
        return null;
    }
  }

  final libelle = regle?.libelle ?? ref.libelleSigle(sg) ?? sg;
  final reglesNc = regle != null ? [regle.code] : const <String>[];
  Decimal montant;
  Decimal? base;
  if (exonere) {
    montant = Decimal.zero;
    base = null;
    interpretation = null;
  } else if (assiette == 'inconnue' || typ == 'inconnu') {
    _nonCalcule(a, sg, 'assiette_inconnue', ref, regles: reglesNc);
    return null;
  } else if (typ == 'ad_valorem') {
    base = switch (assiette) {
      'valeur_douane' => valeurDouane,
      'fob' => valeurFob,
      'valeur_douane_plus_droits' => valeurDouane + cumul,
      _ => null,
    };
    if (base == null || taux == null) {
      _nonCalcule(a, sg, 'assiette_inconnue', ref, regles: reglesNc);
      return null;
    }
    montant = (base * taux).decaler(2).plancher();
  } else if (typ == 'specifique_poids') {
    if (poidsNet == null) {
      _nonCalcule(a, sg, 'poids_manquant', ref, regles: reglesNc);
      return null;
    }
    base = poidsNet.decaler(3); // tonnes
    montant = ((montantUnitaire ?? Decimal.zero) * base).plancher();
  } else if (typ == 'specifique_quantite') {
    if (quantite == null) {
      _nonCalcule(a, sg, 'quantite_manquante', ref, regles: reglesNc);
      return null;
    }
    base = quantite;
    montant = ((montantUnitaire ?? Decimal.zero) * base).plancher();
  } else {
    _nonCalcule(a, sg, 'assiette_inconnue', ref, regles: reglesNc);
    return null;
  }
  if (regle != null) a._reglesAppliquees.add(regle);
  return LigneCalcul(
    sigle: sg,
    libelle: libelle,
    regle: regle?.code,
    origineTaux: origine,
    assietteType: exonere ? null : assiette,
    assiette: base?.toString(),
    taux: taux?.toString(),
    montantUnitaire: montantUnitaire?.toString(),
    montant: montant.toString(),
    exonere: exonere,
    source: source,
    statutRegle: statutRegle,
    interpretation: interpretation,
  );
}

import 'decimal.dart';

/// Données dont le moteur de calcul a besoin (même contrat que
/// `backend/app/fiscal_engine/referentiel.py`).

/// Ligne tarifaire : valeurs imprimées par sigle (« 20 », « 2% », « ex », « 334 »).
class LigneFiscale {
  const LigneFiscale({required this.code, required this.libelle, this.unite, required this.valeurs});

  final String code;
  final String libelle;
  final String? unite;
  final Map<String, String> valeurs;
}

class RegleFiscale {
  const RegleFiscale({
    required this.code,
    required this.sigle,
    required this.libelle,
    required this.sens,
    required this.type,
    required this.tauxSource,
    this.taux,
    this.montant,
    required this.assiette,
    required this.ordre,
    this.debut,
    this.fin,
    required this.priorite,
    required this.statut,
    required this.source,
    this.assietteReference,
    this.interpretation,
  });

  final String code;
  final String sigle;
  final String libelle;

  /// entree | sortie | declaration
  final String sens;

  /// ad_valorem | specifique_poids | specifique_quantite | forfait_declaration
  final String type;

  /// tarif | liste | regle | regime_fiscal
  final String tauxSource;
  final Decimal? taux;
  final Decimal? montant;

  /// valeur_douane | valeur_douane_plus_droits | fob | poids_net_tonnes | quantite | declaration | inconnue
  final String assiette;
  final int ordre;

  /// Dates ISO (AAAA-MM-JJ) ; null = inconnue ou ouverte.
  final String? debut;
  final String? fin;
  final int priorite;
  final String statut;
  final String source;
  final String? assietteReference;
  final String? interpretation;

  /// En vigueur à la date ISO [jour] (comparaison de dates ISO = comparaison de textes).
  bool enVigueur(String jour) =>
      (debut == null || debut!.compareTo(jour) <= 0) && (fin == null || jour.compareTo(fin!) <= 0);
}

/// Droits dus pour un régime et un code additionnel (arrêté A/2020/517, annexe C).
class RegimeFiscal {
  const RegimeFiscal({
    required this.regime,
    required this.codeAdditionnel,
    required this.libelle,
    this.texte,
    required this.nature,
    this.composantes = const [],
    this.baseJuridique,
    this.statut = 'a_verifier',
  });

  final String regime;
  final String codeAdditionnel;
  final String libelle;
  final String? texte;

  /// droit_commun | franchise | liste | particulier | inconnue
  final String nature;

  /// Sigles dus, avec le taux, l'assiette ou le montant imprimés (« DFE (2%FOB) »).
  final List<Map<String, String>> composantes;
  final String? baseJuridique;
  final String statut;
}

abstract class Referentiel {
  String get version;

  LigneFiscale? ligne(String code);

  List<RegleFiscale> regles();

  Decimal? tauxListe(String regle, String code);

  RegimeFiscal? regimeFiscal(String regime, String codeAdditionnel);

  String? libelleSigle(String sigle);
}

/// « 0101210000 », « 0101 21 00 00 », « 0101.21.00.00 » → « 0101.21.00.00 ».
String? normaliserCode(String saisie) {
  final c = saisie.replaceAll(RegExp(r'\D'), '');
  if (c.length != 10) return null;
  return '${c.substring(0, 4)}.${c.substring(4, 6)}.${c.substring(6, 8)}.${c.substring(8)}';
}

/// Référentiel en mémoire (tests et règles de démonstration).
class ReferentielMemoire implements Referentiel {
  ReferentielMemoire({
    required this.version,
    required List<LigneFiscale> lignes,
    required List<RegleFiscale> regles,
    Map<String, Map<String, Decimal>> listes = const {},
    required List<RegimeFiscal> regimes,
    Map<String, String> sigles = const {},
  })  : _lignes = {for (final l in lignes) l.code: l},
        _regles = List.unmodifiable(regles),
        _listes = listes,
        _regimes = {for (final r in regimes) '${r.regime}-${r.codeAdditionnel}': r},
        _sigles = sigles;

  @override
  final String version;
  final Map<String, LigneFiscale> _lignes;
  final List<RegleFiscale> _regles;
  final Map<String, Map<String, Decimal>> _listes;
  final Map<String, RegimeFiscal> _regimes;
  final Map<String, String> _sigles;

  @override
  LigneFiscale? ligne(String code) => _lignes[code];

  @override
  List<RegleFiscale> regles() => _regles;

  @override
  Decimal? tauxListe(String regle, String code) => _listes[regle]?[code];

  @override
  RegimeFiscal? regimeFiscal(String regime, String codeAdditionnel) => _regimes['$regime-$codeAdditionnel'];

  @override
  String? libelleSigle(String sigle) => _sigles[sigle];
}

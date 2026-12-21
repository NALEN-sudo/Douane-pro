/// Objets lus dans le paquet de données hors connexion (lecture seule).
/// Les codes tarifaires restent des chaînes ; les taux restent des chaînes
/// décimales (jamais de nombre à virgule flottante).
library;

class ManifestePaquet {
  const ManifestePaquet({
    required this.nom,
    required this.version,
    required this.schema,
    required this.creeLe,
    required this.empreinte,
    required this.taille,
  });

  final String nom;
  final String version;
  final int schema;
  final String creeLe;
  final String empreinte;
  final int taille;

  factory ManifestePaquet.depuisCarte(Map<String, dynamic> json) => ManifestePaquet(
        nom: json['pack'] as String,
        version: json['version'] as String,
        schema: (json['pack_schema'] as num).toInt(),
        creeLe: json['created_at'] as String,
        empreinte: json['sha256'] as String,
        taille: (json['size'] as num).toInt(),
      );
}

class DocumentTexte {
  const DocumentTexte({
    required this.id,
    required this.code,
    required this.titre,
    required this.titreCourt,
    required this.reference,
    required this.statut,
    required this.statutLibelle,
    required this.nombreArticles,
    this.dateDocument,
    this.entreeEnVigueur,
    this.notes,
    this.fichierSource,
    this.empreinteSource,
    this.natureSource,
    this.nombrePages,
  });

  final int id;
  final String code;
  final String titre;
  final String titreCourt;
  final String reference;
  final String? dateDocument;
  final String? entreeEnVigueur;
  final String statut;
  final String statutLibelle;
  final String? notes;
  final String? fichierSource;
  final String? empreinteSource;
  final String? natureSource;
  final int? nombrePages;
  final int nombreArticles;
}

class ArticleResume {
  const ArticleResume({
    required this.id,
    required this.documentCode,
    required this.numero,
    required this.libelle,
    required this.ordre,
    required this.statut,
    required this.statutLibelle,
    this.noeudId,
  });

  final int id;
  final String documentCode;
  final String numero;
  final String libelle;
  final int ordre;
  final String statut;
  final String statutLibelle;
  final int? noeudId;

  /// Référence stable utilisée pour les favoris, notes et l'historique.
  String get reference => '$documentCode/$numero';
}

class Renvoi {
  const Renvoi({required this.texte, required this.cible});

  /// Texte du renvoi tel qu'il figure dans l'article (« 139-5 »).
  final String texte;
  final ArticleResume cible;
}

class ArticleComplet {
  const ArticleComplet({
    required this.resume,
    required this.document,
    required this.versionLibelle,
    required this.contenuHtml,
    required this.contenuTexte,
    required this.nombreVersions,
    required this.renvois,
    required this.citePar,
    this.pagePdfDebut,
    this.pagePdfFin,
    this.pageImprimeeDebut,
    this.pageImprimeeFin,
    this.valableDu,
    this.valableAu,
    this.noteEditoriale,
    this.fichierSource,
    this.empreinteSource,
    this.precedent,
    this.suivant,
  });

  final ArticleResume resume;
  final DocumentTexte document;
  final String versionLibelle;
  final String contenuHtml;
  final String contenuTexte;
  final int? pagePdfDebut;
  final int? pagePdfFin;
  final int? pageImprimeeDebut;
  final int? pageImprimeeFin;
  final String? valableDu;
  final String? valableAu;
  final String? noteEditoriale;
  final String? fichierSource;
  final String? empreinteSource;
  final int nombreVersions;
  final List<Renvoi> renvois;
  final List<ArticleResume> citePar;
  final ArticleResume? precedent;
  final ArticleResume? suivant;
}

class VersionArticle {
  const VersionArticle({
    required this.libelle,
    required this.statut,
    required this.statutLibelle,
    required this.courante,
    required this.contenuHtml,
    this.valableDu,
    this.valableAu,
    this.pagePdfDebut,
    this.pagePdfFin,
    this.noteEditoriale,
    this.fichierSource,
  });

  final String libelle;
  final String statut;
  final String statutLibelle;
  final bool courante;
  final String contenuHtml;
  final String? valableDu;
  final String? valableAu;
  final int? pagePdfDebut;
  final int? pagePdfFin;
  final String? noteEditoriale;
  final String? fichierSource;
}

class NoeudSommaire {
  NoeudSommaire({
    required this.id,
    required this.nature,
    required this.libelle,
    required this.titre,
    required this.niveau,
  });

  final int id;
  final String nature;
  final String libelle;
  final String titre;
  final int niveau;
  final List<NoeudSommaire> enfants = [];
  final List<ArticleResume> articles = [];

  int get nombreArticles =>
      articles.length + enfants.fold(0, (total, e) => total + e.nombreArticles);
}

class Sommaire {
  const Sommaire({
    required this.document,
    required this.racines,
    required this.articlesHorsNoeud,
    required this.articles,
  });

  final DocumentTexte document;
  final List<NoeudSommaire> racines;
  final List<ArticleResume> articlesHorsNoeud;

  /// Tous les articles, dans l'ordre du texte.
  final List<ArticleResume> articles;
}

class VersionTarif {
  const VersionTarif({
    required this.code,
    required this.titre,
    required this.editionSh,
    required this.statut,
    required this.statutLibelle,
    this.notes,
  });

  final String code;
  final String titre;
  final String editionSh;
  final String statut;
  final String statutLibelle;
  final String? notes;
}

class TypeTaxe {
  const TypeTaxe({
    required this.code,
    required this.libelle,
    required this.flux,
    required this.ordre,
    required this.sources,
    required this.statut,
    this.note,
  });

  final String code;
  final String libelle;

  /// « entree » ou « sortie ».
  final String flux;
  final int ordre;
  final List<String> sources;
  final String? note;
  final String statut;
}

class ChapitreResume {
  const ChapitreResume({required this.numero, required this.titre});

  final int numero;
  final String titre;

  String get numeroAffiche => numero.toString().padLeft(2, '0');
}

class SectionTarif {
  const SectionTarif({
    required this.numero,
    required this.romain,
    required this.titre,
    required this.chapitres,
    this.notes,
  });

  final int numero;
  final String romain;
  final String titre;
  final String? notes;
  final List<ChapitreResume> chapitres;
}

class ChapitreTarif {
  const ChapitreTarif({
    required this.numero,
    required this.titre,
    this.notes,
    this.sectionNumero,
    this.sectionRomain,
    this.sectionTitre,
    this.sectionNotes,
    this.pagePdf,
  });

  final int numero;
  final String titre;
  final String? notes;
  final int? sectionNumero;
  final String? sectionRomain;
  final String? sectionTitre;
  final String? sectionNotes;
  final int? pagePdf;

  String get numeroAffiche => numero.toString().padLeft(2, '0');
}

class LigneTarif {
  const LigneTarif({
    required this.id,
    required this.chapitre,
    required this.nature,
    required this.code,
    required this.codeChiffres,
    required this.position,
    required this.niveau,
    required this.libelle,
    required this.libellesParents,
    required this.statut,
    this.libellePosition,
    this.unite,
    this.categorie,
    this.pagePdf,
    this.droitDeDouane,
  });

  final int id;
  final int chapitre;

  /// « position » (en-tête à quatre chiffres) ou « ligne » (ligne tarifaire).
  final String nature;
  final String code;
  final String codeChiffres;
  final String position;
  final int niveau;
  final String libelle;
  final List<String> libellesParents;
  final String? libellePosition;
  final String? unite;
  final String? categorie;
  final int? pagePdf;
  final String statut;

  /// Valeur imprimée de la colonne DD, pour l'aperçu dans les listes.
  final String? droitDeDouane;

  bool get estPosition => nature == 'position';
}

class ValeurTaxe {
  const ValeurTaxe({
    required this.taxe,
    required this.valeurImprimee,
    required this.exonere,
    required this.statut,
    this.tauxPourcent,
    this.note,
  });

  final TypeTaxe taxe;
  final String valeurImprimee;

  /// Taux décimal en texte (« 0.2500 »), null si la valeur n'est pas un taux.
  final String? tauxPourcent;
  final bool exonere;
  final String statut;
  final String? note;
}

class FicheTarif {
  const FicheTarif({
    required this.ligne,
    required this.chapitre,
    required this.valeurs,
    this.version,
  });

  final LigneTarif ligne;
  final ChapitreTarif chapitre;
  final List<ValeurTaxe> valeurs;
  final VersionTarif? version;
}

class Terme {
  const Terme({
    required this.id,
    required this.terme,
    required this.definition,
    required this.documentCode,
    required this.statut,
    required this.statutLibelle,
    this.numeroArticle,
    this.numeroPoint,
    this.pagePdf,
  });

  final int id;
  final String terme;
  final String definition;
  final String documentCode;
  final String? numeroArticle;
  final int? numeroPoint;
  final int? pagePdf;
  final String statut;
  final String statutLibelle;
}

class DocBiblio {
  const DocBiblio({
    required this.code,
    required this.titre,
    required this.reference,
    required this.type,
    required this.statut,
    required this.statutLibelle,
    required this.droits,
    required this.nombrePagesTexte,
    this.date,
    this.urlSource,
    this.notes,
    this.fichier,
    this.empreinte,
    this.nombrePages,
  });

  final String code;
  final String titre;
  final String reference;
  final String type;
  final String? date;
  final String statut;
  final String statutLibelle;

  /// « texte_officiel », « texte_juridique_international » ou « reference_seulement ».
  final String droits;
  final String? urlSource;
  final String? notes;
  final String? fichier;
  final String? empreinte;
  final int? nombrePages;
  final int nombrePagesTexte;

  bool get referenceSeulement => droits == 'reference_seulement';
}

class PageResume {
  const PageResume({required this.numero, required this.ocr, required this.debut});

  final int numero;
  final bool ocr;
  final String debut;
}

class PageBiblio {
  const PageBiblio({
    required this.document,
    required this.numero,
    required this.ocr,
    required this.texte,
    this.confianceOcr,
    this.precedente,
    this.suivante,
  });

  final DocBiblio document;
  final int numero;
  final bool ocr;
  final double? confianceOcr;
  final String texte;
  final int? precedente;
  final int? suivante;
}

enum Categorie {
  tout('Tout'),
  textes('Textes'),
  tarif('Tarif'),
  dictionnaire('Dictionnaire'),
  bibliotheque('Bibliothèque');

  const Categorie(this.libelle);
  final String libelle;
}

class ResultatArticle {
  const ResultatArticle({
    required this.article,
    required this.documentTitreCourt,
    required this.extrait,
  });

  final ArticleResume article;
  final String documentTitreCourt;

  /// Extrait avec marqueurs \u0001 (début) et \u0002 (fin) de surlignage.
  final String extrait;
}

class ResultatTarif {
  const ResultatTarif({required this.ligne, required this.extrait});

  final LigneTarif ligne;
  final String extrait;
}

class ResultatTerme {
  const ResultatTerme({required this.terme, required this.extrait});

  final Terme terme;
  final String extrait;
}

class ResultatPage {
  const ResultatPage({
    required this.documentCode,
    required this.documentTitre,
    required this.page,
    required this.extrait,
  });

  final String documentCode;
  final String documentTitre;
  final int page;
  final String extrait;
}

class Rubrique<T> {
  const Rubrique({required this.elements, required this.total});

  const Rubrique.vide()
      : elements = const [],
        total = 0;

  final List<T> elements;
  final int total;
}

class ResultatsRecherche {
  const ResultatsRecherche({
    required this.requete,
    required this.articles,
    required this.tarif,
    required this.termes,
    required this.pages,
    this.articleDirect,
    this.ligneDirecte,
    this.simplifiee = false,
  });

  const ResultatsRecherche.vide(this.requete)
      : articles = const Rubrique.vide(),
        tarif = const Rubrique.vide(),
        termes = const Rubrique.vide(),
        pages = const Rubrique.vide(),
        articleDirect = null,
        ligneDirecte = null,
        simplifiee = false;

  final String requete;
  final Rubrique<ResultatArticle> articles;
  final Rubrique<ResultatTarif> tarif;
  final Rubrique<ResultatTerme> termes;
  final Rubrique<ResultatPage> pages;

  /// Article désigné directement par son numéro (« article 59 »).
  final ArticleResume? articleDirect;

  /// Ligne tarifaire désignée directement par son code complet.
  final LigneTarif? ligneDirecte;

  /// Vrai si la recherche plein texte a échoué et qu'une recherche simple a été faite.
  final bool simplifiee;

  int get total => articles.total + tarif.total + termes.total + pages.total;
}

// -----------------------------------------------------------------------------
// Fiscalité (paquets au schéma 4)

/// Régime douanier (arrêté A/2020/517, annexe A) ou code additionnel (annexe B).
class CodeRegime {
  const CodeRegime({required this.code, required this.libelle, this.groupe, this.baseJuridique, required this.statut});

  final String code;
  final String libelle;
  final String? groupe;
  final String? baseJuridique;
  final String statut;
}

/// Taux d'une ligne tarifaire selon une règle datée (tarif ou note circulaire).
class TauxDate {
  const TauxDate({
    required this.sigle,
    required this.libelle,
    required this.regle,
    required this.valeur,
    this.debut,
    this.fin,
    required this.priorite,
    required this.enVigueur,
    required this.statut,
    required this.source,
    this.interpretation,
  });

  final String sigle;
  final String libelle;
  final String regle;

  /// Valeur telle qu'imprimée (« 20 », « 35% », « ex »).
  final String valeur;
  final String? debut;
  final String? fin;
  final int priorite;
  final bool enVigueur;
  final String statut;
  final String source;
  final String? interpretation;
}

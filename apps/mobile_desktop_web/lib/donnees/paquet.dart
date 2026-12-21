import 'dart:convert';

import 'package:sqlite3/common.dart';

import '../calcul/decimal.dart';
import '../calcul/referentiel.dart';
import '../outils/texte.dart';
import 'modeles.dart';

/// Accès en lecture seule au paquet de données hors connexion (SQLite + FTS5),
/// produit par le backend (`python -m app.cli build-pack`).
class PaquetDonnees {
  PaquetDonnees(this._db) {
    _versionsDisponibles = _tableExiste('article_versions');
    _fiscaliteDisponible = _tableExiste('fiscal_rules');
  }

  /// Versions de schéma du paquet que ce client sait lire.
  static const schemasPris = {2, 3, 4};

  final CommonDatabase _db;
  late final bool _versionsDisponibles;
  late final bool _fiscaliteDisponible;
  ReferentielPaquet? _referentiel;

  final Map<String, DocumentTexte?> _documents = {};
  List<TypeTaxe>? _taxes;
  Map<String, String>? _meta;

  void fermer() => _db.close();

  // ---------------------------------------------------------------------------
  // Outils de lecture

  static int _entier(Object? v) {
    if (v is int) return v;
    if (v is BigInt) return v.toInt();
    return (v as num).toInt();
  }

  static int? _entierOuNul(Object? v) => v == null ? null : _entier(v);

  static String? _texteOuNul(Object? v) => v?.toString();

  bool _tableExiste(String nom) => _db.select(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
        [nom],
      ).isNotEmpty;

  // ---------------------------------------------------------------------------
  // Métadonnées

  Map<String, String> meta() => _meta ??= {
        for (final r in _db.select('SELECT key, value FROM meta'))
          r['key'] as String: r['value'] as String,
      };

  int get schema => int.tryParse(meta()['pack_schema'] ?? '') ?? 0;

  /// Lève une erreur si le paquet n'a pas un schéma connu.
  void verifierSchema() {
    if (!schemasPris.contains(schema)) {
      throw StateError(
        'Paquet de données au schéma $schema : ce client lit les schémas ${schemasPris.join(', ')}.',
      );
    }
  }

  bool get versionsDisponibles => _versionsDisponibles;

  // ---------------------------------------------------------------------------
  // Textes juridiques

  static const _colonnesDocument = '''
    d.id, d.code, d.title, d.short_title, d.reference, d.document_date, d.entry_into_force,
    d.status, d.status_label, d.notes, d.source_filename, d.source_sha256, d.source_kind, d.page_count,
    (SELECT count(*) FROM articles a WHERE a.document_id = d.id) AS nb_articles''';

  DocumentTexte _document(Row r) => DocumentTexte(
        id: _entier(r['id']),
        code: r['code'] as String,
        titre: r['title'] as String,
        titreCourt: r['short_title'] as String,
        reference: r['reference'] as String,
        dateDocument: _texteOuNul(r['document_date']),
        entreeEnVigueur: _texteOuNul(r['entry_into_force']),
        statut: r['status'] as String,
        statutLibelle: r['status_label'] as String,
        notes: _texteOuNul(r['notes']),
        fichierSource: _texteOuNul(r['source_filename']),
        empreinteSource: _texteOuNul(r['source_sha256']),
        natureSource: _texteOuNul(r['source_kind']),
        nombrePages: _entierOuNul(r['page_count']),
        nombreArticles: _entier(r['nb_articles']),
      );

  List<DocumentTexte> documents() => [
        for (final r in _db.select('SELECT $_colonnesDocument FROM documents d ORDER BY d.id'))
          _document(r),
      ];

  DocumentTexte? document(String code) => _documents.putIfAbsent(code, () {
        final r = _db.select('SELECT $_colonnesDocument FROM documents d WHERE d.code = ?', [code]);
        return r.isEmpty ? null : _document(r.first);
      });

  static const _colonnesResume =
      'a.id, d.code AS doc_code, a.number, a.label, a.sort_order, a.status, a.status_label, a.node_id';

  ArticleResume _resume(Row r) => ArticleResume(
        id: _entier(r['id']),
        documentCode: r['doc_code'] as String,
        numero: r['number'] as String,
        libelle: r['label'] as String,
        ordre: _entier(r['sort_order']),
        statut: r['status'] as String,
        statutLibelle: r['status_label'] as String,
        noeudId: _entierOuNul(r['node_id']),
      );

  Sommaire? sommaire(String code) {
    final doc = document(code);
    if (doc == null) return null;
    final noeuds = <int, NoeudSommaire>{};
    final parents = <int, int?>{};
    for (final r in _db.select(
      'SELECT id, parent_id, level, kind, label, title FROM nodes WHERE document_id = ? ORDER BY sort_order',
      [doc.id],
    )) {
      final id = _entier(r['id']);
      noeuds[id] = NoeudSommaire(
        id: id,
        nature: r['kind'] as String,
        libelle: r['label'] as String,
        titre: r['title'] as String,
        niveau: _entier(r['level']),
      );
      parents[id] = _entierOuNul(r['parent_id']);
    }
    final racines = <NoeudSommaire>[];
    for (final entree in noeuds.entries) {
      final parent = parents[entree.key];
      final noeudParent = parent == null ? null : noeuds[parent];
      if (noeudParent == null) {
        racines.add(entree.value);
      } else {
        noeudParent.enfants.add(entree.value);
      }
    }
    final articles = [
      for (final r in _db.select(
        'SELECT $_colonnesResume FROM articles a JOIN documents d ON d.id = a.document_id '
        'WHERE a.document_id = ? ORDER BY a.sort_order',
        [doc.id],
      ))
        _resume(r),
    ];
    final horsNoeud = <ArticleResume>[];
    for (final a in articles) {
      final noeud = a.noeudId == null ? null : noeuds[a.noeudId];
      if (noeud == null) {
        horsNoeud.add(a);
      } else {
        noeud.articles.add(a);
      }
    }
    return Sommaire(document: doc, racines: racines, articlesHorsNoeud: horsNoeud, articles: articles);
  }

  ArticleResume? articleResume(String code, String numero) {
    final r = _db.select(
      'SELECT $_colonnesResume FROM articles a JOIN documents d ON d.id = a.document_id '
      'WHERE d.code = ? AND a.number = ?',
      [code, numero],
    );
    return r.isEmpty ? null : _resume(r.first);
  }

  /// Article désigné par une saisie libre (« 356bis », « art. 59 »).
  ArticleResume? articleParSaisie(String code, String saisie) {
    final numero = normaliserNumeroArticle(saisie);
    return numero == null ? null : articleResume(code, numero);
  }

  ArticleComplet? article(String code, String numero) {
    final doc = document(code);
    if (doc == null) return null;
    final lignes = _db.select(
      'SELECT a.*, d.code AS doc_code FROM articles a JOIN documents d ON d.id = a.document_id '
      'WHERE d.code = ? AND a.number = ?',
      [code, numero],
    );
    if (lignes.isEmpty) return null;
    final r = lignes.first;
    final resume = _resume(r);

    ArticleResume? voisin(String comparaison, String ordre) {
      final v = _db.select(
        'SELECT $_colonnesResume FROM articles a JOIN documents d ON d.id = a.document_id '
        'WHERE a.document_id = ? AND a.sort_order $comparaison ? ORDER BY a.sort_order $ordre LIMIT 1',
        [doc.id, resume.ordre],
      );
      return v.isEmpty ? null : _resume(v.first);
    }

    final renvois = <Renvoi>[];
    final dejaVus = <String>{};
    for (final x in _db.select(
      'SELECT r.raw, $_colonnesResume FROM refs r JOIN articles a ON a.id = r.to_id '
      'JOIN documents d ON d.id = a.document_id WHERE r.from_id = ? ORDER BY a.sort_order, r.raw',
      [resume.id],
    )) {
      final texte = x['raw'] as String;
      if (dejaVus.add(texte)) {
        renvois.add(Renvoi(texte: texte, cible: _resume(x)));
      }
    }
    final citePar = [
      for (final x in _db.select(
        'SELECT DISTINCT $_colonnesResume FROM refs r JOIN articles a ON a.id = r.from_id '
        'JOIN documents d ON d.id = a.document_id WHERE r.to_id = ? ORDER BY a.sort_order',
        [resume.id],
      ))
        _resume(x),
    ];

    return ArticleComplet(
      resume: resume,
      document: doc,
      versionLibelle: r['version_label'] as String,
      contenuHtml: r['content_html'] as String,
      contenuTexte: r['content_text'] as String,
      pagePdfDebut: _entierOuNul(r['pdf_start']),
      pagePdfFin: _entierOuNul(r['pdf_end']),
      pageImprimeeDebut: _entierOuNul(r['printed_start']),
      pageImprimeeFin: _entierOuNul(r['printed_end']),
      valableDu: _texteOuNul(r['valid_from']),
      valableAu: _texteOuNul(r['valid_to']),
      noteEditoriale: _texteOuNul(r['editorial_note']),
      fichierSource: _texteOuNul(r['source_filename']),
      empreinteSource: _texteOuNul(r['source_sha256']),
      nombreVersions: _entier(r['version_count']),
      renvois: renvois,
      citePar: citePar,
      precedent: voisin('<', 'DESC'),
      suivant: voisin('>', 'ASC'),
    );
  }

  /// Versions publiques d'un article, de la plus ancienne à la plus récente
  /// (paquets au schéma 3 et suivants ; liste vide sinon).
  List<VersionArticle> versions(int articleId) {
    if (!_versionsDisponibles) return const [];
    return [
      for (final r in _db.select(
        'SELECT * FROM article_versions WHERE article_id = ? ORDER BY sort_order',
        [articleId],
      ))
        VersionArticle(
          libelle: r['version_label'] as String,
          statut: r['status'] as String,
          statutLibelle: r['status_label'] as String,
          courante: _entier(r['is_current']) == 1,
          contenuHtml: r['content_html'] as String,
          valableDu: _texteOuNul(r['valid_from']),
          valableAu: _texteOuNul(r['valid_to']),
          pagePdfDebut: _entierOuNul(r['pdf_start']),
          pagePdfFin: _entierOuNul(r['pdf_end']),
          noteEditoriale: _texteOuNul(r['editorial_note']),
          fichierSource: _texteOuNul(r['source_filename']),
        ),
    ];
  }

  // ---------------------------------------------------------------------------
  // Tarif

  VersionTarif? versionTarif() {
    final r = _db.select('SELECT * FROM tariff_versions LIMIT 1');
    if (r.isEmpty) return null;
    final x = r.first;
    return VersionTarif(
      code: x['code'] as String,
      titre: x['title'] as String,
      editionSh: x['hs_edition'] as String,
      statut: x['status'] as String,
      statutLibelle: x['status_label'] as String,
      notes: _texteOuNul(x['notes']),
    );
  }

  List<TypeTaxe> typesTaxes() => _taxes ??= [
        for (final r in _db.select('SELECT * FROM tax_types ORDER BY sort_order'))
          TypeTaxe(
            code: r['code'] as String,
            libelle: r['label'] as String,
            flux: r['flow'] as String,
            ordre: _entier(r['sort_order']),
            sources: [for (final s in jsonDecode(r['sources'] as String) as List) s.toString()],
            note: _texteOuNul(r['note']),
            statut: r['status'] as String,
          ),
      ];

  List<SectionTarif> sections() {
    final sections = <SectionTarif>[];
    int? courante;
    List<ChapitreResume> chapitres = [];
    for (final r in _db.select('SELECT * FROM hs_chapters ORDER BY number')) {
      final numero = _entierOuNul(r['section_number']) ?? 0;
      if (courante != numero) {
        chapitres = [];
        sections.add(SectionTarif(
          numero: numero,
          romain: _texteOuNul(r['section_roman']) ?? '',
          titre: _texteOuNul(r['section_title']) ?? '',
          notes: _texteOuNul(r['section_notes']),
          chapitres: chapitres,
        ));
        courante = numero;
      }
      chapitres.add(ChapitreResume(numero: _entier(r['number']), titre: r['title'] as String));
    }
    return sections;
  }

  ChapitreTarif _chapitre(Row r) => ChapitreTarif(
        numero: _entier(r['number']),
        titre: r['title'] as String,
        notes: _texteOuNul(r['notes']),
        sectionNumero: _entierOuNul(r['section_number']),
        sectionRomain: _texteOuNul(r['section_roman']),
        sectionTitre: _texteOuNul(r['section_title']),
        sectionNotes: _texteOuNul(r['section_notes']),
        pagePdf: _entierOuNul(r['pdf_page']),
      );

  ChapitreTarif? chapitre(int numero) {
    final r = _db.select('SELECT * FROM hs_chapters WHERE number = ?', [numero]);
    return r.isEmpty ? null : _chapitre(r.first);
  }

  static const _colonnesLigne = '''
    h.id, h.chapter, h.kind, h.code, h.code_digits, h.position, h.level, h.label, h.parent_labels,
    h.position_label, h.unit, h.category, h.pdf_page, h.status,
    (SELECT v.printed_value FROM tariff_values v WHERE v.hs_code_id = h.id AND v.tax_code = 'DD') AS dd''';

  LigneTarif _ligne(Row r) => LigneTarif(
        id: _entier(r['id']),
        chapitre: _entier(r['chapter']),
        nature: r['kind'] as String,
        code: r['code'] as String,
        codeChiffres: r['code_digits'] as String,
        position: r['position'] as String,
        niveau: _entier(r['level']),
        libelle: r['label'] as String,
        libellesParents: [
          for (final p in jsonDecode(r['parent_labels'] as String) as List) p.toString(),
        ],
        libellePosition: _texteOuNul(r['position_label']),
        unite: _texteOuNul(r['unit']),
        categorie: _texteOuNul(r['category']),
        pagePdf: _entierOuNul(r['pdf_page']),
        statut: r['status'] as String,
        droitDeDouane: _texteOuNul(r['dd']),
      );

  /// Positions et lignes d'un chapitre, dans l'ordre du tarif imprimé.
  List<LigneTarif> lignesDuChapitre(int numero) => [
        for (final r in _db.select(
          'SELECT $_colonnesLigne FROM hs_codes h WHERE h.chapter = ? '
          "ORDER BY h.position, CASE h.kind WHEN 'position' THEN 0 ELSE 1 END, h.code_digits",
          [numero],
        ))
          _ligne(r),
      ];

  /// Fiche d'une ligne tarifaire, désignée par son code (avec ou sans points).
  FicheTarif? fiche(String code) {
    final chiffres = code.replaceAll(RegExp(r'[^\d]'), '');
    final r = _db.select(
      "SELECT $_colonnesLigne FROM hs_codes h WHERE h.code_digits = ? ORDER BY CASE h.kind WHEN 'ligne' THEN 0 ELSE 1 END LIMIT 1",
      [chiffres],
    );
    if (r.isEmpty) return null;
    final ligne = _ligne(r.first);
    final chapitre = this.chapitre(ligne.chapitre);
    if (chapitre == null) return null;
    final taxes = {for (final t in typesTaxes()) t.code: t};
    final valeurs = <ValeurTaxe>[];
    for (final v in _db.select('SELECT * FROM tariff_values WHERE hs_code_id = ?', [ligne.id])) {
      final taxe = taxes[v['tax_code'] as String];
      if (taxe == null) continue;
      valeurs.add(ValeurTaxe(
        taxe: taxe,
        valeurImprimee: v['printed_value'] as String,
        tauxPourcent: _texteOuNul(v['rate_percent']),
        exonere: _entier(v['exempt']) == 1,
        statut: v['status'] as String,
        note: _texteOuNul(v['note']),
      ));
    }
    valeurs.sort((a, b) => a.taxe.ordre.compareTo(b.taxe.ordre));
    return FicheTarif(ligne: ligne, chapitre: chapitre, valeurs: valeurs, version: versionTarif());
  }

  int nombreLignesTarifaires() =>
      _entier(_db.select("SELECT count(*) AS n FROM hs_codes WHERE kind = 'ligne'").first['n']);

  // ---------------------------------------------------------------------------
  // Dictionnaire

  Terme _terme(Row r) => Terme(
        id: _entier(r['id']),
        terme: r['term'] as String,
        definition: r['definition'] as String,
        documentCode: r['document_code'] as String,
        numeroArticle: _texteOuNul(r['article_number']),
        numeroPoint: _entierOuNul(r['item_number']),
        pagePdf: _entierOuNul(r['pdf_page']),
        statut: r['status'] as String,
        statutLibelle: r['status_label'] as String,
      );

  List<Terme> termes() => [
        for (final r in _db.select('SELECT * FROM glossary ORDER BY term COLLATE NOCASE')) _terme(r),
      ];

  // ---------------------------------------------------------------------------
  // Bibliothèque de référence

  static const _colonnesBiblio = '''
    b.*, (SELECT count(*) FROM library_pages p WHERE p.document_code = b.code) AS nb_pages_texte''';

  DocBiblio _docBiblio(Row r) => DocBiblio(
        code: r['code'] as String,
        titre: r['title'] as String,
        reference: r['reference'] as String,
        type: r['doc_type'] as String,
        date: _texteOuNul(r['document_date']),
        statut: r['status'] as String,
        statutLibelle: r['status_label'] as String,
        droits: r['rights'] as String,
        urlSource: _texteOuNul(r['source_url']),
        notes: _texteOuNul(r['notes']),
        fichier: _texteOuNul(r['source_filename']),
        empreinte: _texteOuNul(r['source_sha256']),
        nombrePages: _entierOuNul(r['page_count']),
        nombrePagesTexte: _entier(r['nb_pages_texte']),
      );

  /// Documents datés de la bibliothèque, du plus récent au plus ancien.
  List<DocBiblio> textesRecents({int limite = 3}) => [
        for (final r in _db.select(
          'SELECT $_colonnesBiblio FROM library_documents b WHERE b.document_date IS NOT NULL '
          'ORDER BY b.document_date DESC LIMIT ?',
          [limite],
        ))
          _docBiblio(r),
      ];

  List<DocBiblio> documentsBibliotheque() => [
        for (final r in _db.select('SELECT $_colonnesBiblio FROM library_documents b ORDER BY b.doc_type, b.title'))
          _docBiblio(r),
      ];

  DocBiblio? documentBibliotheque(String code) {
    final r = _db.select('SELECT $_colonnesBiblio FROM library_documents b WHERE b.code = ?', [code]);
    return r.isEmpty ? null : _docBiblio(r.first);
  }

  /// Document de la bibliothèque correspondant à un fichier source (empreinte SHA-256).
  DocBiblio? documentParEmpreinte(String? empreinte) {
    if (empreinte == null) return null;
    final r = _db.select('SELECT $_colonnesBiblio FROM library_documents b WHERE b.source_sha256 = ?', [empreinte]);
    return r.isEmpty ? null : _docBiblio(r.first);
  }

  List<PageResume> pages(String code) => [
        for (final r in _db.select(
          'SELECT page, ocr, substr(text, 1, 160) AS debut FROM library_pages WHERE document_code = ? ORDER BY page',
          [code],
        ))
          PageResume(
            numero: _entier(r['page']),
            ocr: _entier(r['ocr']) == 1,
            debut: (r['debut'] as String).replaceAll(RegExp(r'\s+'), ' ').trim(),
          ),
      ];

  PageBiblio? page(String code, int numero) {
    final doc = documentBibliotheque(code);
    if (doc == null) return null;
    final r = _db.select('SELECT * FROM library_pages WHERE document_code = ? AND page = ?', [code, numero]);
    if (r.isEmpty) return null;
    final x = r.first;
    final prec = _db.select(
      'SELECT max(page) AS p FROM library_pages WHERE document_code = ? AND page < ?',
      [code, numero],
    );
    final suiv = _db.select(
      'SELECT min(page) AS p FROM library_pages WHERE document_code = ? AND page > ?',
      [code, numero],
    );
    return PageBiblio(
      document: doc,
      numero: numero,
      ocr: _entier(x['ocr']) == 1,
      confianceOcr: (x['ocr_confidence'] as num?)?.toDouble(),
      texte: x['text'] as String,
      precedente: _entierOuNul(prec.first['p']),
      suivante: _entierOuNul(suiv.first['p']),
    );
  }

  // ---------------------------------------------------------------------------
  // Recherche globale

  /// Recherche globale. Avec [texte] (code d'un texte juridique), la recherche
  /// porte sur les seuls articles de ce texte.
  ResultatsRecherche rechercher(
    String saisie, {
    Categorie filtre = Categorie.tout,
    int limite = 30,
    String? texte,
  }) {
    if (texte != null) filtre = Categorie.textes;
    final requete = saisie.trim();
    if (requete.isEmpty) return ResultatsRecherche.vide(requete);
    final fts = requeteFts(requete);
    final chiffres = chiffresCode(requete);
    bool veut(Categorie c) => filtre == Categorie.tout || filtre == c;
    final n = filtre == Categorie.tout ? 5 : limite;

    ArticleResume? articleDirect;
    if (veut(Categorie.textes) && RegExp(r'^\s*(art(icle)?\.?\s*)?\d+', caseSensitive: false).hasMatch(requete)) {
      final numero = normaliserNumeroArticle(requete);
      if (numero != null && RegExp(r'^\s*art', caseSensitive: false).hasMatch(requete)) {
        for (final doc in documents()) {
          if (texte == null || doc.code == texte) {
            articleDirect ??= articleResume(doc.code, numero);
          }
        }
      }
    }

    LigneTarif? ligneDirecte;
    if (chiffres != null && veut(Categorie.tarif)) {
      final r = _db.select(
        "SELECT $_colonnesLigne FROM hs_codes h WHERE h.code_digits = ? AND h.kind = 'ligne'",
        [chiffres],
      );
      if (r.isNotEmpty) ligneDirecte = _ligne(r.first);
    }

    var simplifiee = false;
    Rubrique<T> essayer<T>(Rubrique<T> Function() plein, Rubrique<T> Function() simple) {
      try {
        return plein();
      } on SqliteException {
        simplifiee = true;
        return simple();
      }
    }

    final articles = !veut(Categorie.textes) || fts == null
        ? const Rubrique<ResultatArticle>.vide()
        : essayer(() => _rechercherArticles(fts, n, texte), () => _rechercherArticlesSimple(requete, n, texte));
    final tarif = !veut(Categorie.tarif)
        ? const Rubrique<ResultatTarif>.vide()
        : chiffres != null
            ? _rechercherCodes(chiffres, n)
            : fts == null
                ? const Rubrique<ResultatTarif>.vide()
                : essayer(() => _rechercherTarif(fts, n), () => const Rubrique<ResultatTarif>.vide());
    final termes = !veut(Categorie.dictionnaire) || fts == null
        ? const Rubrique<ResultatTerme>.vide()
        : essayer(() => _rechercherTermes(fts, n), () => const Rubrique<ResultatTerme>.vide());
    final pages = !veut(Categorie.bibliotheque) || fts == null
        ? const Rubrique<ResultatPage>.vide()
        : essayer(() => _rechercherPages(fts, n), () => const Rubrique<ResultatPage>.vide());

    return ResultatsRecherche(
      requete: requete,
      articles: articles,
      tarif: tarif,
      termes: termes,
      pages: pages,
      articleDirect: articleDirect,
      ligneDirecte: ligneDirecte,
      simplifiee: simplifiee,
    );
  }

  int _compter(String table, String fts) =>
      _entier(_db.select('SELECT count(*) AS n FROM $table WHERE $table MATCH ?', [fts]).first['n']);

  Rubrique<ResultatArticle> _rechercherArticles(String fts, int limite, String? texte) {
    final filtreTexte = texte == null ? '' : 'AND d.code = ? ';
    final parametres = [fts, ?texte];
    final elements = [
      for (final r in _db.select(
        'SELECT $_colonnesResume, d.short_title, '
        "snippet(articles_fts, 1, char(1), char(2), '…', 24) AS extrait "
        'FROM articles_fts JOIN articles a ON a.id = articles_fts.rowid '
        'JOIN documents d ON d.id = a.document_id '
        'WHERE articles_fts MATCH ? $filtreTexte'
        'ORDER BY rank LIMIT ?',
        [...parametres, limite],
      ))
        ResultatArticle(
          article: _resume(r),
          documentTitreCourt: r['short_title'] as String,
          extrait: r['extrait'] as String,
        ),
    ];
    final total = texte == null
        ? _compter('articles_fts', fts)
        : _entier(_db.select(
            'SELECT count(*) AS n FROM articles_fts JOIN articles a ON a.id = articles_fts.rowid '
            'JOIN documents d ON d.id = a.document_id WHERE articles_fts MATCH ? $filtreTexte',
            parametres,
          ).first['n']);
    return Rubrique(elements: elements, total: total);
  }

  /// Recherche de secours sans FTS5 (sensible aux accents).
  Rubrique<ResultatArticle> _rechercherArticlesSimple(String saisie, int limite, String? texte) {
    final motif = '%${saisie.replaceAll('%', '').replaceAll('_', '')}%';
    final lignes = _db.select(
      'SELECT $_colonnesResume, d.short_title, substr(a.content_text, 1, 200) AS extrait '
      'FROM articles a JOIN documents d ON d.id = a.document_id '
      'WHERE (a.content_text LIKE ? OR a.label LIKE ?) ${texte == null ? '' : 'AND d.code = ? '}'
      'ORDER BY a.document_id, a.sort_order',
      [motif, motif, ?texte],
    );
    return Rubrique(
      elements: [
        for (final r in lignes.take(limite))
          ResultatArticle(
            article: _resume(r),
            documentTitreCourt: r['short_title'] as String,
            extrait: r['extrait'] as String,
          ),
      ],
      total: lignes.length,
    );
  }

  Rubrique<ResultatTarif> _rechercherCodes(String chiffres, int limite) {
    final lignes = _db.select(
      "SELECT $_colonnesLigne FROM hs_codes h WHERE h.code_digits LIKE ? || '%' "
      "ORDER BY h.code_digits, CASE h.kind WHEN 'position' THEN 0 ELSE 1 END LIMIT ?",
      [chiffres, limite],
    );
    final total = _entier(_db.select(
      "SELECT count(*) AS n FROM hs_codes WHERE code_digits LIKE ? || '%'",
      [chiffres],
    ).first['n']);
    return Rubrique(
      elements: [for (final r in lignes) ResultatTarif(ligne: _ligne(r), extrait: r['label'] as String)],
      total: total,
    );
  }

  Rubrique<ResultatTarif> _rechercherTarif(String fts, int limite) {
    final elements = [
      for (final r in _db.select(
        'SELECT $_colonnesLigne, highlight(hs_codes_fts, 1, char(1), char(2)) AS extrait '
        'FROM hs_codes_fts JOIN hs_codes h ON h.id = hs_codes_fts.rowid '
        'WHERE hs_codes_fts MATCH ? ORDER BY rank LIMIT ?',
        [fts, limite],
      ))
        ResultatTarif(ligne: _ligne(r), extrait: r['extrait'] as String),
    ];
    return Rubrique(elements: elements, total: _compter('hs_codes_fts', fts));
  }

  Rubrique<ResultatTerme> _rechercherTermes(String fts, int limite) {
    final elements = [
      for (final r in _db.select(
        "SELECT g.*, snippet(glossary_fts, 1, char(1), char(2), '…', 24) AS extrait "
        'FROM glossary_fts JOIN glossary g ON g.id = glossary_fts.rowid '
        'WHERE glossary_fts MATCH ? ORDER BY rank LIMIT ?',
        [fts, limite],
      ))
        ResultatTerme(terme: _terme(r), extrait: r['extrait'] as String),
    ];
    return Rubrique(elements: elements, total: _compter('glossary_fts', fts));
  }

  Rubrique<ResultatPage> _rechercherPages(String fts, int limite) {
    final elements = [
      for (final r in _db.select(
        'SELECT p.document_code, p.page, b.title, '
        "snippet(library_pages_fts, 0, char(1), char(2), '…', 24) AS extrait "
        'FROM library_pages_fts JOIN library_pages p ON p.id = library_pages_fts.rowid '
        'JOIN library_documents b ON b.code = p.document_code '
        'WHERE library_pages_fts MATCH ? ORDER BY rank LIMIT ?',
        [fts, limite],
      ))
        ResultatPage(
          documentCode: r['document_code'] as String,
          documentTitre: r['title'] as String,
          page: _entier(r['page']),
          extrait: (r['extrait'] as String).replaceAll(RegExp(r'\s+'), ' '),
        ),
    ];
    return Rubrique(elements: elements, total: _compter('library_pages_fts', fts));
  }

  // ---------------------------------------------------------------------------
  // Fiscalité (schéma 4) : référentiel du calculateur

  /// Le paquet contient le référentiel fiscal (règles datées, régimes).
  bool get fiscaliteDisponible => _fiscaliteDisponible;

  /// Référentiel lu par le moteur de calcul (mêmes règles que le serveur).
  ReferentielPaquet referentielFiscal() => _referentiel ??= ReferentielPaquet._(this);

  CodeRegime _codeRegime(Row r) => CodeRegime(
        code: r['code'] as String,
        libelle: r['label'] as String,
        groupe: _texteOuNul(r['group_label']),
        baseJuridique: _texteOuNul(r['legal_basis']),
        statut: r['status'] as String,
      );

  List<CodeRegime> regimesDouaniers() => !_fiscaliteDisponible
      ? const []
      : [for (final r in _db.select('SELECT * FROM customs_regimes ORDER BY code')) _codeRegime(r)];

  List<CodeRegime> codesAdditionnels() => !_fiscaliteDisponible
      ? const []
      : [for (final r in _db.select('SELECT * FROM additional_codes ORDER BY code')) _codeRegime(r)];

  /// Régimes fiscaux (droits dus) d'un régime douanier, par code additionnel.
  List<RegimeFiscal> regimesFiscaux(String regime) => !_fiscaliteDisponible
      ? const []
      : [
          for (final r in _db.select(
            'SELECT * FROM regime_tax_sets WHERE regime_code = ? ORDER BY additional_code',
            [regime],
          ))
            _regimeFiscal(r),
        ];

  RegimeFiscal _regimeFiscal(Row r) => RegimeFiscal(
        regime: r['regime_code'] as String,
        codeAdditionnel: r['additional_code'] as String,
        libelle: r['label'] as String,
        texte: _texteOuNul(r['taxes_text']),
        nature: r['nature'] as String,
        composantes: [
          for (final c in jsonDecode(r['components'] as String) as List)
            {for (final e in (c as Map).entries) e.key as String: e.value.toString()},
        ],
        baseJuridique: _texteOuNul(r['legal_basis']),
        statut: r['status'] as String,
      );

  /// Taux d'une ligne tarifaire selon les règles datées, à une date ISO.
  List<TauxDate> tauxDates(String code, String jour) {
    if (!_fiscaliteDisponible) return const [];
    final ref = referentielFiscal();
    final ligne = ref.ligne(code);
    if (ligne == null) return const [];
    final out = <TauxDate>[];
    for (final r in ref.regles()) {
      if (r.sens == 'declaration') continue;
      String? valeur;
      if (r.tauxSource == 'liste') {
        final t = ref.tauxListe(r.code, ligne.code);
        if (t == null) continue;
        valeur = '$t%';
      } else if (r.tauxSource == 'tarif') {
        valeur = ligne.valeurs[r.sigle];
        if (valeur == null) continue;
      } else {
        continue;
      }
      out.add(TauxDate(
        sigle: r.sigle,
        libelle: r.libelle,
        regle: r.code,
        valeur: valeur,
        debut: r.debut,
        fin: r.fin,
        priorite: r.priorite,
        enVigueur: r.enVigueur(jour),
        statut: r.statut,
        source: r.source,
        interpretation: r.interpretation,
      ));
    }
    return out;
  }
}

/// Référentiel fiscal lu dans le paquet hors connexion.
class ReferentielPaquet implements Referentiel {
  ReferentielPaquet._(this._p);

  final PaquetDonnees _p;
  List<RegleFiscale>? _regles;
  Map<String, Map<String, Decimal>>? _listes;
  Map<String, String>? _sigles;
  final Map<String, LigneFiscale?> _lignes = {};
  final Map<String, RegimeFiscal?> _regimes = {};

  @override
  String get version => 'paquet ${_p.meta()['version'] ?? '?'}';

  @override
  LigneFiscale? ligne(String code) => _lignes.putIfAbsent(code, () {
        final r = _p._db.select("SELECT id, code, label, unit FROM hs_codes WHERE kind = 'ligne' AND code = ?", [code]);
        if (r.isEmpty) return null;
        final valeurs = {
          for (final v in _p._db.select(
            'SELECT tax_code, printed_value FROM tariff_values WHERE hs_code_id = ?',
            [r.first['id']],
          ))
            v['tax_code'] as String: v['printed_value'] as String,
        };
        return LigneFiscale(
          code: r.first['code'] as String,
          libelle: r.first['label'] as String,
          unite: PaquetDonnees._texteOuNul(r.first['unit']),
          valeurs: valeurs,
        );
      });

  static Decimal? _decimal(Object? v) => v == null ? null : Decimal.lire(v.toString());

  @override
  List<RegleFiscale> regles() => _regles ??= [
        for (final r in _p._db.select('SELECT * FROM fiscal_rules ORDER BY calc_order, code'))
          RegleFiscale(
            code: r['code'] as String,
            sigle: r['tax_code'] as String,
            libelle: r['label'] as String,
            sens: r['flow'] as String,
            type: r['calc_type'] as String,
            tauxSource: r['rate_source'] as String,
            taux: _decimal(r['rate_percent']),
            montant: _decimal(r['amount']),
            assiette: r['base'] as String,
            ordre: PaquetDonnees._entier(r['calc_order']),
            debut: PaquetDonnees._texteOuNul(r['valid_from']),
            fin: PaquetDonnees._texteOuNul(r['valid_to']),
            priorite: PaquetDonnees._entier(r['priority']),
            statut: r['status'] as String,
            source: r['source_page'] == null
                ? r['source_reference'] as String
                : '${r['source_reference']} (page ${r['source_page']})',
            assietteReference: PaquetDonnees._texteOuNul(r['base_reference']),
            interpretation: PaquetDonnees._texteOuNul(r['interpretation']),
          ),
      ];

  @override
  Decimal? tauxListe(String regle, String code) {
    final listes = _listes ??= () {
      final m = <String, Map<String, Decimal>>{};
      for (final r in _p._db.select('SELECT rule_code, hs_code, rate_percent FROM fiscal_rule_rates WHERE in_tariff = 1')) {
        (m[r['rule_code'] as String] ??= {})[r['hs_code'] as String] = Decimal.lire(r['rate_percent'] as String);
      }
      return m;
    }();
    return listes[regle]?[code];
  }

  @override
  RegimeFiscal? regimeFiscal(String regime, String codeAdditionnel) => _regimes.putIfAbsent('$regime-$codeAdditionnel', () {
        final r = _p._db.select(
          'SELECT * FROM regime_tax_sets WHERE regime_code = ? AND additional_code = ?',
          [regime, codeAdditionnel],
        );
        return r.isEmpty ? null : _p._regimeFiscal(r.first);
      });

  @override
  String? libelleSigle(String sigle) => (_sigles ??= {
        for (final r in _p._db.select('SELECT code, label FROM fiscal_taxes')) r['code'] as String: r['label'] as String,
      })[sigle];
}

# Sources de données

Ce fichier recense chaque document source, son état, son empreinte, la méthode d'extraction et le statut des données qui en sont tirées. Aucune donnée ne peut entrer dans l'application sans une ligne dans ce fichier.

Statuts des données (§10 du cahier des charges) : Brouillon, Importé, À vérifier, Validé, Publié, Abrogé, Archivé. Seul un expert réglementaire peut faire passer une donnée à « Validé ».

## 1. Documents disponibles

### 1.1 Code des douanes de la République de Guinée

| Champ | Valeur |
|---|---|
| Référence | Loi L/2015/007/1 du 25 mai 2015 portant Code des Douanes de la République de Guinée |
| Émetteur indiqué | République de Guinée, Ministère du Budget, Direction générale des Douanes |
| Fichier | `documents/official/code-des-douanes-guinee-2015.pdf` |
| SHA-256 | `35d3ace9b73ea2e56ab32054795e500be03a308e5f7b1bada45ab456f8c4da50` |
| Pages | 200 (PDF numérique, couche texte présente). Corps du texte : pages PDF 4 à 189. Table des matières : pages 190 à 200. |
| Pagination imprimée | Numéro imprimé = numéro de page PDF + 3 (page PDF 4 = page imprimée 7). |
| Date d'entrée en vigueur | À la promulgation (art. 466). Date de promulgation non indiquée dans le document. |
| Extraction | `scripts/import/parse_code_douanes.py` (PyMuPDF) : lecture des polices et tailles pour détecter titres, chapitres, sections, sous-sections, paragraphes, subdivisions A à E et articles ; recollage des césures à l'aide d'un vocabulaire calculé sur le document ; gras conservé. |
| Résultat | `data/extracted/code_douanes.json` : 13 titres, 57 chapitres, 90 sections ou sous-chapitres, 4 sous-sections, 67 paragraphes, 24 subdivisions, 467 articles (1 à 466 et 356 bis). |
| Contrôle | Concordance mot à mot avec le PDF : 45 548 mots, 0 écart (`scripts/validation/controle_donnees_juridiques.py`). |
| Statut des données | **Importé**. Passera à « Validé » après relecture par un expert réglementaire. |
| Interprétations faites à l'import | « Article 347 1 : » lu comme « Article 347 : 1. » ; « Article 434 ; » lu comme « Article 434 : » ; « SOUS-CHAPITRE 2. ENTREPÔTS INDUSTRIELS » traité comme un intitulé de même niveau qu'une section. |
| Lacunes | Pages d'origine non conservées dans les données actuelles (correction en phase 2). |

### 1.2 Statut particulier du personnel de l'Administration des Douanes

| Champ | Valeur |
|---|---|
| Référence | Loi ordinaire N° L/2019/0057/AN portant Statut particulier du personnel de l'Administration des Douanes |
| Adoption | Assemblée nationale, Conakry, 30 décembre 2019 (date lue sur un tampon) |
| Signataires indiqués | Bakary DIAKITÉ, Troisième Secrétaire parlementaire ; Claude Kory KONDIANO, Président de l'Assemblée nationale |
| Texte remplacé | Décret D/2011/N° 294/PRG/SGG du 06 décembre 2011 (art. 61) |
| Fichier | `documents/official/statut-particulier-personnel-douanes-2019.pdf` |
| SHA-256 | `412c5c227292b849d4a9d6e215c05ca66a93e644c90386629551bb3646b00852` |
| Pages | 16, document scanné, **aucune couche texte** |
| Extraction | Rendu des pages à 300 ppp, recadrage des marges, OCR Tesseract 5 en français. Sorties brutes : `data/raw/statut_ocr/`. Puis relecture visuelle page par page et transcription dans `scripts/import/statut_particulier_transcription.py`. |
| Correction appliquée | Erreurs d'OCR seulement (puces, lettres mal lues, coupures de colonnes). Les maladresses du texte original sont conservées. |
| Résultat | `data/extracted/statut_particulier.json` : préambule, 9 chapitres, 63 articles. |
| Statut des données | **À vérifier** : aucune relecture humaine contre l'original. |
| Points à vérifier | Art. 8 contre art. 2 (nombre de grades) ; art. 41 (renvoi à l'art. 37) ; art. 3 (arrêté de concordance non fourni) ; date de promulgation et de publication au Journal officiel. |

## 2. Documents attendus et non fournis

| Document (§4 du cahier des charges) | Modules qui en dépendent | Format souhaité |
|---|---|---|
| Note circulaire N°000001/MB/DGD/SC/DU du 3 janvier 2024 (TEC) | 07, 08, 09 | PDF |
| Tarif extérieur commun de la CEDEAO | 05, 06, 07, 09, 10 | Excel ou CSV de préférence, sinon PDF |
| Nomenclature du Système harmonisé (avec notes) | 05, 06 | Excel ou CSV de préférence |
| Lois de finances applicables | 08, 09, 10, 18 | PDF |
| Code général des impôts | 08, 09 (TVA, accises) | PDF |
| Textes relatifs aux exonérations | 18 | PDF |
| Décrets, arrêtés, circulaires et instructions douanières | 03, 04, 13, 17, 24 | PDF |
| Arrêté conjoint de concordance des grades civils et militaires (art. 3 du Statut) | 04 | PDF |
| Documents relatifs aux codes additionnels | 05, 08 | Excel ou PDF |
| Guides SYDONIA World | 14 | PDF |
| Documents du Guichet unique du commerce extérieur (GUCEG) | 15 | PDF ou liens officiels |
| Liste des structures douanières (adresses, coordonnées publiques) | 22 | Excel ou CSV |
| Taux de change de référence et leur source | 09 | Source officielle à désigner |

## 2 bis. Sources officielles repérées en ligne (21 décembre 2026)

Recherche faite sur le site de la Direction générale des Douanes (dgd.gov.gn) et sur celui du Journal officiel (journal-officiel.sgg.gov.gn). Catalogue complet : `documents/sources/sources_officielles.json` (41 documents, environ 101 Mo, plus 2 fichiers du Journal officiel). Téléchargement : `scripts/import/telecharger_sources.py`, en attente de l'ouverture de ces deux domaines dans les réglages réseau de l'environnement.

| Document attendu | Source repérée | État |
|---|---|---|
| TEC CEDEAO et nomenclature SH | TEC version SH 2022, version Guinée (DGD, 9,5 Mo) | Repéré |
| Note circulaire N°000001 du 3 janvier 2024 | DGD, rubrique « Actes du DG » (1,8 Mo) | Repéré |
| Lois de finances | LFI 2026 (Loi L/2026/010/CNT, JO spécial n°04-2026) ; LFI 2010 à 2020 (DGD) | Repéré ; LFR 2026 non encore publiée en ligne |
| Code général des impôts | Seul un « projet de CGI » est publié (mbudget.gov.gn) | **Non retenu** : un projet n'est pas un texte en vigueur |
| Textes d'exonération | Exonérations exceptionnelles, formulaires d'actes, décrets intrants (D/97/205) et ONG (DGD) | Repéré |
| Décrets, arrêtés, circulaires | Arrêté 517/2020 (régimes), arrêté d'application du TEC, notes circulaires 2023-2024, interdictions, contentieux (DGD) | Repéré |
| Code des douanes consolidé | Version modifiée par la loi de finances 2017 (JO) | Repéré : servira de version 2 des articles modifiés |
| SYDONIA World | « Dédouanement dans les bureaux informatisés » (DGD) | Repéré, partiel |
| GUCEG | Guides DDI/DDE, e-voyage, manifestes (guceg.gov.gn) | Référencés par lien seulement : « reproduction interdite sans accord préalable » |
| Annuaire | « Attributions et organisation de la DGD » (DGD) | Repéré : structures, sans coordonnées |
| Arrêté de concordance des grades (art. 3 du Statut) | — | Non trouvé |

## 3. Règles d'utilisation

1. Ne jamais inventer une donnée absente des documents.
2. Toute donnée incertaine porte le statut « À vérifier ».
3. Les codes tarifaires sont stockés en chaînes de caractères pour préserver les zéros initiaux.
4. Chaque donnée garde son document, sa page d'origine et sa date d'import.
5. Les données de démonstration sont stockées dans `data/fixtures/`, marquées `demo: true`, et ne sont jamais chargées en production.

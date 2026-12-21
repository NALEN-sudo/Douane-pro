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
| Lacunes | Aucune pour les pages : pages PDF et imprimées conservées par article depuis la phase 1. |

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

## 2 bis. Sources officielles téléchargées (21 décembre 2026)

Téléchargées depuis le site de la Direction générale des Douanes (dgd.gov.gn) et celui du Journal officiel (journal-officiel.sgg.gov.gn), après autorisation de ces deux domaines par le porteur du projet.

- Catalogue : `documents/sources/sources_officielles.json` (41 documents, catégorie, modules, priorité).
- Registre : `documents/sources/registre.json` (URL, date de téléchargement, taille, SHA-256, en-têtes). Les 41 tailles correspondent exactement aux tailles annoncées par les serveurs.
- Empreintes : `documents/official/SHA256SUMS`. Fichiers rangés par catégorie dans `documents/official/<catégorie>/`.
- Téléchargement reproductible : `python3 -I scripts/import/telecharger_sources.py` (reprise, contrôle de taille, déjà-présents ignorés).
- Texte par page : `python3 -I scripts/import/extraire_texte_sources.py` → `data/raw/texte/<id>/page-NNN.txt` et `meta.json`. Couche texte native quand elle existe ; sinon Tesseract `fra` à 300 dpi (environ 230 pages, confiance moyenne par page enregistrée). **Tout texte issu de l'OCR est « À vérifier ».**
- Fiches de bibliothèque : `scripts/import/preparer_bibliotheque.py` → `data/extracted/bibliotheque.json`. Les dates ne sont renseignées que lorsque l'intitulé officiel les donne.

### Droits de reproduction

| Nature | Documents | Traitement |
|---|---|---|
| Textes officiels (lois, décrets, arrêtés, notes circulaires, tarif, codes) | 35 | Texte intégral dans la bibliothèque et le paquet hors ligne |
| Accords de l'OMC (règles d'origine, évaluation en douane) | 2 | Texte intégral ; conditions de reproduction à vérifier |
| Publications de l'Organisation mondiale des douanes : glossaire, manuel sur le transit, mainlevée, contrôle a posteriori | 4 | Mention « tous droits de reproduction réservés » : **fiche et lien seulement**. Fichiers et textes exclus du dépôt (`.gitignore`) et du paquet ; retéléchargeables par le script |
| Guides du GUCEG | — | « Reproduction interdite sans accord préalable » : non téléchargés, lien seulement |

### Données extraites

| Source | Extraction | Résultat | Contrôles | Statut |
|---|---|---|---|---|
| TEC CEDEAO, version SH 2022 (Guinée), DGD, 414 p., SHA-256 `305caa525d340046dd206c34525798f8800bb04f1daa9fe764cd4eb8eba659c9` | `scripts/import/parse_tec.py` : reconstitution des rangées du tableau à partir de la position des mots | `data/extracted/tec_sh2022.json` : 21 sections, 97 chapitres avec leurs notes, 1 226 positions, 6 379 lignes tarifaires, 9 valeurs par ligne (Cat., Us, DD, RTL, AC, TVA, PC, CA, DFE) | 0 doublon ; codes en ordre croissant ; 6 375 libellés sur 6 379 dont chaque mot figure sur la page source ; 0 ligne ou position sans libellé ; catégorie et DD cohérents avec l'arrêté d'application (art. 8) pour 6 356 lignes — **23 discordances signalées**, valeurs gardées telles qu'imprimées ; 10 rangées avec valeurs mais sans code (dont « Essence d'auto ordinaire ») signalées et non importées. Rapport : `data/exports/rapport_tec_sh2022.md` | À vérifier |
| Sigles des colonnes du TEC | Lecture de l'arrêté d'application du TEC (art. 6 à 9) et des abréviations de l'arrêté 517/2020 | DD, RTL, TVA, PC, CA, DFE définis par les textes ; AC = Accises déduit de l'ordre de l'article 9 ; « Us » et le renvoi « ** » non définis | — | À vérifier (AC, Us) |
| Article 1er du Code des douanes | `scripts/import/preparer_bibliotheque.py` | `data/extracted/glossaire_code_douanes.json` : 28 définitions avec leur numéro | Texte déjà contrôlé mot à mot (phase 0) | Importé |
| Code « modifié par la loi de finances 2017 » (consolidation droit-afrique.com publiée sur le site du Journal officiel, 117 p.) | `scripts/validation/comparer_code_consolide.py` : comparaison mot à mot, article par article | Articles 59 et 75 portant la mention « (L.F.2017) » → nouvelles versions ; 18 autres articles différents de plus de 3 mots sans mention → note de vérification ; article 330 absent de la consolidation → note | Rapport : `data/exports/rapport_comparaison_code_2017.md` | À vérifier |
| Loi de finances initiale 2026 (Loi L/2026/010/CNT du 31 mars 2026, JO spécial n° 04-2026), 28 p. OCR | Texte par page | Bibliothèque | Constat : ses dispositions fiscales (art. 11 à 15) modifient le CGI ; l'article 16 crée une prime de rendement de la DGD ; **aucune modification des taux du tarif douanier** n'y figure | À vérifier |

### Toujours manquant

| Document | Situation |
|---|---|
| Code général des impôts en vigueur | Seul un « projet de CGI » est publié (mbudget.gov.gn) : non retenu |
| Loi de finances rectificative 2026 | Non trouvée en ligne |
| Loi de finances 2017 elle-même | Non trouvée ; ses effets ne sont connus que par la consolidation |
| Arrêté de concordance des grades (art. 3 du Statut) | Non trouvé |
| Guides SYDONIA World | Seul « Dédouanement dans les bureaux informatisés » est disponible |
| Annuaire (coordonnées des bureaux) | « Attributions et organisation de la DGD » donne les structures, sans coordonnées |

## 3. Règles d'utilisation

1. Ne jamais inventer une donnée absente des documents.
2. Toute donnée incertaine porte le statut « À vérifier ».
3. Les codes tarifaires sont stockés en chaînes de caractères pour préserver les zéros initiaux.
4. Chaque donnée garde son document, sa page d'origine et sa date d'import.
5. Les données de démonstration sont stockées dans `data/fixtures/`, marquées `demo: true`, et ne sont jamais chargées en production.

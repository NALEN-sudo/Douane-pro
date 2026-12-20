# Rapport d'intégrité des données juridiques — phase 0

Date : 2026-12-20. Script : `scripts/validation/controle_donnees_juridiques.py`.

## Sources

| Document | Fichier | Pages | SHA-256 |
|---|---|---|---|
| Code des douanes (Loi L/2015/007/1) | code-des-douanes-guinee-2015.pdf | 200 | `35d3ace9b73ea2e5…` |
| Statut particulier (Loi L/2019/0057/AN) | statut-particulier-personnel-douanes-2019.pdf | 16 (scan) | `412c5c227292b849…` |

## Code des douanes

- Articles extraits : **467** (numéros 1 à 466, plus 356 bis).
- Numéros manquants : aucun. Doublons : aucun. Articles vides : aucun.
- Structure : 13 titres, 57 chapitres, 90 sections ou sous-chapitres, 4 sous-sections, 67 paragraphes, 24 subdivisions lettrées. Ces nombres correspondent à la table des matières du PDF.
- Concordance du texte : 45548 mots dans le PDF, 45548 mots extraits, **0 écart** (ratio 1.0).
- Champs présents par article : id, k, lab, n, p.

## Statut particulier

- Articles transcrits : **63** en 9 chapitres. Numéros manquants : aucun. Doublons : aucun.
- Méthode : OCR Tesseract (fra) + relecture visuelle page par page par l'assistant ; relecture humaine non faite.

## Anomalies et points à vérifier

| Document | Gravité | Constat | Traitement prévu |
|---|---|---|---|
| Code | Majeure | Les références aux pages originales ne sont pas conservées dans les données extraites (exigence §4.1 et §10). | Phase 2 : réextraire avec le numéro de page PDF et le numéro de page imprimé. |
| Code et Statut | Majeure | Aucune métadonnée réglementaire par article : statut, version, date d'entrée en vigueur, auteur et date de validation (§10). | Phase 2 : modèle legal_articles + legal_versions ; statut initial « Importé » (Code) et « À vérifier » (Statut). |
| Statut | Majeure | Texte issu d'un scan : la transcription n'a pas été relue par une personne habilitée. | Statut « À vérifier » jusqu'à validation par un expert réglementaire. |
| Statut | À vérifier | Article 8 : « six (06) grades et un (01), à titre exceptionnel », alors que l'article 2 énumère 14 grades répartis en 4 corps. | Ne pas trancher : afficher les deux dispositions et signaler la contradiction dans le module Grades. |
| Statut | À vérifier | Article 41 renvoie aux sanctions « prévues à l'Article 37 » ; la liste des sanctions figure à l'article 38. | Conserver le texte tel quel ; note éditoriale « À vérifier ». |
| Statut | À vérifier | Article 3 : la concordance des grades civils et militaires dépend d'un arrêté conjoint non fourni. | Module Grades : concordance indiquée « non disponible » tant que l'arrêté n'est pas versé. |
| Statut | Mineure | Numéro de la loi lu sur un tampon manuscrit (L/2019/0057/AN) ; date d'adoption lue sur un tampon (30 décembre 2019). Date de promulgation et de publication au JO inconnues. | À confirmer sur la version publiée au Journal officiel. |
| Code | Mineure | Coquilles du document source conservées (ex. « MARCHANDISSES », « Article 347 1 : » interprété comme « Article 347 : 1. », « Article 434 ; »). | Conserver le texte ; documenter chaque interprétation dans le rapport d'import. |
| Code | Information | Le Code ne comporte pas de « livres » : sa structure est Titre > Chapitre > Section/Sous-chapitre > Sous-section > Paragraphe > subdivisions A à E. | Adapter le modèle de navigation (le niveau « livre » reste vide). |
| Application V1 | Majeure | Nom « Douanes GN » et identifiant « gn.douanes.textes » pouvant laisser croire à un service officiel (§2). | Renommer en DOUANE GUINÉE PRO, identifiant neutre, mention « application non officielle » visible. |

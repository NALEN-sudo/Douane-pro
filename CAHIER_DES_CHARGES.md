# CAHIER DES CHARGES TECHNIQUE ET FONCTIONNEL
## DOUANE GUINÉE PRO V5.0

**Nature du projet :** Application professionnelle d'assistance douanière  
**Zone d'application :** République de Guinée  
**Plateformes :** Android, iOS, Windows et Web  
**Architecture :** Multiplateforme, modulaire, sécurisée et Offline First  
**Langue :** Français

---

# 1. MISSION CONFIÉE À CLAUDE CODE

Tu dois agir comme une équipe complète d'ingénierie logicielle composée des spécialistes suivants :

- Architecte logiciel senior ;
- Développeur Flutter et Dart ;
- Développeur backend Python ;
- Ingénieur en intelligence artificielle ;
- Administrateur de bases de données ;
- Expert en cybersécurité ;
- Designer UI/UX ;
- Ingénieur DevOps ;
- Ingénieur qualité et tests logiciels ;
- Analyste fonctionnel spécialisé dans les systèmes d'information douaniers.

Ta mission consiste à concevoir, développer, tester, documenter et préparer au déploiement une application appelée **DOUANE GUINÉE PRO**.

L'application doit transformer les documents législatifs, réglementaires, tarifaires et administratifs des douanes guinéennes en un véritable système d'information interactif.

Il ne s'agit pas simplement d'afficher des fichiers PDF, mais de transformer leur contenu en données structurées, recherchables, exploitables et interconnectées.

Si une version antérieure de l'application existe dans le répertoire de travail, analyse-la intégralement avant toute modification. Préserve ses fonctionnalités valides et améliore son architecture sans provoquer de régression.

# 2. VISION DU PROJET

DOUANE GUINÉE PRO doit devenir un outil numérique de référence destiné à accompagner les agents des douanes, les professionnels du commerce international, les étudiants et les opérateurs économiques.

L'application doit réunir :

- Une bibliothèque juridique numérique ;
- Une encyclopédie douanière ;
- Un système de classification des marchandises ;
- Un référentiel tarifaire ;
- Un simulateur de droits et taxes ;
- Un assistant intelligent ;
- Un outil d'aide à la décision ;
- Une plateforme de formation ;
- Un guide de procédures douanières ;
- Un système de veille réglementaire.

L'application ne doit pas se présenter comme un service officiel de l'État sans autorisation préalable.

# 3. OBJECTIFS GÉNÉRAUX

1. Faciliter l'accès à la réglementation douanière.
2. Numériser les textes législatifs et réglementaires.
3. Simplifier la recherche des articles de loi.
4. Faciliter l'identification des marchandises.
5. Permettre l'estimation des droits et taxes.
6. Accompagner les agents dans leurs activités professionnelles.
7. Faciliter la compréhension des procédures douanières.
8. Améliorer la formation continue des agents.
9. Centraliser les informations relatives aux grades et carrières.
10. Permettre l'utilisation sans connexion Internet.
11. Assurer l'actualisation des informations réglementaires.
12. Réduire les erreurs de consultation et de calcul.

# 4. DOCUMENTS SOURCES

L'application doit exploiter tous les documents fournis dans le répertoire du projet, notamment :

- Code des douanes de la République de Guinée ;
- Statut particulier des fonctionnaires des douanes ;
- Note circulaire N°000001/MB/DGD/SC/DU du 3 janvier 2024 portant nouvelles dispositions sur le Tarif extérieur commun ;
- Tarif extérieur commun de la CEDEAO ;
- Nomenclature du Système harmonisé ;
- Lois de finances applicables ;
- Code général des impôts ;
- Textes relatifs aux exonérations ;
- Décrets, arrêtés, circulaires et instructions douanières ;
- Documents relatifs aux codes additionnels ;
- Guides SYDONIA World ;
- Documents relatifs au guichet unique du commerce extérieur ;
- Autres documents officiels disponibles.

## 4.1. Traitement des documents

Créer un pipeline d'importation capable de :

- Lire les fichiers PDF, Word, Excel, CSV et JSON ;
- Extraire automatiquement les textes et tableaux ;
- Appliquer une reconnaissance OCR aux documents numérisés lorsque nécessaire ;
- Identifier les titres, livres, chapitres, sections et articles ;
- Reconstituer les tableaux tarifaires ;
- Détecter les doublons ;
- Identifier les données incomplètes ;
- Conserver les références aux pages originales ;
- Générer un rapport d'importation ;
- Soumettre les données extraites à validation.

Ne jamais inventer les informations absentes des documents.

Les données incertaines doivent porter le statut « À vérifier ».

# 5. UTILISATEURS CIBLES

L'application doit répondre aux besoins des catégories suivantes :

- Agents des douanes ;
- Inspecteurs et cadres des douanes ;
- Responsables administratifs ;
- Agents de surveillance ;
- Agents de contrôle ;
- Transitaires ;
- Commissionnaires en douane ;
- Importateurs et exportateurs ;
- Étudiants ;
- Formateurs ;
- Chercheurs ;
- Opérateurs économiques.

# 6. ARCHITECTURE TECHNIQUE

## 6.1. Application cliente

Utiliser de préférence :

- Flutter ;
- Dart ;
- Material Design 3 ;
- Riverpod ;
- GoRouter ;
- Drift ;
- SQLite ;
- Recherche plein texte FTS5 sur les plateformes compatibles ;
- Stockage sécurisé des identifiants ;
- Adaptateurs spécifiques aux plateformes.

Vérifier la compatibilité réelle de chaque dépendance avec Android, iOS, Windows et Web avant son adoption.

## 6.2. Backend

Utiliser :

- Python ;
- FastAPI ;
- PostgreSQL ;
- SQLAlchemy ;
- Alembic ;
- Pydantic ;
- Redis si nécessaire ;
- API REST versionnée ;
- Documentation Swagger/OpenAPI.

## 6.3. Infrastructure

Prévoir :

- Docker ;
- Docker Compose ;
- Nginx ;
- HTTPS ;
- Git ;
- GitHub Actions ou une solution CI/CD équivalente ;
- Sauvegardes automatisées ;
- Supervision ;
- Journalisation des erreurs.

## 6.4. Architecture logicielle

Adopter une architecture modulaire inspirée de Clean Architecture, avec séparation des couches :

- Presentation ;
- Application ;
- Domain ;
- Infrastructure ;
- Data.

La logique fiscale ne doit jamais dépendre directement de l'interface graphique.

# 7. DESIGN ET EXPÉRIENCE UTILISATEUR

Créer une interface élégante, moderne, institutionnelle et professionnelle.

## 7.1. Charte graphique

| Élément | Couleur |
|---|---|
| Vert institutionnel | #103D32 |
| Vert secondaire | #1B5E45 |
| Doré | #D4AF37 |
| Blanc | #FFFFFF |
| Fond clair | #F5F7F9 |
| Fond sombre | #101820 |
| Rouge d'alerte | #C62828 |
| Bleu informatif | #1565C0 |

Utiliser les couleurs nationales guinéennes avec modération.

## 7.2. Exigences ergonomiques

- Mode clair et sombre ;
- Interface responsive ;
- Navigation intuitive ;
- Icônes professionnelles ;
- Animations fluides et discrètes ;
- Recherche accessible depuis tous les modules ;
- Taille des caractères réglable ;
- Accessibilité ;
- Compatibilité avec les petits écrans ;
- Gestion des erreurs explicite ;
- Affichage des états de chargement ;
- Navigation au clavier sur Windows ;
- Adaptation aux connexions Internet lentes.

## 7.3. Écrans principaux

Développer les écrans suivants :

1. Écran de démarrage ;
2. Présentation de l'application ;
3. Connexion ;
4. Inscription ;
5. Tableau de bord ;
6. Recherche globale ;
7. Bibliothèque juridique ;
8. Consultation des articles ;
9. Nomenclature tarifaire ;
10. Fiche marchandise ;
11. Calculateur douanier ;
12. Régimes douaniers ;
13. Procédures ;
14. Contentieux ;
15. Grades et carrières ;
16. Assistant IA ;
17. Formation ;
18. Actualités ;
19. Annuaire ;
20. Favoris ;
21. Historique ;
22. Profil ;
23. Paramètres ;
24. Administration.

# 8. MODULES FONCTIONNELS

## MODULE 01 — Tableau de bord

Afficher :

- Barre de recherche universelle ;
- Accès rapide aux modules ;
- Dernières consultations ;
- Favoris ;
- Dernières mises à jour ;
- Notifications réglementaires ;
- Raccourcis vers les calculateurs ;
- État de la connexion ;
- Version des données réglementaires.

## MODULE 02 — Code des douanes

Intégrer l'intégralité du Code des douanes fourni.

Fonctionnalités :

- Navigation par livre, titre, chapitre et section ;
- Consultation par numéro d'article ;
- Recherche par mot-clé ;
- Recherche plein texte ;
- Surlignage des résultats ;
- Articles associés ;
- Renvois juridiques ;
- Consultation du document original ;
- Copie et partage ;
- Favoris ;
- Notes personnelles ;
- Historique des modifications ;
- Consultation hors connexion.

Chaque article doit afficher sa source, sa référence, sa version et sa date d'application lorsqu'elle est connue.

## MODULE 03 — Statut particulier des douaniers

Intégrer le statut particulier des fonctionnaires des douanes.

Organiser les informations par thèmes :

- Recrutement ;
- Conditions d'accès ;
- Corps et catégories ;
- Grades ;
- Appellations ;
- Hiérarchie ;
- Droits ;
- Obligations ;
- Discipline ;
- Formation ;
- Avancement ;
- Promotion ;
- Affectation ;
- Mutation ;
- Rémunération ;
- Primes et indemnités ;
- Retraite ;
- Sanctions disciplinaires.

Afficher uniquement les dispositions confirmées par les textes applicables.

## MODULE 04 — Grades et carrières

Créer un référentiel professionnel comprenant :

- Liste des grades ;
- Appellations officielles ;
- Hiérarchie ;
- Catégories ;
- Conditions d'accès ;
- Conditions d'avancement ;
- Ancienneté requise ;
- Conditions de promotion ;
- Concordance avec les grades militaires lorsqu'elle est prévue par un texte ;
- Distinctions entre grade, fonction et emploi ;
- Références juridiques.

Prévoir un simulateur indicatif de carrière basé sur les règles validées.

Ne jamais inventer les insignes, les équivalences ou les conditions de promotion.

## MODULE 05 — Nomenclature tarifaire

Intégrer les nomenclatures disponibles du Système harmonisé et du tarif national.

Organiser les données selon :

- Sections ;
- Chapitres ;
- Positions ;
- Sous-positions ;
- Codes nationaux ;
- Désignations ;
- Notes explicatives disponibles ;
- Unités statistiques ;
- Taux applicables ;
- Codes additionnels.

Permettre une recherche par :

- Code SH ;
- Désignation commerciale ;
- Nom courant ;
- Synonyme ;
- Catégorie ;
- Matière ;
- Usage ;
- Composition.

Conserver les codes sous forme de chaînes de caractères afin de préserver les zéros initiaux.

## MODULE 06 — Encyclopédie des marchandises

Créer des fiches détaillées pour les catégories suivantes :

1. Produits alimentaires ;
2. Produits agricoles ;
3. Animaux vivants ;
4. Produits halieutiques ;
5. Produits pharmaceutiques ;
6. Produits chimiques ;
7. Hydrocarbures ;
8. Matériaux de construction ;
9. Ciment ;
10. Fer et acier ;
11. Véhicules ;
12. Motocycles ;
13. Pièces détachées ;
14. Équipements informatiques ;
15. Téléphones ;
16. Équipements de télécommunication ;
17. Matériels électriques ;
18. Équipements solaires ;
19. Machines industrielles ;
20. Matériels miniers ;
21. Textiles ;
22. Vêtements ;
23. Chaussures ;
24. Produits cosmétiques ;
25. Produits réglementés.

Chaque fiche doit présenter les codes tarifaires possibles, les caractéristiques de classification, les droits et taxes applicables, les restrictions et les références réglementaires disponibles.

Une désignation commerciale ne suffit pas toujours à déterminer un code SH définitif. Prévoir des questions complémentaires sur les caractéristiques du produit.

## MODULE 07 — Tarif extérieur commun

Intégrer les données officielles disponibles du TEC de la CEDEAO et les dispositions nationales applicables.

Prévoir :

- Catégories tarifaires ;
- Droits de douane ;
- Taux préférentiels ;
- Mesures de protection ;
- Origine des marchandises ;
- Exceptions ;
- Notes réglementaires ;
- Dates d'application ;
- Historique des taux.

Les règles doivent être modifiables depuis l'administration sans recompilation de l'application.

## MODULE 08 — Fiscalité douanière

Créer un référentiel fiscal configurable permettant de gérer :

- Droits de douane ;
- TVA ;
- Redevances ;
- Prélèvements communautaires ;
- Accises ;
- Taxes spécifiques ;
- Taxes ad valorem ;
- Taxes forfaitaires ;
- Taxes calculées selon le poids ou la quantité ;
- Codes additionnels ;
- Exonérations ;
- Suspensions ;
- Régimes préférentiels.

Chaque règle fiscale doit comporter :

- Identifiant ;
- Désignation ;
- Abréviation ;
- Taux ;
- Type de calcul ;
- Assiette ;
- Conditions d'application ;
- Codes tarifaires concernés ;
- Régimes concernés ;
- Origines concernées ;
- Date de début ;
- Date de fin ;
- Référence juridique ;
- Priorité d'application ;
- Statut de validation.

Ne pas appliquer automatiquement une taxe dont le fondement juridique n'est pas confirmé.

## MODULE 09 — Calculateur douanier intelligent

Développer un moteur fiscal capable de calculer les droits et taxes applicables à une ou plusieurs marchandises.

### Données d'entrée

- Désignation de la marchandise ;
- Code SH ;
- Pays d'origine ;
- Pays de provenance ;
- Régime douanier ;
- Quantité ;
- Poids brut ;
- Poids net ;
- Valeur commerciale ;
- Devise ;
- Valeur FOB ;
- Fret ;
- Assurance ;
- Incoterm ;
- Frais complémentaires ;
- Taux de change ;
- Exonérations ;
- Codes additionnels ;
- Date de déclaration.

### Traitement

Déterminer la valeur en douane conformément aux règles applicables.

Dans le cas simplifié d'une valorisation CAF :

Valeur CAF = Valeur FOB + Fret + Assurance.

Cette formule ne doit pas remplacer les règles légales de détermination de la valeur en douane et leurs ajustements.

Le moteur doit :

- Identifier les règles fiscales applicables ;
- Déterminer les assiettes ;
- Appliquer les taux ;
- Respecter l'ordre de calcul ;
- Gérer les dépendances entre taxes ;
- Appliquer les exonérations ;
- Effectuer les arrondis réglementaires ;
- Détecter les règles contradictoires ;
- Bloquer ou signaler les calculs incomplets.

### Résultats

Afficher :

- Valeur en douane ;
- Détail des droits ;
- Détail des taxes ;
- Assiette de chaque taxe ;
- Taux appliqués ;
- Montants individuels ;
- Total des droits et taxes ;
- Coût total estimatif ;
- Références réglementaires ;
- Date et version des règles utilisées.

Prévoir les exports PDF, Excel et CSV.

Utiliser une arithmétique décimale adaptée aux calculs financiers. Ne pas utiliser des nombres flottants binaires pour les montants fiscaux.

Les résultats doivent être présentés comme des estimations et non comme des liquidations officielles.

## MODULE 10 — Simulateur automobile

Créer un calculateur spécialisé pour :

- Véhicules particuliers ;
- Véhicules utilitaires ;
- Camions ;
- Bus ;
- Motocycles ;
- Engins de travaux publics ;
- Engins miniers.

Champs :

- Marque ;
- Modèle ;
- Année ;
- Énergie ;
- Cylindrée ;
- Puissance ;
- Nombre de places ;
- Poids ;
- Valeur ;
- Origine ;
- Fret ;
- Assurance ;
- État neuf ou occasion.

Appliquer uniquement les règles de valorisation et de taxation documentées.

## MODULE 11 — Régimes douaniers

Créer des fiches explicatives pour les régimes applicables, notamment :

- Mise à la consommation ;
- Exportation ;
- Transit ;
- Entrepôt douanier ;
- Admission temporaire ;
- Perfectionnement actif ;
- Perfectionnement passif ;
- Réexportation ;
- Autres régimes prévus par les textes.

Chaque fiche doit contenir les conditions, formalités, documents, délais, obligations, avantages, restrictions et références juridiques.

## MODULE 12 — Origine et valeur en douane

Intégrer :

- Origine préférentielle ;
- Origine non préférentielle ;
- Certificats d'origine ;
- Règles de transformation ;
- Valeur transactionnelle ;
- Méthodes alternatives de valorisation ;
- Ajustements de valeur ;
- Incoterms ;
- Conversion des devises.

Prévoir des assistants guidés et des exemples pédagogiques clairement identifiés.

## MODULE 13 — Procédures douanières

Créer des guides étape par étape pour :

- Importation ;
- Exportation ;
- Dédouanement ;
- Transit ;
- Déclaration ;
- Contrôle documentaire ;
- Contrôle physique ;
- Liquidation ;
- Paiement ;
- Enlèvement ;
- Rectification ;
- Contestation ;
- Demande d'exonération.

Chaque procédure doit préciser les intervenants, les documents requis et les références réglementaires disponibles.

## MODULE 14 — SYDONIA World

Créer un guide pédagogique consacré à SYDONIA World.

Fonctionnalités :

- Présentation du système ;
- Manifestes ;
- Déclarations ;
- Codes de procédures ;
- Codes additionnels ;
- Gestion du transit ;
- Liquidation ;
- Sélectivité ;
- Paiement ;
- Mainlevée ;
- Rapports ;
- Glossaire technique ;
- Exercices pratiques ;
- Simulateur pédagogique de déclaration.

Ne pas prétendre disposer d'une connexion réelle à SYDONIA sans API officielle et autorisation administrative.

Ne pas utiliser de données réelles confidentielles dans les exercices.

## MODULE 15 — GUCEG

Intégrer les informations documentées relatives au Guichet unique du commerce extérieur de Guinée :

- Formalités d'importation ;
- Formalités d'exportation ;
- Documents requis ;
- Autorisations ;
- Intervenants ;
- Procédures ;
- Guides d'utilisation ;
- Liens officiels vérifiés.

## MODULE 16 — Contentieux douanier

Organiser les dispositions relatives :

- Aux infractions ;
- Aux contraventions ;
- Aux délits ;
- Aux procès-verbaux ;
- Aux saisies ;
- Aux confiscations ;
- Aux amendes ;
- Aux transactions ;
- Aux responsabilités ;
- Aux voies de recours ;
- Aux procédures judiciaires.

Prévoir une recherche par nature d'infraction et référence juridique.

Les sanctions doivent être extraites des textes applicables et non générées librement.

## MODULE 17 — Marchandises prohibées et réglementées

Créer un référentiel contenant :

- Catégorie de marchandise ;
- Nature de la restriction ;
- Conditions d'importation ;
- Conditions d'exportation ;
- Autorisations requises ;
- Autorité compétente ;
- Référence juridique ;
- Période de validité.

Distinguer les interdictions absolues, les restrictions conditionnelles et les marchandises soumises à autorisation.

## MODULE 18 — Exonérations

Créer un module de gestion des exonérations :

- Exonérations diplomatiques ;
- Exonérations conventionnelles ;
- Exonérations sectorielles ;
- Exonérations liées aux projets ;
- Exonérations prévues par les lois ;
- Suspensions de droits ;
- Régimes préférentiels.

Chaque exonération doit comporter son fondement juridique, ses bénéficiaires, ses conditions et sa durée.

## MODULE 19 — Documents administratifs

Créer une bibliothèque de modèles modifiables :

- Rapports ;
- Comptes rendus ;
- Lettres administratives ;
- Demandes ;
- Notes de service ;
- Fiches de contrôle ;
- Fiches de renseignements ;
- Procès-verbaux pédagogiques ;
- Bordereaux ;
- Formulaires.

Permettre la personnalisation et l'export PDF ou Word.

Identifier clairement les modèles non officiels.

## MODULE 20 — Formation professionnelle

Créer une plateforme de formation intégrée.

Thématiques :

- Introduction aux douanes ;
- Droit douanier ;
- Fiscalité ;
- Classification tarifaire ;
- Valeur en douane ;
- Origine ;
- Contentieux ;
- Régimes douaniers ;
- SYDONIA World ;
- Déontologie ;
- Informatique douanière ;
- Cybersécurité ;
- Commerce international.

Fonctionnalités :

- Cours ;
- Fiches de révision ;
- QCM ;
- Exercices pratiques ;
- Études de cas ;
- Examens blancs ;
- Corrections détaillées ;
- Suivi de progression ;
- Statistiques ;
- Attestations internes de formation.

Objectif éditorial : constituer progressivement une banque de 1 000 questions vérifiées.

## MODULE 21 — Dictionnaire douanier

Créer un dictionnaire alphabétique comprenant :

- Termes douaniers ;
- Définitions ;
- Acronymes ;
- Abréviations ;
- Synonymes ;
- Traductions français-anglais lorsque disponibles ;
- Références ;
- Exemples.

## MODULE 22 — Annuaire douanier

Prévoir une base de données des structures douanières :

- Direction générale ;
- Directions centrales ;
- Directions régionales ;
- Bureaux ;
- Brigades ;
- Postes frontaliers ;
- Services spécialisés.

Chaque fiche peut comporter l'adresse, les coordonnées publiques, les compétences et les horaires vérifiés.

Prévoir une carte géographique et une recherche par région ou préfecture.

Ne pas inventer les coordonnées ou les responsables.

## MODULE 23 — Assistant intelligent douanier

Développer un assistant conversationnel spécialisé dans les douanes guinéennes.

Utiliser une architecture RAG avec :

- Extraction documentaire ;
- Découpage des textes ;
- Indexation ;
- Recherche sémantique ;
- Recherche lexicale ;
- Base vectorielle ;
- Récupération des passages pertinents ;
- Génération de réponses documentées.

Prévoir des connecteurs configurables vers :

- Claude ;
- OpenAI ;
- Gemini ;
- Ollama ;
- Autres modèles compatibles.

Fonctionnalités :

- Questions juridiques ;
- Explication des articles ;
- Résumé de documents ;
- Comparaison des dispositions ;
- Assistance tarifaire ;
- Assistance aux calculs ;
- Génération de fiches de révision ;
- Assistance aux procédures ;
- Traduction ;
- Recherche documentaire.

L'assistant doit obligatoirement :

- Citer ses sources ;
- Indiquer les articles concernés ;
- Préciser la version des textes ;
- Signaler les incertitudes ;
- Refuser d'inventer des taux ;
- Distinguer les informations réglementaires des explications pédagogiques.

Les calculs fiscaux doivent être exécutés par le moteur fiscal déterministe et non directement par le modèle de langage.

Prévoir une recherche documentaire locale lorsque l'IA distante est indisponible.

## MODULE 24 — Veille réglementaire

Créer un système permettant de gérer :

- Nouvelles lois ;
- Nouveaux décrets ;
- Nouveaux arrêtés ;
- Circulaires ;
- Modifications tarifaires ;
- Lois de finances ;
- Communiqués ;
- Actualités institutionnelles.

Prévoir une comparaison entre anciennes et nouvelles versions.

Aucune information réglementaire détectée automatiquement ne doit être publiée comme validée sans contrôle.

## MODULE 25 — Favoris et espace personnel

Permettre :

- Enregistrement des articles ;
- Enregistrement des marchandises ;
- Historique des recherches ;
- Historique des simulations ;
- Notes personnelles ;
- Classement par dossiers ;
- Export des informations ;
- Synchronisation facultative.

## MODULE 26 — Administration

Développer un tableau de bord administrateur complet.

Fonctionnalités :

- Gestion des utilisateurs ;
- Gestion des rôles ;
- Importation des documents ;
- Gestion des articles ;
- Gestion des tarifs ;
- Gestion des règles fiscales ;
- Gestion des codes additionnels ;
- Gestion des exonérations ;
- Gestion des formations ;
- Gestion des notifications ;
- Gestion des versions ;
- Validation des contenus ;
- Consultation des journaux ;
- Sauvegarde ;
- Restauration ;
- Statistiques d'utilisation.

# 9. BASE DE DONNÉES

Créer une base relationnelle normalisée.

| Table | Fonction |
|---|---|
| users | Utilisateurs |
| roles | Rôles |
| permissions | Autorisations |
| user_roles | Affectation des rôles |
| legal_documents | Documents réglementaires |
| legal_articles | Articles |
| legal_versions | Versions juridiques |
| legal_references | Renvois juridiques |
| source_files | Documents originaux |
| source_pages | Références aux pages |
| hs_sections | Sections SH |
| hs_chapters | Chapitres SH |
| hs_codes | Codes tarifaires |
| hs_notes | Notes tarifaires |
| product_categories | Catégories |
| products | Marchandises |
| product_synonyms | Synonymes |
| tariff_versions | Versions tarifaires |
| national_tariffs | Tarifs nationaux |
| cedeao_tariffs | Tarifs communautaires |
| tax_types | Types de taxes |
| tax_rules | Règles fiscales |
| tax_dependencies | Dépendances fiscales |
| additional_codes | Codes additionnels |
| exemptions | Exonérations |
| exemption_conditions | Conditions |
| customs_regimes | Régimes douaniers |
| origin_rules | Règles d'origine |
| valuation_rules | Règles de valorisation |
| exchange_rates | Taux de change |
| simulations | Simulations |
| simulation_items | Marchandises simulées |
| simulation_taxes | Taxes calculées |
| officer_grades | Grades |
| career_rules | Règles de carrière |
| disciplinary_rules | Discipline |
| customs_offices | Structures douanières |
| procedures | Procédures |
| procedure_steps | Étapes |
| restricted_goods | Marchandises réglementées |
| offenses | Infractions |
| sanctions | Sanctions |
| document_templates | Modèles |
| glossary | Dictionnaire |
| courses | Cours |
| lessons | Leçons |
| quiz_questions | Questions |
| quiz_answers | Réponses |
| user_progress | Progression |
| favorites | Favoris |
| personal_notes | Notes |
| search_history | Historique |
| notifications | Notifications |
| regulatory_news | Actualités |
| data_updates | Mises à jour |
| import_jobs | Importations |
| validation_records | Validations |
| audit_logs | Journaux |
| ai_conversations | Conversations IA |
| app_settings | Paramètres |

Utiliser des clés primaires, clés étrangères, contraintes d'intégrité et index adaptés.

Prévoir les migrations de schéma et les tests de restauration.

# 10. GESTION DES DONNÉES RÉGLEMENTAIRES

Chaque donnée réglementaire doit comporter :

- Identifiant unique ;
- Source ;
- Référence juridique ;
- Page originale ;
- Date de publication ;
- Date d'entrée en vigueur ;
- Date de fin de validité ;
- Version ;
- Statut ;
- Auteur de la validation ;
- Date de validation ;
- Historique des modifications.

Prévoir les statuts suivants :

- Brouillon ;
- Importé ;
- À vérifier ;
- Validé ;
- Publié ;
- Abrogé ;
- Archivé.

Le système doit permettre de consulter les règles applicables à une date passée.

Ne jamais remplacer définitivement une ancienne règle par une nouvelle sans conserver son historique.

# 11. API REST

Créer notamment les endpoints suivants :

| Méthode | Endpoint |
|---|---|
| POST | /api/v1/auth/login |
| POST | /api/v1/auth/register |
| POST | /api/v1/auth/refresh |
| GET | /api/v1/legal/documents |
| GET | /api/v1/legal/articles |
| GET | /api/v1/legal/articles/{id} |
| GET | /api/v1/search |
| GET | /api/v1/hs/codes |
| GET | /api/v1/hs/codes/{code} |
| GET | /api/v1/tariffs |
| GET | /api/v1/taxes |
| POST | /api/v1/calculations |
| GET | /api/v1/calculations/{id} |
| GET | /api/v1/regimes |
| GET | /api/v1/procedures |
| GET | /api/v1/exemptions |
| GET | /api/v1/grades |
| GET | /api/v1/offices |
| GET | /api/v1/courses |
| POST | /api/v1/quizzes/submit |
| POST | /api/v1/ai/chat |
| GET | /api/v1/updates |
| POST | /api/v1/sync |
| POST | /api/v1/admin/import |
| POST | /api/v1/admin/validate |
| POST | /api/v1/admin/publish |

Prévoir la pagination, les filtres, la validation des entrées, les codes d'erreur normalisés, la limitation des requêtes et la documentation automatique.

# 12. FONCTIONNEMENT HORS CONNEXION

Le fonctionnement hors connexion est une exigence prioritaire compte tenu des conditions de connectivité en Guinée.

Doivent rester accessibles sans Internet après installation des données nécessaires :

- Code des douanes ;
- Statut particulier ;
- Grades ;
- Nomenclature ;
- Tarifs téléchargés ;
- Calculateur fiscal ;
- Procédures ;
- Dictionnaire ;
- Formations téléchargées ;
- Favoris ;
- Notes personnelles ;
- Historique local.

Prévoir :

- Base SQLite locale ;
- Paquets de données versionnés ;
- Synchronisation différentielle ;
- Reprise des téléchargements interrompus ;
- Vérification de l'intégrité ;
- Résolution des conflits ;
- Restauration de la version précédente ;
- Affichage de la dernière synchronisation.

Pour le Web, prévoir un stockage persistant compatible avec les navigateurs et un mécanisme de mise en cache adapté à une PWA.

Ne pas supposer que les bibliothèques natives fonctionnent automatiquement sur le Web.

# 13. SÉCURITÉ INFORMATIQUE

Appliquer les principes OWASP ASVS et OWASP MASVS adaptés au projet.

Exigences :

- Authentification sécurisée ;
- Gestion des rôles RBAC ;
- Autorisations contrôlées côté serveur ;
- Authentification multifacteur pour les administrateurs ;
- Chiffrement HTTPS ;
- Stockage sécurisé des secrets ;
- Hachage des mots de passe avec Argon2id ;
- Gestion sécurisée des sessions ;
- Rotation des jetons ;
- Protection contre les injections SQL ;
- Protection contre XSS et CSRF selon l'architecture ;
- Limitation des tentatives de connexion ;
- Validation des fichiers importés ;
- Protection contre les fichiers malveillants ;
- Journalisation des actions sensibles ;
- Sauvegardes chiffrées ;
- Contrôle des dépendances ;
- Analyse des vulnérabilités ;
- Protection des données personnelles.

Ne jamais intégrer de clé API ou de mot de passe dans le code source.

Ne jamais envoyer de documents douaniers confidentiels à une IA externe sans autorisation.

Protéger également le module IA contre les instructions malveillantes contenues dans les documents importés.

# 14. RÔLES ET AUTORISATIONS

| Profil | Droits principaux |
|---|---|
| Visiteur | Consultation publique |
| Utilisateur | Favoris et simulations |
| Agent | Outils professionnels autorisés |
| Formateur | Gestion des cours |
| Éditeur | Préparation des contenus |
| Expert réglementaire | Validation juridique et fiscale |
| Administrateur | Gestion générale |
| Super administrateur | Sécurité et configuration |

Séparer autant que possible les fonctions d'édition, de validation et de publication.

# 15. EXIGENCES DE PERFORMANCE

Objectifs à mesurer sur des appareils de référence :

- Démarrage courant inférieur à 3 secondes ;
- Recherche locale courante inférieure à 500 millisecondes ;
- Calcul fiscal simple inférieur à 1 seconde ;
- Navigation fluide ;
- Consommation mémoire maîtrisée ;
- Téléchargements optimisés ;
- Gestion efficace des milliers de positions tarifaires ;
- Compatibilité avec les téléphones de gamme moyenne ;
- Résilience aux interruptions réseau.

Prévoir des tests de charge côté serveur et des tests de performance côté client.

# 16. STRUCTURE DU PROJET

Organiser le dépôt de la manière suivante :

    douane-guinee-pro/
      apps/
        mobile_desktop_web/
        admin/
      backend/
        app/
          api/
          core/
          models/
          schemas/
          services/
          repositories/
          security/
          fiscal_engine/
          ai/
        migrations/
        tests/
      data/
        raw/
        extracted/
        validated/
        exports/
        fixtures/
      documents/
        official/
        reference/
      scripts/
        import/
        validation/
        backup/
        deployment/
      infrastructure/
        docker/
        nginx/
        ci/
      docs/
      tests/
      CLAUDE.md
      README.md
      CAHIER_DES_CHARGES.md
      ARCHITECTURE.md
      DATABASE_SCHEMA.md
      DATA_SOURCES.md
      SECURITY.md
      TEST_PLAN.md
      ROADMAP.md
      PROGRESS.md
      CHANGELOG.md
      docker-compose.yml
      .env.example
      .gitignore

Adapter cette structure si nécessaire, en documentant les décisions prises.

# 17. TESTS OBLIGATOIRES

Développer les catégories de tests suivantes :

- Tests unitaires ;
- Tests d'intégration ;
- Tests API ;
- Tests d'interface ;
- Tests fonctionnels ;
- Tests de non-régression ;
- Tests de sécurité ;
- Tests de performance ;
- Tests hors connexion ;
- Tests de synchronisation ;
- Tests de restauration ;
- Tests de migration ;
- Tests multiplateformes.

## 17.1. Tests fiscaux

Tester notamment :

- Marchandise avec droit de douane nul ;
- Marchandise avec plusieurs taxes ;
- TVA avec assiette composée ;
- Taxe spécifique par quantité ;
- Taxe spécifique par poids ;
- Exonération totale ;
- Exonération partielle ;
- Régime préférentiel ;
- Plusieurs marchandises ;
- Plusieurs devises ;
- Taux de change manquant ;
- Code SH inconnu ;
- Règle expirée ;
- Règles contradictoires ;
- Arrondis ;
- Recalcul d'une simulation ancienne.

Les résultats attendus doivent provenir de cas de référence validés.

## 17.2. Tests documentaires

Vérifier :

- Intégralité des articles importés ;
- Concordance avec les documents originaux ;
- Exactitude des numéros ;
- Conservation des tableaux ;
- Exactitude des codes tarifaires ;
- Conservation des zéros initiaux ;
- Absence de doublons non justifiés ;
- Traçabilité des sources ;
- Identification des données incertaines.

Objectif de couverture : au moins 90 % pour le moteur fiscal et les composants critiques, et 80 % pour la logique métier générale.

# 18. PLAN DE DÉVELOPPEMENT

## Phase 0 — Audit

- Examiner les fichiers existants ;
- Identifier les technologies ;
- Inventorier les fonctionnalités ;
- Inventorier les documents ;
- Contrôler les données ;
- Identifier les anomalies ;
- Établir un plan de migration ;
- Sauvegarder l'existant.

## Phase 1 — Fondations

- Initialiser le projet ;
- Configurer Flutter ;
- Configurer FastAPI ;
- Configurer PostgreSQL ;
- Configurer SQLite ;
- Créer les migrations ;
- Développer le design system ;
- Configurer les tests et CI/CD.

## Phase 2 — Bibliothèque juridique

- Importer le Code des douanes ;
- Importer le statut particulier ;
- Structurer les articles ;
- Développer la recherche ;
- Développer la consultation hors connexion.

## Phase 3 — Nomenclature et fiscalité

- Importer les tarifs ;
- Structurer les codes SH ;
- Intégrer les codes additionnels ;
- Développer le référentiel fiscal ;
- Développer le moteur de calcul ;
- Valider les cas de référence.

## Phase 4 — Modules professionnels

- Régimes ;
- Procédures ;
- Contentieux ;
- Exonérations ;
- Carrières ;
- SYDONIA ;
- GUCEG ;
- Annuaire ;
- Documents.

## Phase 5 — Formation et intelligence artificielle

- Cours ;
- QCM ;
- Exercices ;
- Indexation documentaire ;
- Assistant RAG ;
- Citations ;
- Évaluation des réponses.

## Phase 6 — Administration

- Gestion des utilisateurs ;
- Gestion des contenus ;
- Validation ;
- Publication ;
- Synchronisation ;
- Sauvegardes ;
- Journaux.

## Phase 7 — Qualification

- Tests complets ;
- Correction des anomalies ;
- Audit de sécurité ;
- Optimisation ;
- Validation réglementaire ;
- Tests sur appareils réels.

## Phase 8 — Distribution

- Génération APK ;
- Génération AAB ;
- Préparation iOS ;
- Génération Windows ;
- Déploiement Web ;
- Déploiement backend ;
- Documentation finale.

# 19. LIVRABLES ATTENDUS

Claude Code doit produire :

1. Code source complet ;
2. Application Android APK ;
3. Application Android AAB ;
4. Projet iOS compilable ;
5. Version iOS signée si les prérequis sont disponibles ;
6. Installateur Windows ;
7. Application Web installable ;
8. Backend fonctionnel ;
9. Base de données ;
10. Scripts SQL ;
11. Scripts d'importation ;
12. Scripts de migration ;
13. Documentation API ;
14. Documentation technique ;
15. Manuel utilisateur ;
16. Manuel administrateur ;
17. Rapport de tests ;
18. Rapport de sécurité ;
19. Rapport d'intégrité documentaire ;
20. Guide de déploiement ;
21. Guide de maintenance ;
22. Procédure de sauvegarde et restauration.

# 20. CRITÈRES DE RÉCEPTION

L'application ne sera considérée comme terminée que si :

- Les fonctionnalités prioritaires sont opérationnelles ;
- Les boutons et menus fonctionnent ;
- Les données réglementaires sont traçables ;
- Les données fiscales utilisées sont validées ;
- Les calculs sont reproductibles ;
- Les documents originaux sont consultables ;
- Le mode hors connexion fonctionne ;
- Les exports fonctionnent ;
- Les permissions sont respectées ;
- Les mises à jour sont réversibles ;
- Les tests critiques réussissent ;
- Les anomalies bloquantes sont corrigées ;
- Les builds disponibles sont réellement compilés et testés ;
- Le code source est documenté.

Ne pas présenter une compilation non exécutée comme réussie.

# 21. MAINTENANCE ET ÉVOLUTIVITÉ

Prévoir la possibilité d'ajouter ultérieurement :

- Nouvelles lois de finances ;
- Nouvelles nomenclatures ;
- Nouveaux codes additionnels ;
- Nouvelles règles fiscales ;
- Nouvelles langues ;
- Reconnaissance documentaire par caméra ;
- Lecture de codes-barres ;
- Assistant vocal ;
- Intégrations institutionnelles autorisées ;
- Tableaux de bord analytiques ;
- Gestion de formations avancées.

L'architecture doit permettre ces extensions sans réécriture complète du logiciel.

# 22. DIRECTIVES IMPÉRATIVES POUR CLAUDE CODE

Tu dois respecter les règles suivantes pendant toute la réalisation :

1. Ne jamais te limiter à proposer du code dans la conversation : créer les fichiers nécessaires dans le projet.
2. Ne jamais produire une simple maquette à la place d'une fonctionnalité.
3. Ne jamais supprimer les données existantes sans sauvegarde.
4. Ne jamais inventer de données juridiques ou fiscales.
5. Ne jamais utiliser de données fictives en production.
6. Identifier clairement les données de démonstration.
7. Ne jamais laisser de boutons inactifs dans une version déclarée fonctionnelle.
8. Ne jamais masquer une erreur de compilation.
9. Ne jamais contourner un test en supprimant son assertion.
10. Ne jamais exposer les secrets.
11. Documenter chaque décision technique importante.
12. Tester les fonctionnalités au fur et à mesure.
13. Corriger les erreurs avant de poursuivre lorsqu'elles sont bloquantes.
14. Préserver la compatibilité multiplateforme.
15. Utiliser des dépendances maintenues.
16. Mettre à jour PROGRESS.md après chaque phase.
17. Enregistrer les modifications dans CHANGELOG.md.
18. Documenter les commandes réellement exécutées.
19. Demander une autorisation avant toute opération destructive ou déploiement externe engageant des coûts.
20. Signaler clairement les prérequis indisponibles.
21. Ne pas attendre une confirmation pour chaque décision technique mineure et réversible.
22. Continuer de manière autonome dans les limites des autorisations disponibles.

# 23. PROTOCOLE DE SUIVI DU PROJET

À la fin de chaque phase, produire un rapport contenant :

- Phase concernée ;
- Objectifs ;
- Fichiers créés ;
- Fichiers modifiés ;
- Fonctionnalités réalisées ;
- Commandes exécutées ;
- Tests réussis ;
- Tests échoués ;
- Anomalies ;
- Données manquantes ;
- Risques ;
- Décisions techniques ;
- Prochaines étapes.

Maintenir une matrice de traçabilité reliant chaque exigence du cahier des charges à son implémentation et à ses tests.

# 24. ORDRE DE DÉMARRAGE

Commence immédiatement par :

1. Examiner le répertoire de travail.
2. Identifier les documents sources.
3. Examiner la version existante si elle est disponible.
4. Créer CLAUDE.md.
5. Créer ROADMAP.md.
6. Créer PROGRESS.md.
7. Créer DATA_SOURCES.md.
8. Produire un rapport d'audit.
9. Initialiser ou adapter l'architecture.
10. Commencer la première phase de développement.

Ne t'arrête pas à la planification. Passe à l'implémentation réelle dès que les prérequis nécessaires sont disponibles.

L'objectif final est de livrer DOUANE GUINÉE PRO V5.0, une application professionnelle, sécurisée, évolutive, documentée, multiplateforme et utilisable dans les conditions réelles de connectivité de la République de Guinée.
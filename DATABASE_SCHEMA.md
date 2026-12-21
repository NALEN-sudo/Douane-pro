# Schéma de la base de données

PostgreSQL 16. Migrations Alembic dans `backend/migrations/versions/`. Le test `test_models_match_migrations` vérifie à chaque exécution que les modèles SQLAlchemy et les migrations décrivent exactement le même schéma.

## 1. Tables en place (phases 1, 1 bis et 3 : 32 tables, migrations 0001 à 0004)

### Comptes et sécurité

| Table | Colonnes principales | Contraintes |
|---|---|---|
| `users` | `id` (UUID), `email`, `full_name`, `password_hash` (Argon2id), `is_active`, `mfa_enabled`, `mfa_secret_encrypted`, `last_login_at`, `created_at` | Index unique sur `lower(email)` |
| `roles` | `id`, `code`, `name`, `description` | `code` unique ; 8 rôles du §14 insérés par la migration 0002 |
| `permissions` | `id`, `code`, `description` | `code` unique ; 11 permissions |
| `role_permissions` | `role_id`, `permission_id` | Clé primaire composée ; *ajoutée au §9* (liaison rôles-permissions) |
| `user_roles` | `user_id`, `role_id` | Clé primaire composée |
| `refresh_tokens` | `user_id`, `family_id`, `token_hash` (SHA-256), `issued_at`, `expires_at`, `revoked_at`, `replaced_by_id`, `ip`, `user_agent` | `token_hash` unique ; *ajoutée au §9* (rotation des jetons) |
| `login_attempts` | `identifier`, `ip`, `success`, `at` | Index sur chaque colonne de filtre ; *ajoutée au §9* (limitation des tentatives) |

### Bibliothèque juridique

| Table | Colonnes principales | Contraintes |
|---|---|---|
| `source_files` | `filename`, `sha256`, `page_count`, `kind` (`pdf_texte`, `pdf_scan`, `doc`, `docx`), `printed_page_offset` | `sha256` unique |
| `source_pages` | `source_file_id`, `pdf_page`, `printed_page`, `ocr`, `text`, `ocr_confidence`, `search_vector` (généré, `fr_unaccent`) | Unique (`source_file_id`, `pdf_page`) ; index GIN ; *colonnes de texte ajoutées en migration 0003* |
| `legal_documents` | `code`, `title`, `short_title`, `reference`, `doc_type`, `document_date`, `publication_date`, `entry_into_force`, `status`, `notes`, `source_file_id`, `rights`, `source_url`, `category` (`texte` ou `bibliotheque`) | `code` unique ; statut, droits et catégorie contrôlés |
| `legal_nodes` | `document_id`, `parent_id`, `level`, `kind`, `label`, `title`, `sort_order` | *Ajoutée au §9* : structure (titres, chapitres, sections…) |
| `legal_articles` | `document_id`, `node_id`, `number` (texte), `number_base`, `label`, `sort_order` | Unique (`document_id`, `number`) |
| `legal_versions` | `article_id`, `version_label`, `content_html`, `content_text`, `valid_from`, `valid_to`, `status`, pages PDF et imprimées (début, fin), `source_file_id`, `editorial_note`, `is_current`, `validated_by`, `validated_at`, `search_vector` (colonne générée) | Statut contrôlé ; `valid_to > valid_from` ; index GIN sur `search_vector` |
| `legal_references` | `from_article_id`, `to_article_id`, `raw_text` | Unique sur les trois colonnes |

`search_vector` = `to_tsvector('fr_unaccent', content_text)`. La configuration `fr_unaccent` (dictionnaire français et extension `unaccent`) est créée par la migration 0001.

### Système

| Table | Colonnes principales |
|---|---|
| `audit_logs` | `at`, `actor_user_id`, `action`, `entity_type`, `entity_id`, `ip`, `details` (JSONB) |
| `import_jobs` | `kind`, `document_code`, `source_file_id`, `started_at`, `finished_at`, `status`, `report` (JSONB) |
| `validation_records` | `entity_type`, `entity_id`, `from_status`, `to_status`, `user_id`, `at`, `comment` |
| `app_settings` | `key`, `value` (JSONB), `updated_at` |

Statuts autorisés partout : `brouillon`, `importe`, `a_verifier`, `valide`, `publie`, `abroge`, `archive`.


### Tarif et dictionnaire (migration 0003, phase 1 bis)

| Table | Colonnes principales | Contraintes |
|---|---|---|
| `tariff_versions` | `code`, `title`, `hs_edition`, `valid_from`, `status`, `source_file_id`, `notes` | `code` unique ; statut contrôlé |
| `hs_sections` | `tariff_version_id`, `number`, `roman`, `title`, `notes`, `pdf_page` | Unique (version, numéro) |
| `hs_chapters` | `tariff_version_id`, `section_id`, `number`, `title`, `notes`, `pdf_page` | Unique (version, numéro) |
| `hs_codes` | `kind` (`position`, `ligne`), `code` (texte, « 0101.21.00.00 »), `code_digits`, `position`, `level`, `label`, `parent_labels` (JSONB), `position_label`, `unit`, `category`, `pdf_page`, `status`, `search_text`, `search_vector` | Unique (version, code) ; index GIN ; code jamais numérique |
| `tax_types` | `code` (DD, RTL, AC, TVA, PC, CA, DFE), `label`, `flow` (`entree`, `sortie`), `sort_order`, `sources` (JSONB), `note`, `status` | `code` unique |
| `national_tariffs` | `hs_code_id`, `tax_type_id`, `printed_value`, `rate_percent` (numeric 9,4), `exempt`, `status`, `note` | Unique (ligne, taxe) ; taux entre 0 et 1 000 |
| `glossary` | `term`, `definition`, `document_code`, `article_number`, `item_number`, `pdf_page`, `status`, `search_vector` | Unique (document, terme) ; index GIN |

### Référentiel fiscal et calculs (migration 0004, phase 3)

| Table | Colonnes principales | Contraintes |
|---|---|---|
| `fiscal_taxes` | `code` (sigle de l'arrêté A/2020/517, art. 2), `label`, `rate_text`, `source_reference` | `code` unique ; 17 sigles |
| `fiscal_rules` | `code`, `tax_code`, `label`, `flow` (`entree`, `sortie`, `declaration`), `calc_type` (`ad_valorem`, `specifique_poids`, `specifique_quantite`, `forfait_declaration`), `rate_source` (`tarif`, `liste`, `regle`, `regime_fiscal`), `rate_percent` (numeric 9,4), `amount` (numeric 18,2), `unit`, `base`, `calc_order`, `valid_from`, `valid_to`, `priority`, `status`, `source_document`, `source_reference`, `source_page`, `base_reference`, `interpretation`, `note`, `validated_by`, `validated_at` | `code` unique ; valeurs contrôlées ; 16 règles « À vérifier » |
| `fiscal_rule_rates` | `rule_id`, `hs_code` (texte), `rate_percent`, `printed_value`, `printed_code`, `designation`, `list_name`, `list_number`, `pdf_page`, `in_tariff`, `note`, `status` | Unique (règle, code) ; 151 taux de la note N°000001/2024 |
| `customs_regimes` | `code`, `label`, `group_label`, `legal_basis`, `status` | 81 régimes (annexe A) |
| `additional_codes` | `code`, `label`, `group_label`, `legal_basis`, `status` | 125 codes (annexe B) |
| `regime_tax_sets` | `regime_code`, `additional_code`, `label`, `taxes_text`, `nature` (`droit_commun`, `franchise`, `liste`, `particulier`, `inconnue`), `components` (JSONB), `legal_basis`, `source_document`, `status` | Unique (régime, code additionnel) ; 475 lignes (annexe C) |
| `calculations` | `user_id`, `declaration_date`, `input` (JSONB), `result` (JSONB), `status` (`complet`, `incomplet`, `bloque`), `referential` | Seuls les calculs d'un utilisateur connecté sont conservés |

## 2. Tables du §9 prévues

| Phase | Tables |
|---|---|
| 2 | `favorites`, `personal_notes`, `search_history`, `data_updates` |
| 3 | `hs_notes` (notes aujourd'hui dans `hs_chapters.notes` et `hs_sections.notes`), `product_categories`, `products`, `product_synonyms`, `cedeao_tariffs`, `exchange_rates`, `valuation_rules`, `origin_rules`. Faits autrement : `tax_rules` et `tax_dependencies` (→ `fiscal_rules` : ordre de calcul et assiette « valeur en douane + droits »), `additional_codes` et `customs_regimes` (en place), `simulations`, `simulation_items`, `simulation_taxes` (→ `calculations`, entrée et résultat en JSONB ; côté client, table `simulations` de la base personnelle) |
| 4 | `exemptions`, `exemption_conditions`, `officer_grades`, `career_rules`, `disciplinary_rules`, `customs_offices`, `procedures`, `procedure_steps`, `restricted_goods`, `offenses`, `sanctions`, `document_templates` |
| 5 | `courses`, `lessons`, `quiz_questions`, `quiz_answers`, `user_progress`, `ai_conversations` |
| 6 | `notifications`, `regulatory_news` |

Règles communes : codes tarifaires en `text` ; montants et taux en `numeric` ; chaque donnée réglementaire avec source, page, dates, version, statut et validation.

## 3. Paquet de données hors ligne (client)

Fichier SQLite `douane-guinee-pro-donnees-VERSION.sqlite` (schéma 4) produit par `python -m app.cli build-pack DOSSIER VERSION` :
- textes : `meta`, `documents`, `nodes`, `articles` (version courante, fichier source et pages de cette version, statut, note éditoriale, nombre de versions), `article_versions` (schéma 3 : toutes les versions publiques des articles qui en ont plusieurs, avec leur statut, leurs dates, leur page et leur fichier source), `refs`, index `articles_fts` ;
- tarif : `tariff_versions`, `tax_types`, `hs_chapters` (avec section et notes), `hs_codes`, `tariff_values`, index `hs_codes_fts` ;
- dictionnaire : `glossary`, index `glossary_fts` ;
- bibliothèque : `library_documents` (droits, lien, empreinte), `library_pages` (jamais pour une publication sous droits réservés), index `library_pages_fts` ;
- fiscalité (schéma 4) : `fiscal_taxes`, `fiscal_rules` (nombres en texte décimal canonique), `fiscal_rule_rates`, `customs_regimes`, `additional_codes`, `regime_tax_sets` (composantes en JSON) : le référentiel du calculateur hors connexion.

Tous les index FTS5 utilisent `unicode61 remove_diacritics 2`. Le client lit les paquets aux schémas 2, 3 et 4 ; le calculateur n'apparaît qu'avec un paquet au schéma 4. Manifeste JSON à côté : version, date, empreinte SHA-256, taille, contenu (articles par texte, codes et valeurs du tarif, termes, documents et pages).

## 4. Base personnelle du client (drift, sur l'appareil)

Schéma 3 : `favoris`, `notes`, `historique`, `reglages` (schéma 1), `recherches` (schéma 2), `simulations` (schéma 3 : titre, date de la déclaration, données saisies et résultat en JSON, statut, total, version des règles utilisées, date d'enregistrement). Les mises à niveau 1 → 3 et 2 → 3 sont testées (`utilisateur_test.dart`). Ces données ne quittent pas l'appareil.

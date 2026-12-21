# Schéma de la base de données

PostgreSQL 16. Migrations Alembic dans `backend/migrations/versions/`. Le test `test_models_match_migrations` vérifie à chaque exécution que les modèles SQLAlchemy et les migrations décrivent exactement le même schéma.

## 1. Tables en place (phases 1 et 1 bis : 25 tables, migrations 0001 à 0003)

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

## 2. Tables du §9 prévues

| Phase | Tables |
|---|---|
| 2 | `favorites`, `personal_notes`, `search_history`, `data_updates` |
| 3 | `hs_notes` (notes aujourd'hui dans `hs_chapters.notes` et `hs_sections.notes`), `product_categories`, `products`, `product_synonyms`, `cedeao_tariffs`, `tax_rules`, `tax_dependencies`, `additional_codes`, `exchange_rates`, `simulations`, `simulation_items`, `simulation_taxes`, `valuation_rules`, `origin_rules` |
| 4 | `exemptions`, `exemption_conditions`, `customs_regimes`, `officer_grades`, `career_rules`, `disciplinary_rules`, `customs_offices`, `procedures`, `procedure_steps`, `restricted_goods`, `offenses`, `sanctions`, `document_templates` |
| 5 | `courses`, `lessons`, `quiz_questions`, `quiz_answers`, `user_progress`, `ai_conversations` |
| 6 | `notifications`, `regulatory_news` |

Règles communes : codes tarifaires en `text` ; montants et taux en `numeric` ; chaque donnée réglementaire avec source, page, dates, version, statut et validation.

## 3. Paquet de données hors ligne (client)

Fichier SQLite `douane-guinee-pro-donnees-VERSION.sqlite` (schéma 3) produit par `python -m app.cli build-pack DOSSIER VERSION` :
- textes : `meta`, `documents`, `nodes`, `articles` (version courante, fichier source et pages de cette version, statut, note éditoriale, nombre de versions), `article_versions` (schéma 3 : toutes les versions publiques des articles qui en ont plusieurs, avec leur statut, leurs dates, leur page et leur fichier source), `refs`, index `articles_fts` ;
- tarif : `tariff_versions`, `tax_types`, `hs_chapters` (avec section et notes), `hs_codes`, `tariff_values`, index `hs_codes_fts` ;
- dictionnaire : `glossary`, index `glossary_fts` ;
- bibliothèque : `library_documents` (droits, lien, empreinte), `library_pages` (jamais pour une publication sous droits réservés), index `library_pages_fts`.

Tous les index FTS5 utilisent `unicode61 remove_diacritics 2`. Le client lit les paquets au schéma 2 (sans historique) comme au schéma 3. Manifeste JSON à côté : version, date, empreinte SHA-256, taille, contenu (articles par texte, codes et valeurs du tarif, termes, documents et pages).

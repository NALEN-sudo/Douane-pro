# Schéma de la base de données

PostgreSQL 16. Migrations Alembic dans `backend/migrations/versions/`. Le test `test_models_match_migrations` vérifie à chaque exécution que les modèles SQLAlchemy et les migrations décrivent exactement le même schéma.

## 1. Tables en place (phase 1)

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
| `source_files` | `filename`, `sha256`, `page_count`, `kind` (`pdf_texte`, `pdf_scan`), `printed_page_offset` | `sha256` unique |
| `source_pages` | `source_file_id`, `pdf_page`, `printed_page`, `ocr` | Unique (`source_file_id`, `pdf_page`) |
| `legal_documents` | `code`, `title`, `short_title`, `reference`, `doc_type`, `document_date`, `publication_date`, `entry_into_force`, `status`, `notes`, `source_file_id` | `code` unique ; statut contrôlé |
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

## 2. Tables du §9 prévues

| Phase | Tables |
|---|---|
| 2 | `favorites`, `personal_notes`, `search_history`, `data_updates` |
| 3 | `hs_sections`, `hs_chapters`, `hs_codes`, `hs_notes`, `product_categories`, `products`, `product_synonyms`, `tariff_versions`, `national_tariffs`, `cedeao_tariffs`, `tax_types`, `tax_rules`, `tax_dependencies`, `additional_codes`, `exchange_rates`, `simulations`, `simulation_items`, `simulation_taxes`, `valuation_rules`, `origin_rules` |
| 4 | `exemptions`, `exemption_conditions`, `customs_regimes`, `officer_grades`, `career_rules`, `disciplinary_rules`, `customs_offices`, `procedures`, `procedure_steps`, `restricted_goods`, `offenses`, `sanctions`, `document_templates`, `glossary` |
| 5 | `courses`, `lessons`, `quiz_questions`, `quiz_answers`, `user_progress`, `ai_conversations` |
| 6 | `notifications`, `regulatory_news` |

Règles communes : codes tarifaires en `text` ; montants et taux en `numeric` ; chaque donnée réglementaire avec source, page, dates, version, statut et validation.

## 3. Paquet de données hors ligne (client)

Fichier SQLite produit par `python -m app.cli build-pack DOSSIER VERSION` : tables `meta`, `documents`, `nodes`, `articles` (version courante, pages, statut, note éditoriale), `refs`, et index `articles_fts` (FTS5, `unicode61 remove_diacritics 2`). Manifeste JSON à côté : version, date, empreinte SHA-256, taille, nombre d'articles par texte.

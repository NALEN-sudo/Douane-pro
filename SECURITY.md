# Sécurité

Référentiels : OWASP ASVS 4 (backend) et OWASP MASVS 2 (client), appliqués selon le niveau de risque du projet. Ce fichier distingue ce qui est **en place et testé** de ce qui est **prévu**.

## 1. En place (phase 1)

| Contrôle | Mise en œuvre | Test |
|---|---|---|
| Hachage des mots de passe | Argon2id (`argon2-cffi`, profil RFC 9106 faible mémoire), rehachage automatique si les paramètres changent | `test_password_stored_with_argon2id` |
| Politique de mot de passe | 10 caractères minimum, majuscules, minuscules et chiffres ; 12 pour un administrateur créé en ligne de commande | `test_register_rejects_weak_password_and_duplicate` |
| Énumération des comptes | Même message et même coût de calcul pour un compte inconnu et un mauvais mot de passe | `test_wrong_password_same_message_as_unknown_account` |
| Limitation des tentatives | 5 échecs par compte ou 30 par IP sur 15 minutes, puis 429 avec `Retry-After` ; tentatives conservées en base | `test_login_throttled_after_repeated_failures` |
| Jetons | Accès JWT HS256 15 min (émetteur, expiration et type contrôlés) ; rafraîchissement opaque haché, rotation à chaque usage, réutilisation détectée et famille révoquée | `test_refresh_rotation_and_reuse_detection`, `test_invalid_or_tampered_token_rejected` |
| Déconnexion | Révocation de la famille de jetons | `test_logout_revokes_session` |
| Autorisations côté serveur | RBAC (8 rôles, 11 permissions), contrôles par dépendance FastAPI ; édition, validation et publication séparées | `test_rbac_audit_logs`, `test_role_matrix_matches_specification` |
| Journalisation des actions sensibles | Inscription, connexions, échecs, blocages, réutilisation de jeton, déconnexion, imports | `test_rbac_audit_logs` |
| Injections SQL | Requêtes paramétrées uniquement (SQLAlchemy, `text()` avec paramètres liés) | Revue de code |
| XSS dans les extraits de recherche | Texte échappé avant l'insertion des balises `<mark>` | `test_search_accent_insensitive_with_highlight` |
| Secrets | Aucun secret par défaut ; démarrage refusé si `DGP_JWT_SECRET` < 32 caractères ; `.env` ignoré par Git | `test_settings_refuse_weak_secret`, `test_no_secret_in_source` |
| Limitation globale du débit | 120 requêtes par minute et par IP sur `/api/` (en mémoire) | `test_rate_limit_middleware` |
| En-têtes | `X-Content-Type-Options`, `Referrer-Policy`, `X-Request-ID` ; HSTS et `X-Frame-Options` côté Nginx | `test_health_and_openapi` |
| Intégrité des sources | Empreinte SHA-256 vérifiée à l'import, contre le manifeste ; fichier absent refusé | `test_import_refuses_altered_or_missing_source` |
| Sauvegardes chiffrées | `pg_dump` + AES-256 (clé PBKDF2, 200 000 itérations), empreinte vérifiée avant restauration, rétention configurable | `test_backup_and_restore` |
| Conteneur | Utilisateur non root (uid 10001), image minimale | CI Docker |
| Signature des APK Android | Clé RSA 4096 bits (PKCS12, alias `douaneguineepro`, valable jusqu'en 2054) créée sur le poste du porteur du projet, sauvegardée hors ligne par lui ; dans la CI, lue dans les secrets du dépôt (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`), écrite dans le dossier temporaire du job, jamais dans le dépôt ni dans le journal ; mot de passe transmis aux seules étapes de compilation et de contrôle ; empreinte de chaque APK vérifiée contre celle de la clé | Étape « Contrôler les APK » de la CI Flutter |
| Mise à jour depuis l'application (client 0.9.0) | Description (`version.json`) et APK lus dans la même publication GitHub, en HTTPS ; taille et empreinte SHA-256 de l'APK contrôlées avant l'installation, fichier supprimé en cas d'écart ; installation toujours confirmée par l'utilisateur dans l'installateur d'Android, qui refuse un APK signé par une autre clé ; publication créée par la CI seulement si les APK portent le certificat de la clé permanente | `mise_a_jour_test.dart`, tâche « Publication de la version Android » |

## 2. Prévu

| Contrôle | Phase |
|---|---|
| MFA TOTP obligatoire pour les rôles administrateur et super administrateur (colonnes déjà présentes) | 6 |
| Limitation du débit partagée entre processus (Redis) | 6 |
| Validation des fichiers importés : type réel, taille, analyse antivirus (ClamAV), traitement hors du processus web | 6 |
| Chiffrement du secret MFA au repos | 6 |
| Analyse des dépendances (`pip-audit`, Dependabot) et analyse statique (Bandit, `flutter analyze`) en CI | 1 (avec le dépôt GitHub) |
| Client : stockage des jetons dans le trousseau du système (`flutter_secure_storage`), pas de jeton en clair sur le Web, épinglage facultatif du certificat | 1 et 2 |
| Assistant IA : connecteur désactivé par défaut, contenu des documents traité comme des données (jamais comme des instructions), aucun envoi externe sans autorisation de l'administrateur | 5 |
| Protection des données personnelles : minimisation, export et suppression du compte | 6 |

## 3. Signaler une vulnérabilité

Ne pas ouvrir de ticket public. Écrire au responsable du projet (adresse à définir avant la mise en production).

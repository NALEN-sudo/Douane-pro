# Plan de tests

## 1. Principes

- Les tests du backend s'exécutent sur un **PostgreSQL réel** : grappe temporaire créée par `backend/tests/pgtemp.py`, ou base fournie par `DGP_TEST_DATABASE_URL` (CI).
- Les résultats fiscaux attendus proviendront de cas de référence validés ; aucun cas n'est inventé. En attendant les bulletins de liquidation réels, les 14 cas de `data/fixtures/calculs/cas_reference.json` portent l'origine « textes » : leurs résultats sont calculés indépendamment du moteur (fractions exactes, `scripts/validation/cas_calcul.py`) à partir des règles réunies, toutes « À vérifier ». Ils vérifient l'application des règles, pas leur exactitude.
- Une assertion n'est jamais supprimée pour faire passer un test. Une attente erronée est corrigée et la correction est expliquée dans le test.
- Couverture minimale : 90 % pour le moteur fiscal et les composants critiques, 80 % pour la logique métier (§17). Le backend est contrôlé à 90 % en CI.

## 2. Lancer les tests

```bash
cd backend
pip install -r requirements.txt pytest pytest-cov httpx
python -m pytest --cov=app
```

## 3. Couverture actuelle (phase 1)

| Catégorie | Tests | Fichier |
|---|---|---|
| Unitaires et API | Authentification, jetons, rôles, documents, structure, articles, pagination, recherche, santé, OpenAPI | `test_auth.py`, `test_legal.py` |
| Documentaires | 467 et 63 articles, concordance intégrale texte en base / données extraites (elles-mêmes contrôlées mot à mot contre le PDF), pages d'origine, statuts, notes « À vérifier », renvois (197, tous résolus), articles « bis » | `test_legal.py`, `scripts/validation/controle_donnees_juridiques.py` |
| Migrations | Modèles = migrations ; montée, descente, remontée sur base vierge | `test_migrations_security.py` |
| Sécurité | Argon2id, énumération, limitation, rotation et réutilisation de jetons, RBAC, secret faible, absence de secret dans le code, limitation du débit, extraits échappés | `test_auth.py`, `test_migrations_security.py` |
| Restauration | Sauvegarde chiffrée, restauration dans une base distincte, comparaison des comptes, recherche fonctionnelle après restauration, refus sur empreinte falsifiée | `test_backup_restore.py` |
| Hors connexion (données) | Paquet SQLite : empreinte, contenu, FTS5 insensible aux accents, pages, intégrité | `test_datapack_cli.py` |
| Fumée Docker | Image, migrations au démarrage, import, interrogation de l'API | `.github/workflows/docker.yml` |
| Fiscalité (phase 3) | Import idempotent, transcription des notes circulaires contre le tarif, sources et statuts des règles, 14 cas de calcul communs, couverture du §17.1, règles de démonstration (taxe par quantité, règles contradictoires, erreurs, avertissements), API | `test_fiscal.py` |
| Client (phase 3) | Type décimal, mêmes 14 cas sur le paquet hors connexion, règles de démonstration, écran du calculateur, simulations et mise à niveau de la base personnelle, accessibilité du calculateur | `decimal_test.dart`, `moteur_test.dart`, `calculateur_test.dart`, `utilisateur_test.dart`, `accessibilite_test.dart` |

## 4. À venir

| Catégorie | Phase |
|---|---|
| Client Flutter : tests unitaires (Dart), tests de widgets, tests d'intégration sur Android, iOS, Windows et Web | 1 et 2 |
| Non-régression V1 : chaque fonction de `legacy/v1-douanes-gn` rejouée sur le client V5 | 2 |
| Synchronisation et reprise de téléchargement des paquets | 2 et 6 |
| Moteur fiscal : cas du §17.1 sur des bulletins de liquidation réels validés (en attente des documents) ; les cas tirés des textes sont en place | 3 |
| Performances : démarrage, recherche locale, calcul ; tests de charge de l'API | 7 |
| Sécurité : analyse de dépendances, analyse statique, tests d'intrusion ciblés | 7 |

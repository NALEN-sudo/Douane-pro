# CLAUDE.md — consignes du projet DOUANE GUINÉE PRO

À lire au début de chaque session. Le cahier des charges complet est dans `CAHIER_DES_CHARGES.md`.

## Contexte

Application d'assistance douanière pour la République de Guinée : bibliothèque juridique, nomenclature, fiscalité, calculateur, procédures, formation, assistant IA. Plateformes : Android, iOS, Windows, Web. Hors connexion en priorité. Langue : français.

L'application n'est **pas** un service officiel de l'État. Elle ne doit jamais se présenter comme tel (§2).

## État actuel

- Phase en cours : voir `PROGRESS.md` (dernière section).
- Décisions : Flutter (D-001) ; compilation sur GitHub Actions (D-002) ; voir `ARCHITECTURE.md`.
- Version existante gelée : `legacy/v1-douanes-gn/` (HTML/JS, Capacitor, Electron). Ne pas la modifier ; elle sert de référence de non-régression.
- Données juridiques : `data/extracted/` (Code « Importé », Statut « À vérifier »).

## Règles impératives (§22)

1. Créer les fichiers dans le dépôt, ne pas se limiter à du code dans la conversation.
2. Jamais de maquette à la place d'une fonctionnalité ; jamais de bouton inactif dans une version déclarée fonctionnelle.
3. Jamais de suppression de données sans sauvegarde.
4. **Jamais de donnée juridique ou fiscale inventée.** Une donnée incertaine porte le statut « À vérifier ».
5. Données de démonstration seulement dans `data/fixtures/`, marquées `demo: true`, jamais en production.
6. Ne jamais masquer une erreur de compilation ; ne jamais présenter une compilation non exécutée comme réussie.
7. Ne jamais contourner un test en supprimant son assertion.
8. Aucun secret dans le code ; variables d'environnement (`.env.example` documente les clés).
9. Documenter chaque décision technique (`docs/`), mettre à jour `PROGRESS.md` après chaque phase et `CHANGELOG.md` à chaque modification.
10. Demander une autorisation avant toute opération destructive ou tout déploiement externe payant.

## Conventions de données

- Statuts : Brouillon, Importé, À vérifier, Validé, Publié, Abrogé, Archivé. Seul un expert réglementaire valide.
- Chaque donnée réglementaire : identifiant, source, référence, page d'origine, dates de publication, d'entrée en vigueur et de fin, version, statut, validation, historique.
- Codes SH et tarifaires : **chaînes de caractères** (zéros initiaux).
- Montants : arithmétique **décimale** (`decimal.Decimal` en Python, type décimal équivalent côté client), jamais de flottants binaires.
- Les calculs fiscaux sont faits par le moteur déterministe, jamais par le modèle de langage.
- Résultats de calcul présentés comme des estimations, avec date et version des règles.
- Ne pas envoyer de document à une IA externe sans autorisation de l'administrateur.

## Carte du dépôt

| Dossier | Rôle |
|---|---|
| `apps/mobile_desktop_web/` | Client multiplateforme (V5) |
| `apps/admin/` | Interface d'administration |
| `backend/` | API FastAPI (`app/` en couches, `migrations/` Alembic, `tests/`) |
| `data/raw`, `extracted`, `validated`, `exports`, `fixtures` | Données brutes, extraites, validées, rapports, démonstration |
| `documents/official/` | PDF officiels et `SHA256SUMS` |
| `scripts/import`, `validation`, `backup`, `deployment` | Pipelines |
| `infrastructure/` | Docker, Nginx, CI |
| `docs/` | Audit, traçabilité, architecture, décisions |
| `legacy/` | Versions antérieures gelées |

## Commandes vérifiées

```bash
# Contrôle d'intégrité des données juridiques (pip install pymupdf)
python3 -I scripts/validation/controle_donnees_juridiques.py .

# Backend : tests sur PostgreSQL réel (grappe temporaire créée automatiquement, ou DGP_TEST_DATABASE_URL)
cd backend && pip install -r requirements.txt pytest pytest-cov httpx && python -m pytest --cov=app

# Backend : exploitation (DGP_DATABASE_URL et DGP_JWT_SECRET requis)
python -m app.cli migrate
python -m app.cli import-legal            # textes décrits dans data/extracted/documents.json
python -m app.cli import-fiscal           # règles datées, notes circulaires, régimes fiscaux (data/extracted/fiscalite/)
python -m app.cli build-pack data/exports/packs 2026.12.3
uvicorn app.main:create_app --factory     # documentation : /api/docs

# Client Flutter (Flutter 3.50.3) : voir apps/mobile_desktop_web/README.md
cd apps/mobile_desktop_web
bash tool/preparer_donnees.sh && python tool/preparer_polices.py
flutter create --platforms=android,ios,windows,web --org com.douaneguineepro --project-name douane_guinee_pro .
python tool/configurer_plateformes.py
flutter pub get && dart run build_runner build --delete-conflicting-outputs
flutter analyze && flutter test
```

Vérification d'une compilation sans session GitHub : `git fetch origin ci-journal` puis lire `RESUME.md`,
les journaux `*.log` et les captures `captures/*.png` de cette branche (D-019).
Le connecteur GitHub ne peut ni modifier `.github/workflows/` ni envoyer de fichier binaire :
ces changements passent par le porteur du projet (`git push` depuis son poste).

## Environnement de réalisation (cloud)

- Disponibles : Python 3.13, Node 22, PostgreSQL 16, SQLite 3.53 avec FTS5, Chrome et Playwright, GitHub.
- Refusés par le réseau : SDK Dart et Flutter, SDK Android, Gradle, Maven. Pas de macOS.
- Les compilations Android, iOS et Windows passent par la CI (GitHub Actions) tant que ces accès ne sont pas ouverts.

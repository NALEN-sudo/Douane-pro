# Matrice de traçabilité

Relie chaque exigence du cahier des charges à son implémentation et à ses tests. Mise à jour à la fin de chaque phase.

**État :** Fait (implémenté et testé), Partiel (V1 ou implémentation incomplète), À faire, Bloqué-D (document manquant), Bloqué-P (prérequis technique ou décision manquant).

Dernière mise à jour : phase 0, 20 décembre 2026.

## Données et documents

| ID | Exigence | § | État | Implémentation actuelle | Phase | Test prévu | Blocage |
|---|---|---|---|---|---|---|---|
| D-01 | Lire PDF, Word, Excel, CSV, JSON | 4.1 | Partiel | PDF numérique et scanné traités (scripts V1) | 2, 3 | Import d'un fichier de chaque format | — |
| D-02 | OCR des documents numérisés | 4.1 | Partiel | Tesseract `fra` utilisé pour le Statut | 2 | Score de confiance par page | — |
| D-03 | Détecter titres, livres, chapitres, sections, articles | 4.1 | Fait (Code) | `scripts/import/parse_code_douanes.py` | 2 | Comptes contre la table des matières | — |
| D-04 | Reconstituer les tableaux tarifaires | 4.1 | À faire | — | 3 | Lignes et colonnes contre l'original | Bloqué-D |
| D-05 | Détecter les doublons et données incomplètes | 4.1 | Partiel | Contrôle des numéros d'articles | 2 | Rapport d'import | — |
| D-06 | Conserver les pages originales | 4.1, 10 | À faire | Non conservées en V1 | 2 | Chaque article a une page PDF et imprimée | — |
| D-07 | Rapport d'importation et soumission à validation | 4.1 | Partiel | `data/exports/rapport_integrite_phase0.md` | 2 | Rapport généré à chaque import | — |
| D-08 | Statut « À vérifier » pour les données incertaines | 4.1, 10 | Partiel | Documenté, pas encore stocké | 2 | Statut présent sur chaque enregistrement | — |
| D-09 | Métadonnées réglementaires complètes par donnée | 10 | À faire | — | 2 | Validation de schéma | — |
| D-10 | Consulter les règles applicables à une date passée | 10 | À faire | — | 2, 3 | Requête « à la date du » | — |
| D-11 | Historique conservé à chaque remplacement | 10 | À faire | — | 2 | Aucune suppression physique | — |

## Modules fonctionnels

| ID | Module | État | Implémentation actuelle | Phase | Test prévu | Blocage |
|---|---|---|---|---|---|---|
| M-01 | Tableau de bord | Partiel | Accueil V1 : accès direct, récents | 2 | Test d'interface | — |
| M-02 | Code des douanes | Partiel | V1 : navigation, numéro, recherche, surlignage, renvois, copie, partage, favoris, notes, hors ligne. Manquent : source, version et date par article, document original, historique | 2 | Non-régression V1 et tests documentaires | — |
| M-03 | Statut particulier par thèmes | Partiel | V1 : texte intégral par chapitres | 2, 4 | Chaque thème renvoie à des articles existants | Relecture humaine |
| M-04 | Grades et carrières | À faire | — | 4 | Grades = art. 2 ; aucune donnée sans référence | Arrêté de concordance (art. 3) |
| M-05 | Nomenclature tarifaire | À faire | — | 3 | Zéros initiaux, codes uniques | Bloqué-D |
| M-06 | Encyclopédie des marchandises | À faire | — | 3, 4 | Chaque fiche cite un code et une source | Bloqué-D |
| M-07 | Tarif extérieur commun | À faire | — | 3 | Taux contre la source | Bloqué-D |
| M-08 | Fiscalité douanière (référentiel) | À faire | — | 3 | Règle sans fondement jamais appliquée | Bloqué-D |
| M-09 | Calculateur douanier | À faire | — | 3 | Cas du §17.1, arithmétique décimale | Bloqué-D (taux) |
| M-10 | Simulateur automobile | À faire | — | 4 | Cas de référence validés | Bloqué-D |
| M-11 | Régimes douaniers | À faire | — | 4 | Chaque fiche renvoie au Titre VI du Code | — |
| M-12 | Origine et valeur en douane | À faire | — | 4 | Renvois aux art. 30 et suivants | Partiellement Bloqué-D |
| M-13 | Procédures douanières | À faire | — | 4 | Étapes sourcées | Bloqué-D (textes d'application) |
| M-14 | SYDONIA World (guide pédagogique) | À faire | — | 4 | Aucune donnée réelle confidentielle | Bloqué-D |
| M-15 | GUCEG | À faire | — | 4 | Liens vérifiés | Bloqué-D |
| M-16 | Contentieux | À faire | — | 4 | Sanctions = texte du Titre XI | — |
| M-17 | Marchandises prohibées et réglementées | À faire | — | 4 | Distinction interdiction, restriction, autorisation | Partiellement Bloqué-D |
| M-18 | Exonérations | À faire | — | 4 | Fondement juridique obligatoire | Bloqué-D |
| M-19 | Documents administratifs (modèles) | À faire | — | 4 | Export PDF et Word, mention « non officiel » | — |
| M-20 | Formation | À faire | — | 5 | Chaque question liée à un article | — |
| M-21 | Dictionnaire douanier | À faire | — | 4 | 28 définitions de l'art. 1er | — |
| M-22 | Annuaire | À faire | — | 4 | Aucune coordonnée inventée | Bloqué-D |
| M-23 | Assistant IA (RAG) | À faire | — | 5 | Citations obligatoires, refus d'inventer un taux, résistance aux injections | Choix du fournisseur et clés |
| M-24 | Veille réglementaire | À faire | — | 6 | Rien publié sans validation | — |
| M-25 | Favoris et espace personnel | Partiel | V1 : favoris, notes, historique, export des notes (local) | 2, 6 | Dossiers, synchronisation | — |
| M-26 | Administration | À faire | — | 6 | RBAC, journaux, sauvegarde et restauration | — |

## Architecture et exigences transverses

| ID | Exigence | § | État | Phase | Test prévu | Blocage |
|---|---|---|---|---|---|---|
| T-01 | Client Flutter, Riverpod, GoRouter, Drift, SQLite, FTS5 | 6.1 | Bloqué-P | 1 | Compilation sur 4 plateformes | Décision technologique et accès réseau |
| T-02 | Backend FastAPI, PostgreSQL, SQLAlchemy, Alembic, Pydantic | 6.2 | À faire (outils vérifiés) | 1 | Tests API | — |
| T-03 | Docker, Compose, Nginx, HTTPS, CI/CD, sauvegardes, supervision | 6.3 | À faire | 1, 8 | Démarrage de la pile complète | Docker non vérifié |
| T-04 | Architecture en couches (logique fiscale indépendante de l'interface) | 6.4 | À faire | 1 | Tests du moteur sans interface | — |
| T-05 | Charte graphique du §7.1 | 7.1 | Partiel | 1 | Contraste AA | V1 utilise d'autres verts |
| T-06 | Exigences ergonomiques | 7.2 | Partiel | 1, 2 | Clavier, petits écrans, chargement | — |
| T-07 | 24 écrans principaux | 7.3 | Partiel (7 sur 24 en V1 : tableau de bord, recherche, bibliothèque, consultation, favoris, historique, paramètres) | 1 à 6 | Test d'interface par écran | — |
| T-08 | Base relationnelle du §9 (60 tables) | 9 | À faire | 1 à 6 | Migrations et restauration | — |
| T-09 | API REST versionnée du §11 | 11 | À faire | 1 à 6 | Tests API par point d'entrée | — |
| T-10 | Hors connexion : SQLite local, paquets versionnés, synchronisation différentielle, reprise, intégrité | 12 | Partiel | 2, 6 | Tests hors connexion et synchronisation | — |
| T-11 | Sécurité OWASP ASVS et MASVS, Argon2id, MFA administrateurs | 13 | À faire | 1, 6, 7 | Tests de sécurité | — |
| T-12 | Rôles et autorisations | 14 | À faire | 1, 6 | Matrice des permissions | — |
| T-13 | Performances (démarrage < 3 s, recherche < 500 ms, calcul < 1 s) | 15 | Non mesuré | 7 | Mesures sur appareil de référence | Appareils de test |
| T-14 | Couverture : 90 % moteur fiscal, 80 % logique métier | 17 | À faire | 1 à 7 | Rapport de couverture | — |

## Livrables (§19)

| ID | Livrable | État | Blocage |
|---|---|---|---|
| L-01 | Code source complet | Partiel (V1) | — |
| L-02 | APK Android | À faire | Accès réseau ou CI |
| L-03 | AAB Android | À faire | Accès réseau ou CI, clé de signature |
| L-04 | Projet iOS compilable | Partiel (projet V1 non compilé) | Mac ou CI macOS |
| L-05 | Version iOS signée | À faire | Compte Apple Developer |
| L-06 | Installateur Windows | Partiel (V1 : exécutable portable, pas d'installeur) | Wine ou CI Windows |
| L-07 | Application Web installable | Fait (V1) | — |
| L-08 à L-12 | Backend, base de données, scripts SQL, d'import et de migration | À faire | — |
| L-13 à L-22 | Documentations, manuels, rapports, guides | Partiel (audit, intégrité) | — |

"""Rôles et permissions (§14). Source unique : la migration de données et les tests lisent ces listes."""

PERMISSIONS = {
    "legal.read": "Consulter les textes publics",
    "favorites.manage": "Gérer ses favoris, notes et simulations",
    "tools.professional": "Utiliser les outils professionnels réservés aux agents",
    "courses.manage": "Créer et modifier les cours",
    "legal.edit": "Préparer et modifier les contenus réglementaires",
    "legal.validate": "Valider juridiquement et fiscalement un contenu",
    "legal.publish": "Publier un contenu validé",
    "import.run": "Importer des documents",
    "audit.read": "Consulter les journaux",
    "users.manage": "Gérer les utilisateurs et leurs rôles",
    "security.configure": "Configurer la sécurité et les paramètres système",
}

_U = ["legal.read", "favorites.manage"]
ROLES = {
    "visiteur": ("Visiteur", "Consultation publique", ["legal.read"]),
    "utilisateur": ("Utilisateur", "Favoris et simulations", _U),
    "agent": ("Agent", "Outils professionnels autorisés", _U + ["tools.professional"]),
    "formateur": ("Formateur", "Gestion des cours", _U + ["courses.manage"]),
    "editeur": ("Éditeur", "Préparation des contenus", _U + ["legal.edit", "import.run"]),
    "expert": ("Expert réglementaire", "Validation juridique et fiscale", _U + ["legal.validate"]),
    "admin": ("Administrateur", "Gestion générale", _U + ["legal.publish", "audit.read", "users.manage", "import.run"]),
    "superadmin": ("Super administrateur", "Sécurité et configuration", list(PERMISSIONS)),
}

DEFAULT_ROLE = "utilisateur"

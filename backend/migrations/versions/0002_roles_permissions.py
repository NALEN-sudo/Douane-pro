"""Rôles et permissions du §14 (données de référence, pas de données de démonstration).

Révision : 0002
Précédente : 0001
"""
import sqlalchemy as sa
from alembic import op

# Données figées à la date de la migration : toute évolution des rôles passera par une nouvelle migration.
PERMISSIONS = {'legal.read': 'Consulter les textes publics',
 'favorites.manage': 'Gérer ses favoris, notes et simulations',
 'tools.professional': 'Utiliser les outils professionnels réservés aux agents',
 'courses.manage': 'Créer et modifier les cours',
 'legal.edit': 'Préparer et modifier les contenus réglementaires',
 'legal.validate': 'Valider juridiquement et fiscalement un contenu',
 'legal.publish': 'Publier un contenu validé',
 'import.run': 'Importer des documents',
 'audit.read': 'Consulter les journaux',
 'users.manage': 'Gérer les utilisateurs et leurs rôles',
 'security.configure': 'Configurer la sécurité et les paramètres système'}

ROLES = {'visiteur': ('Visiteur', 'Consultation publique', ['legal.read']),
 'utilisateur': ('Utilisateur', 'Favoris et simulations', ['legal.read', 'favorites.manage']),
 'agent': ('Agent',
           'Outils professionnels autorisés',
           ['legal.read', 'favorites.manage', 'tools.professional']),
 'formateur': ('Formateur', 'Gestion des cours', ['legal.read', 'favorites.manage', 'courses.manage']),
 'editeur': ('Éditeur',
             'Préparation des contenus',
             ['legal.read', 'favorites.manage', 'legal.edit', 'import.run']),
 'expert': ('Expert réglementaire',
            'Validation juridique et fiscale',
            ['legal.read', 'favorites.manage', 'legal.validate']),
 'admin': ('Administrateur',
           'Gestion générale',
           ['legal.read', 'favorites.manage', 'legal.publish', 'audit.read', 'users.manage', 'import.run']),
 'superadmin': ('Super administrateur',
                'Sécurité et configuration',
                ['legal.read',
                 'favorites.manage',
                 'tools.professional',
                 'courses.manage',
                 'legal.edit',
                 'legal.validate',
                 'legal.publish',
                 'import.run',
                 'audit.read',
                 'users.manage',
                 'security.configure'])}

revision = "0002"
down_revision = "0001"
branch_labels = None
depends_on = None


def upgrade() -> None:
    conn = op.get_bind()
    perm_ids = {}
    for code, desc in PERMISSIONS.items():
        perm_ids[code] = conn.execute(sa.text("INSERT INTO permissions (code, description) VALUES (:c, :d) RETURNING id"),
                                      {"c": code, "d": desc}).scalar_one()
    for code, (name, desc, perms) in ROLES.items():
        rid = conn.execute(sa.text("INSERT INTO roles (code, name, description) VALUES (:c, :n, :d) RETURNING id"),
                           {"c": code, "n": name, "d": desc}).scalar_one()
        for p in perms:
            conn.execute(sa.text("INSERT INTO role_permissions (role_id, permission_id) VALUES (:r, :p)"),
                         {"r": rid, "p": perm_ids[p]})


def downgrade() -> None:
    op.execute("DELETE FROM role_permissions")
    op.execute("DELETE FROM roles")
    op.execute("DELETE FROM permissions")

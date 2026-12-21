"""Commandes d'exploitation.

  python -m app.cli migrate                 applique les migrations Alembic
  python -m app.cli import-legal [RACINE]   importe les textes décrits dans data/extracted/documents.json
  python -m app.cli import-references [RACINE]  importe bibliothèque, tarif, dictionnaire et versions du Code
  python -m app.cli import-fiscal [RACINE]  importe le référentiel fiscal (règles datées, régimes), après le tarif
  python -m app.cli import-all [RACINE]     tous les imports, dans l'ordre
  python -m app.cli create-admin EMAIL NOM  crée un super administrateur (mot de passe demandé au terminal)
  python -m app.cli build-pack DOSSIER VERSION  produit le paquet de données hors ligne (SQLite + FTS5)
"""
import getpass
import json
import pathlib
import sys

from sqlalchemy import select

from app.core.database import session_scope

REPO = pathlib.Path(__file__).resolve().parents[2]


def migrate() -> None:
    from alembic import command
    from alembic.config import Config
    command.upgrade(Config(str(pathlib.Path(__file__).resolve().parents[1] / "alembic.ini")), "head")


def import_legal(root: pathlib.Path) -> list[dict]:
    from app.services.import_service import import_all
    db = session_scope()
    try:
        reports = import_all(db, root)
        db.commit()
        return reports
    except Exception:
        db.rollback()
        raise
    finally:
        db.close()


def import_references(root: pathlib.Path, fiscal: bool = True) -> list[dict]:
    from app.services.fiscal_import import import_fiscal
    from app.services.reference_import import import_references as run
    db = session_scope()
    try:
        reports = run(db, root)
        if fiscal:
            reports.append(import_fiscal(db, root))
        db.commit()
        return reports
    except Exception:
        db.rollback()
        raise
    finally:
        db.close()


def create_admin(email: str, name: str, password: str) -> None:
    from app.models import Role, User
    from app.security.passwords import hash_password
    db = session_scope()
    try:
        role = db.scalar(select(Role).where(Role.code == "superadmin"))
        db.add(User(email=email.lower(), full_name=name, password_hash=hash_password(password), roles=[role]))
        db.commit()
    finally:
        db.close()


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 1
    cmd = argv[0]
    if cmd == "migrate":
        migrate()
    elif cmd == "import-legal":
        for r in import_legal(pathlib.Path(argv[1]) if len(argv) > 1 else REPO):
            print(json.dumps(r, ensure_ascii=False))
    elif cmd == "import-fiscal":
        from app.services.fiscal_import import import_fiscal
        db = session_scope()
        try:
            report = import_fiscal(db, pathlib.Path(argv[1]) if len(argv) > 1 else REPO)
            db.commit()
        finally:
            db.close()
        print(json.dumps(report, ensure_ascii=False, default=str))
    elif cmd in ("import-references", "import-all"):
        root = pathlib.Path(argv[1]) if len(argv) > 1 else REPO
        reports = (import_legal(root) if cmd == "import-all" else []) + import_references(root)
        for r in reports:
            print(json.dumps(r, ensure_ascii=False, default=str))
    elif cmd == "build-pack" and len(argv) == 3:
        from app.services.datapack_service import build_pack
        db = session_scope()
        try:
            print(json.dumps(build_pack(db, pathlib.Path(argv[1]), argv[2]), ensure_ascii=False, indent=2))
        finally:
            db.close()
    elif cmd == "create-admin" and len(argv) == 3:
        pw = getpass.getpass("Mot de passe : ")
        if len(pw) < 12:
            print("Mot de passe trop court (12 caractères minimum pour un administrateur)")
            return 1
        create_admin(argv[1], argv[2], pw)
    else:
        print(__doc__)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

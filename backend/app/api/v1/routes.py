"""Points d'entrée de l'API v1. Les routeurs restent minces : la logique est dans app/services."""
from datetime import date

from fastapi import APIRouter, Depends, Query, Request
from sqlalchemy import func, select, text
from sqlalchemy.orm import Session

from app.core.database import get_session
from app.core.pagination import Page, PageParams
from app.models import AuditLog, User
from app.schemas.auth import LoginIn, RefreshIn, RegisterIn, TokenOut, UserOut
from app.schemas.legal import ArticleDetail, ArticleSummary, DocumentOut, NodeOut, SearchHit
from app.security.deps import client_ip, current_user, require_permission
from app.services import auth_service, legal_service

router = APIRouter(prefix="/api/v1")
read_legal = Depends(require_permission("legal.read"))


@router.get("/health", tags=["système"], summary="État du service et de la base")
def health(db: Session = Depends(get_session)):
    db.execute(text("SELECT 1"))
    return {"status": "ok", "database": "ok"}


# ------------------------------------------------------------------ authentification
def _user_out(u: User) -> UserOut:
    return UserOut(id=u.id, email=u.email, full_name=u.full_name, roles=sorted(r.code for r in u.roles),
                   permissions=sorted(u.permission_codes), mfa_enabled=u.mfa_enabled, created_at=u.created_at)


@router.post("/auth/register", response_model=UserOut, status_code=201, tags=["authentification"], summary="Créer un compte")
def register(body: RegisterIn, request: Request, db: Session = Depends(get_session)):
    return _user_out(auth_service.register(db, body.email, body.full_name, body.password, client_ip(request)))


@router.post("/auth/login", response_model=TokenOut, tags=["authentification"], summary="Se connecter")
def login(body: LoginIn, request: Request, db: Session = Depends(get_session)):
    return auth_service.login(db, body.email, body.password, client_ip(request), request.headers.get("user-agent"))


@router.post("/auth/refresh", response_model=TokenOut, tags=["authentification"], summary="Renouveler la session (rotation)")
def refresh(body: RefreshIn, request: Request, db: Session = Depends(get_session)):
    return auth_service.refresh(db, body.refresh_token, client_ip(request), request.headers.get("user-agent"))


@router.post("/auth/logout", status_code=204, tags=["authentification"], summary="Se déconnecter")
def logout(body: RefreshIn, user: User = Depends(current_user), db: Session = Depends(get_session)):
    auth_service.logout(db, body.refresh_token, user)


@router.get("/auth/me", response_model=UserOut, tags=["authentification"], summary="Profil courant")
def me(user: User = Depends(current_user)):
    return _user_out(user)


# ------------------------------------------------------------------ bibliothèque juridique
@router.get("/legal/documents", response_model=list[DocumentOut], tags=["juridique"], dependencies=[read_legal],
            summary="Textes disponibles, avec statut et source")
def documents(db: Session = Depends(get_session)):
    return legal_service.list_documents(db)


@router.get("/legal/documents/{code}/structure", response_model=list[NodeOut], tags=["juridique"], dependencies=[read_legal],
            summary="Sommaire hiérarchique d'un texte")
def document_structure(code: str, db: Session = Depends(get_session)):
    return legal_service.structure(db, code)


@router.get("/legal/articles", response_model=Page[ArticleSummary], tags=["juridique"], dependencies=[read_legal],
            summary="Articles d'un texte (filtres : numéro, élément du sommaire)")
def articles(document: str = Query(..., description="Code du texte, ex. code-douanes-2015"),
             number: str | None = Query(None, description="Numéro d'article, ex. 59 ou 356 bis"),
             node: int | None = Query(None, description="Identifiant d'un titre, chapitre ou section"),
             pg: PageParams = Depends(), db: Session = Depends(get_session)):
    items, total = legal_service.list_articles(db, document, number, node, pg.offset, pg.size)
    return Page(items=items, total=total, page=pg.page, size=pg.size)


@router.get("/legal/articles/{article_id}", response_model=ArticleDetail, tags=["juridique"], dependencies=[read_legal],
            summary="Article avec source, pages, version, statut et renvois")
def article(article_id: int, at: date | None = Query(None, description="Version applicable à cette date (AAAA-MM-JJ)"),
            db: Session = Depends(get_session)):
    return legal_service.get_article(db, article_id, at)


@router.get("/search", response_model=Page[SearchHit], tags=["recherche"], dependencies=[read_legal],
            summary="Recherche plein texte (insensible aux accents) et accès par numéro d'article")
def search(q: str = Query(..., max_length=200), document: str | None = None, pg: PageParams = Depends(),
           db: Session = Depends(get_session)):
    items, total = legal_service.search(db, q, document, pg.offset, pg.size)
    return Page(items=items, total=total, page=pg.page, size=pg.size)


# ------------------------------------------------------------------ administration
@router.get("/admin/audit-logs", tags=["administration"], summary="Journal des actions sensibles")
def audit_logs(pg: PageParams = Depends(), action: str | None = None,
               _: User = Depends(require_permission("audit.read")), db: Session = Depends(get_session)):
    q = select(AuditLog)
    if action:
        q = q.where(AuditLog.action == action)
    total = db.scalar(select(func.count()).select_from(q.subquery()))
    rows = db.scalars(q.order_by(AuditLog.id.desc()).offset(pg.offset).limit(pg.size)).all()
    return {"items": [dict(id=r.id, at=r.at, actor=r.actor_user_id, action=r.action, entity_type=r.entity_type,
                           entity_id=r.entity_id, ip=r.ip, details=r.details) for r in rows],
            "total": total, "page": pg.page, "size": pg.size}

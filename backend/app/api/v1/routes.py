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
from app.schemas.reference import (ChapterDetail, ChapterOut, GlossaryOut, HsCodeDetail, LibraryDocumentOut, LibraryHit,
                                   LibraryPageOut, TariffHit, TariffVersionOut, TaxTypeOut)
from app.security.deps import client_ip, current_user, require_permission
from app.schemas.fiscal import CalculationIn
from app.services import auth_service, fiscal_service, legal_service, reference_service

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
            version: int | None = Query(None, description="Identifiant d'une version de l'historique (prioritaire sur « at »)"),
            db: Session = Depends(get_session)):
    return legal_service.get_article(db, article_id, at, version)


@router.get("/search", response_model=Page[SearchHit], tags=["recherche"], dependencies=[read_legal],
            summary="Recherche plein texte (insensible aux accents) et accès par numéro d'article")
def search(q: str = Query(..., max_length=200), document: str | None = None, pg: PageParams = Depends(),
           db: Session = Depends(get_session)):
    items, total = legal_service.search(db, q, document, pg.offset, pg.size)
    return Page(items=items, total=total, page=pg.page, size=pg.size)


# ------------------------------------------------------------------ tarif (TEC SH 2022)
@router.get("/tarif/versions", response_model=list[TariffVersionOut], tags=["tarif"], dependencies=[read_legal],
            summary="Versions du tarif disponibles")
def tariff_versions(db: Session = Depends(get_session)):
    return reference_service.tariff_versions(db)


@router.get("/tarif/taxes", response_model=list[TaxTypeOut], tags=["tarif"], dependencies=[read_legal],
            summary="Droits et taxes des colonnes du tarif, avec leur source")
def tax_types(db: Session = Depends(get_session)):
    return reference_service.tax_types(db)


@router.get("/tarif/chapitres", response_model=list[ChapterOut], tags=["tarif"], dependencies=[read_legal],
            summary="Chapitres du tarif et leur section")
def tariff_chapters(version: str | None = None, db: Session = Depends(get_session)):
    return reference_service.chapters(db, version)


@router.get("/tarif/chapitres/{number}", response_model=ChapterDetail, tags=["tarif"], dependencies=[read_legal],
            summary="Chapitre : notes, positions et lignes tarifaires avec leurs droits")
def tariff_chapter(number: int, version: str | None = None, db: Session = Depends(get_session)):
    return reference_service.chapter_detail(db, number, version)


@router.get("/tarif/codes/{code}", response_model=HsCodeDetail, tags=["tarif"], dependencies=[read_legal],
            summary="Ligne tarifaire ou position (code en texte, points facultatifs) avec droits, source et statut")
def tariff_code(code: str, version: str | None = None, db: Session = Depends(get_session)):
    return reference_service.code_detail(db, code, version)


@router.get("/tarif/recherche", response_model=Page[TariffHit], tags=["tarif"], dependencies=[read_legal],
            summary="Recherche par code (préfixe) ou par désignation (insensible aux accents)")
def tariff_search(q: str = Query(..., max_length=200), version: str | None = None,
                  kind: str | None = Query(None, pattern="^(position|ligne)$"), pg: PageParams = Depends(),
                  db: Session = Depends(get_session)):
    items, total = reference_service.search_tariff(db, q, version, kind, pg.offset, pg.size)
    return Page(items=items, total=total, page=pg.page, size=pg.size)


# ------------------------------------------------------------------ dictionnaire
@router.get("/dictionnaire", response_model=Page[GlossaryOut], tags=["dictionnaire"], dependencies=[read_legal],
            summary="Termes définis par les textes, avec leur source")
def glossary(q: str | None = Query(None, max_length=200), pg: PageParams = Depends(), db: Session = Depends(get_session)):
    items, total = reference_service.glossary(db, q, pg.offset, pg.size)
    return Page(items=items, total=total, page=pg.page, size=pg.size)


# ------------------------------------------------------------------ bibliothèque documentaire
@router.get("/bibliotheque/documents", response_model=list[LibraryDocumentOut], tags=["bibliothèque"], dependencies=[read_legal],
            summary="Documents officiels téléchargés : nature, source, empreinte, droits et statut")
def library_documents(type: str | None = Query(None, max_length=32), db: Session = Depends(get_session)):
    return reference_service.library_documents(db, type)


@router.get("/bibliotheque/documents/{code}/pages/{page}", response_model=LibraryPageOut, tags=["bibliothèque"],
            dependencies=[read_legal], summary="Texte d'une page (OCR signalé)")
def library_page(code: str, page: int, db: Session = Depends(get_session)):
    return reference_service.library_page(db, code, page)


@router.get("/bibliotheque/recherche", response_model=Page[LibraryHit], tags=["bibliothèque"], dependencies=[read_legal],
            summary="Recherche plein texte dans les documents de la bibliothèque, page par page")
def library_search(q: str = Query(..., max_length=200), document: str | None = None, pg: PageParams = Depends(),
                   db: Session = Depends(get_session)):
    items, total = reference_service.search_library(db, q, document, pg.offset, pg.size)
    return Page(items=items, total=total, page=pg.page, size=pg.size)


# ------------------------------------------------------------------ administration
# ---------------------------------------------------------------------------------------------- fiscalité
@router.get("/fiscalite/regles", tags=["fiscalité"], dependencies=[read_legal],
            summary="Règles fiscales datées (toutes, ou celles en vigueur à une date)")
def fiscal_rules(date_: date | None = Query(None, alias="date", description="AAAA-MM-JJ"),
                 db: Session = Depends(get_session)):
    return fiscal_service.list_rules(db, date_)


@router.get("/fiscalite/regles/{code}", tags=["fiscalité"], dependencies=[read_legal],
            summary="Règle fiscale, avec ses taux par ligne tarifaire et sa source")
def fiscal_rule(code: str, db: Session = Depends(get_session)):
    return fiscal_service.get_rule(db, code)


@router.get("/fiscalite/regimes", tags=["fiscalité"], dependencies=[read_legal],
            summary="Régimes douaniers (arrêté A/2020/517, annexe A)")
def customs_regimes(db: Session = Depends(get_session)):
    return fiscal_service.list_regimes(db)


@router.get("/fiscalite/codes-additionnels", tags=["fiscalité"], dependencies=[read_legal],
            summary="Codes additionnels (arrêté A/2020/517, annexe B)")
def additional_codes(db: Session = Depends(get_session)):
    return fiscal_service.list_additional_codes(db)


@router.get("/fiscalite/regimes-fiscaux", tags=["fiscalité"], dependencies=[read_legal],
            summary="Droits et taxes dus par régime et code additionnel (arrêté A/2020/517, annexe C)")
def regime_tax_sets(regime: str | None = Query(None, pattern=r"^\d{4}$"), db: Session = Depends(get_session)):
    return fiscal_service.list_regime_tax_sets(db, regime)


@router.get("/tarif/codes/{code}/regles", tags=["tarif"], dependencies=[read_legal],
            summary="Taux d'une ligne tarifaire selon les règles datées (tarif et notes circulaires)")
def tariff_code_rules(code: str, date_: date | None = Query(None, alias="date", description="AAAA-MM-JJ, aujourd'hui par défaut"),
                      db: Session = Depends(get_session)):
    from datetime import date as d
    return fiscal_service.dated_rates(db, code, date_ or d.today())


@router.post("/calculations", tags=["calculateur"], dependencies=[read_legal],
             summary="Estimer les droits et taxes (estimation, pas une liquidation officielle)")
def calculation(body: CalculationIn, user: User | None = Depends(require_permission("legal.read")),
                db: Session = Depends(get_session)):
    """Calcule l'estimation. Pour un utilisateur connecté, la simulation est enregistrée (identifiant renvoyé)."""
    entree = body.moteur()
    if user is not None and "favorites.manage" in user.permission_codes:
        res = fiscal_service.run_calculation(db, user.id, entree)
        db.commit()
        return res
    from app.fiscal_engine.moteur import calculer
    return calculer(entree, fiscal_service.ReferentielSQL(db))


@router.get("/calculations/{calc_id}", tags=["calculateur"], summary="Simulation enregistrée (propriétaire seulement)")
def calculation_get(calc_id: int, user: User = Depends(require_permission("favorites.manage")),
                    db: Session = Depends(get_session)):
    return fiscal_service.get_calculation(db, user.id, calc_id)


@router.post("/calculations/{calc_id}/recalcul", tags=["calculateur"],
             summary="Recalculer une simulation enregistrée avec les mêmes données (même date de déclaration)")
def calculation_recompute(calc_id: int, user: User = Depends(require_permission("favorites.manage")),
                          db: Session = Depends(get_session)):
    ancienne = fiscal_service.get_calculation(db, user.id, calc_id)
    res = fiscal_service.run_calculation(db, user.id, ancienne["entree"])
    db.commit()
    return dict(res, recalcul_de=calc_id)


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

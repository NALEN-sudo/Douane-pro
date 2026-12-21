"""Modèles SQLAlchemy. Importer ce paquet enregistre toutes les tables dans Base.metadata."""
from app.models.base import Base, Status, STATUS_LABELS  # noqa: F401
from app.models.users import Permission, Role, User, RefreshToken, LoginAttempt, role_permissions, user_roles  # noqa: F401
from app.models.legal import (  # noqa: F401
    SourceFile, SourcePage, LegalDocument, LegalNode, LegalArticle, LegalVersion, LegalReference,
)
from app.models.system import AuditLog, ImportJob, ValidationRecord, AppSetting  # noqa: F401
from app.models.tariff import (  # noqa: F401
    TariffVersion, HsSection, HsChapter, HsCode, TaxType, NationalTariff, GlossaryTerm,
)
from app.models.fiscal import (  # noqa: F401
    FiscalTax, FiscalRule, FiscalRuleRate, CustomsRegime, AdditionalCode, RegimeTaxSet, Calculation,
)

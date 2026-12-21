import uuid
from datetime import datetime

from pydantic import BaseModel, EmailStr, Field, field_validator

from app.core.config import get_settings


class RegisterIn(BaseModel):
    email: EmailStr
    full_name: str = Field(min_length=2, max_length=120)
    password: str = Field(max_length=256)

    @field_validator("password")
    @classmethod
    def strong(cls, v: str) -> str:
        n = get_settings().password_min_length
        if len(v) < n:
            raise ValueError(f"Le mot de passe doit contenir au moins {n} caractères")
        if v.lower() == v or v.upper() == v or not any(c.isdigit() for c in v):
            raise ValueError("Le mot de passe doit mêler majuscules, minuscules et chiffres")
        return v


class LoginIn(BaseModel):
    email: EmailStr
    password: str = Field(max_length=256)


class RefreshIn(BaseModel):
    refresh_token: str = Field(min_length=20, max_length=200)


class TokenOut(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int


class UserOut(BaseModel):
    id: uuid.UUID
    email: str
    full_name: str
    roles: list[str]
    permissions: list[str]
    mfa_enabled: bool
    created_at: datetime

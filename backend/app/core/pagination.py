"""Pagination commune : ?page=1&size=20 (taille plafonnée par la configuration)."""
from typing import Generic, TypeVar

from fastapi import Query
from pydantic import BaseModel

from app.core.config import get_settings

T = TypeVar("T")


class PageParams:
    def __init__(self, page: int = Query(1, ge=1, description="Numéro de page, à partir de 1"),
                 size: int = Query(20, ge=1, description="Éléments par page")):
        self.page = page
        self.size = min(size, get_settings().page_size_max)

    @property
    def offset(self) -> int:
        return (self.page - 1) * self.size


class Page(BaseModel, Generic[T]):
    items: list[T]
    total: int
    page: int
    size: int

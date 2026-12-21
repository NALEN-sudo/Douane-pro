"""Nomenclature et tarif (TEC SH 2022), dictionnaire, bibliothèque documentaire (texte par page).

Révision : 0003
Précédente : 0002
Date : 2026-12-21 00:56:39.019678
"""
from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision = '0003'
down_revision = '0002'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table('glossary',
    sa.Column('id', sa.Integer(), nullable=False),
    sa.Column('term', sa.String(length=160), nullable=False),
    sa.Column('definition', sa.Text(), nullable=False),
    sa.Column('document_code', sa.String(length=64), nullable=False),
    sa.Column('article_number', sa.String(length=16), nullable=True),
    sa.Column('item_number', sa.Integer(), nullable=True),
    sa.Column('pdf_page', sa.Integer(), nullable=True),
    sa.Column('status', sa.String(length=16), nullable=False),
    sa.Column('search_vector', postgresql.TSVECTOR(), sa.Computed("to_tsvector('fr_unaccent'::regconfig, term || ' ' || definition)", persisted=True), nullable=True),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("status IN ('brouillon','importe','a_verifier','valide','publie','abroge','archive')", name=op.f('ck_glossary_status')),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_glossary')),
    sa.UniqueConstraint('document_code', 'term', name=op.f('uq_glossary_document_code'))
    )
    op.create_index('ix_glossary_search', 'glossary', ['search_vector'], unique=False, postgresql_using='gin')
    op.create_table('tax_types',
    sa.Column('id', sa.Integer(), nullable=False),
    sa.Column('code', sa.String(length=8), nullable=False),
    sa.Column('label', sa.String(length=120), nullable=False),
    sa.Column('flow', sa.String(length=8), nullable=False),
    sa.Column('sort_order', sa.Integer(), nullable=False),
    sa.Column('sources', postgresql.JSONB(astext_type=sa.Text()), nullable=False),
    sa.Column('note', sa.Text(), nullable=True),
    sa.Column('status', sa.String(length=16), nullable=False),
    sa.CheckConstraint("flow IN ('entree','sortie')", name=op.f('ck_tax_types_flow')),
    sa.CheckConstraint("status IN ('brouillon','importe','a_verifier','valide','publie','abroge','archive')", name=op.f('ck_tax_types_status')),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_tax_types')),
    sa.UniqueConstraint('code', name=op.f('uq_tax_types_code'))
    )
    op.create_table('tariff_versions',
    sa.Column('id', sa.Integer(), nullable=False),
    sa.Column('code', sa.String(length=64), nullable=False),
    sa.Column('title', sa.String(length=255), nullable=False),
    sa.Column('hs_edition', sa.String(length=16), nullable=False),
    sa.Column('valid_from', sa.Date(), nullable=True),
    sa.Column('status', sa.String(length=16), nullable=False),
    sa.Column('source_file_id', sa.Integer(), nullable=True),
    sa.Column('notes', sa.Text(), nullable=True),
    sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
    sa.CheckConstraint("status IN ('brouillon','importe','a_verifier','valide','publie','abroge','archive')", name=op.f('ck_tariff_versions_status')),
    sa.ForeignKeyConstraint(['source_file_id'], ['source_files.id'], name=op.f('fk_tariff_versions_source_file_id_source_files')),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_tariff_versions')),
    sa.UniqueConstraint('code', name=op.f('uq_tariff_versions_code'))
    )
    op.create_table('hs_sections',
    sa.Column('id', sa.Integer(), nullable=False),
    sa.Column('tariff_version_id', sa.Integer(), nullable=False),
    sa.Column('number', sa.Integer(), nullable=False),
    sa.Column('roman', sa.String(length=8), nullable=False),
    sa.Column('title', sa.Text(), nullable=False),
    sa.Column('notes', sa.Text(), nullable=True),
    sa.Column('pdf_page', sa.Integer(), nullable=True),
    sa.ForeignKeyConstraint(['tariff_version_id'], ['tariff_versions.id'], name=op.f('fk_hs_sections_tariff_version_id_tariff_versions'), ondelete='CASCADE'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_hs_sections')),
    sa.UniqueConstraint('tariff_version_id', 'number', name=op.f('uq_hs_sections_tariff_version_id'))
    )
    op.create_index(op.f('ix_hs_sections_tariff_version_id'), 'hs_sections', ['tariff_version_id'], unique=False)
    op.create_table('hs_chapters',
    sa.Column('id', sa.Integer(), nullable=False),
    sa.Column('tariff_version_id', sa.Integer(), nullable=False),
    sa.Column('section_id', sa.Integer(), nullable=True),
    sa.Column('number', sa.Integer(), nullable=False),
    sa.Column('title', sa.Text(), nullable=False),
    sa.Column('notes', sa.Text(), nullable=True),
    sa.Column('pdf_page', sa.Integer(), nullable=True),
    sa.ForeignKeyConstraint(['section_id'], ['hs_sections.id'], name=op.f('fk_hs_chapters_section_id_hs_sections'), ondelete='CASCADE'),
    sa.ForeignKeyConstraint(['tariff_version_id'], ['tariff_versions.id'], name=op.f('fk_hs_chapters_tariff_version_id_tariff_versions'), ondelete='CASCADE'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_hs_chapters')),
    sa.UniqueConstraint('tariff_version_id', 'number', name=op.f('uq_hs_chapters_tariff_version_id'))
    )
    op.create_index(op.f('ix_hs_chapters_tariff_version_id'), 'hs_chapters', ['tariff_version_id'], unique=False)
    op.create_table('hs_codes',
    sa.Column('id', sa.Integer(), nullable=False),
    sa.Column('tariff_version_id', sa.Integer(), nullable=False),
    sa.Column('chapter_id', sa.Integer(), nullable=False),
    sa.Column('kind', sa.String(length=8), nullable=False),
    sa.Column('code', sa.String(length=16), nullable=False),
    sa.Column('code_digits', sa.String(length=10), nullable=False),
    sa.Column('position', sa.String(length=5), nullable=False),
    sa.Column('level', sa.Integer(), nullable=False),
    sa.Column('label', sa.Text(), nullable=False),
    sa.Column('parent_labels', postgresql.JSONB(astext_type=sa.Text()), nullable=False),
    sa.Column('position_label', sa.Text(), nullable=True),
    sa.Column('unit', sa.String(length=16), nullable=True),
    sa.Column('category', sa.String(length=4), nullable=True),
    sa.Column('pdf_page', sa.Integer(), nullable=True),
    sa.Column('status', sa.String(length=16), nullable=False),
    sa.Column('search_text', sa.Text(), nullable=False),
    sa.Column('search_vector', postgresql.TSVECTOR(), sa.Computed("to_tsvector('fr_unaccent'::regconfig, search_text)", persisted=True), nullable=True),
    sa.CheckConstraint("kind IN ('position','ligne')", name=op.f('ck_hs_codes_kind')),
    sa.CheckConstraint("status IN ('brouillon','importe','a_verifier','valide','publie','abroge','archive')", name=op.f('ck_hs_codes_status')),
    sa.ForeignKeyConstraint(['chapter_id'], ['hs_chapters.id'], name=op.f('fk_hs_codes_chapter_id_hs_chapters'), ondelete='CASCADE'),
    sa.ForeignKeyConstraint(['tariff_version_id'], ['tariff_versions.id'], name=op.f('fk_hs_codes_tariff_version_id_tariff_versions'), ondelete='CASCADE'),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_hs_codes')),
    sa.UniqueConstraint('tariff_version_id', 'code', name=op.f('uq_hs_codes_tariff_version_id'))
    )
    op.create_index(op.f('ix_hs_codes_chapter_id'), 'hs_codes', ['chapter_id'], unique=False)
    op.create_index(op.f('ix_hs_codes_code_digits'), 'hs_codes', ['code_digits'], unique=False)
    op.create_index('ix_hs_codes_search', 'hs_codes', ['search_vector'], unique=False, postgresql_using='gin')
    op.create_index(op.f('ix_hs_codes_tariff_version_id'), 'hs_codes', ['tariff_version_id'], unique=False)
    op.create_table('national_tariffs',
    sa.Column('id', sa.Integer(), nullable=False),
    sa.Column('hs_code_id', sa.Integer(), nullable=False),
    sa.Column('tax_type_id', sa.Integer(), nullable=False),
    sa.Column('sort_order', sa.Integer(), nullable=False),
    sa.Column('printed_value', sa.String(length=16), nullable=False),
    sa.Column('rate_percent', sa.Numeric(precision=9, scale=4), nullable=True),
    sa.Column('exempt', sa.Boolean(), nullable=False),
    sa.Column('status', sa.String(length=16), nullable=False),
    sa.Column('note', sa.Text(), nullable=True),
    sa.CheckConstraint("status IN ('brouillon','importe','a_verifier','valide','publie','abroge','archive')", name=op.f('ck_national_tariffs_status')),
    sa.CheckConstraint('rate_percent IS NULL OR (rate_percent >= 0 AND rate_percent <= 1000)', name=op.f('ck_national_tariffs_taux')),
    sa.ForeignKeyConstraint(['hs_code_id'], ['hs_codes.id'], name=op.f('fk_national_tariffs_hs_code_id_hs_codes'), ondelete='CASCADE'),
    sa.ForeignKeyConstraint(['tax_type_id'], ['tax_types.id'], name=op.f('fk_national_tariffs_tax_type_id_tax_types')),
    sa.PrimaryKeyConstraint('id', name=op.f('pk_national_tariffs')),
    sa.UniqueConstraint('hs_code_id', 'tax_type_id', name=op.f('uq_national_tariffs_hs_code_id'))
    )
    op.create_index(op.f('ix_national_tariffs_hs_code_id'), 'national_tariffs', ['hs_code_id'], unique=False)
    op.create_index(op.f('ix_national_tariffs_tax_type_id'), 'national_tariffs', ['tax_type_id'], unique=False)
    op.add_column('legal_documents', sa.Column('rights', sa.String(length=32), server_default='texte_officiel', nullable=False))
    op.add_column('legal_documents', sa.Column('source_url', sa.Text(), nullable=True))
    op.add_column('legal_documents', sa.Column('category', sa.String(length=16), server_default='texte', nullable=False))
    op.create_check_constraint(op.f('ck_legal_documents_rights'), 'legal_documents',
                               "rights IN ('texte_officiel','texte_juridique_international','reference_seulement')")
    op.create_check_constraint(op.f('ck_legal_documents_category'), 'legal_documents', "category IN ('texte','bibliotheque')")
    op.add_column('source_pages', sa.Column('text', sa.Text(), nullable=True))
    op.add_column('source_pages', sa.Column('ocr_confidence', sa.Numeric(precision=5, scale=1), nullable=True))
    op.add_column('source_pages', sa.Column('search_vector', postgresql.TSVECTOR(), sa.Computed("to_tsvector('fr_unaccent'::regconfig, coalesce(text, ''))", persisted=True), nullable=True))
    op.create_index('ix_source_pages_search', 'source_pages', ['search_vector'], unique=False, postgresql_using='gin')


def downgrade() -> None:
    op.drop_index('ix_source_pages_search', table_name='source_pages', postgresql_using='gin')
    op.drop_column('source_pages', 'search_vector')
    op.drop_column('source_pages', 'ocr_confidence')
    op.drop_column('source_pages', 'text')
    op.drop_constraint(op.f('ck_legal_documents_category'), 'legal_documents', type_='check')
    op.drop_constraint(op.f('ck_legal_documents_rights'), 'legal_documents', type_='check')
    op.drop_column('legal_documents', 'category')
    op.drop_column('legal_documents', 'source_url')
    op.drop_column('legal_documents', 'rights')
    op.drop_index(op.f('ix_national_tariffs_tax_type_id'), table_name='national_tariffs')
    op.drop_index(op.f('ix_national_tariffs_hs_code_id'), table_name='national_tariffs')
    op.drop_table('national_tariffs')
    op.drop_index(op.f('ix_hs_codes_tariff_version_id'), table_name='hs_codes')
    op.drop_index('ix_hs_codes_search', table_name='hs_codes', postgresql_using='gin')
    op.drop_index(op.f('ix_hs_codes_code_digits'), table_name='hs_codes')
    op.drop_index(op.f('ix_hs_codes_chapter_id'), table_name='hs_codes')
    op.drop_table('hs_codes')
    op.drop_index(op.f('ix_hs_chapters_tariff_version_id'), table_name='hs_chapters')
    op.drop_table('hs_chapters')
    op.drop_index(op.f('ix_hs_sections_tariff_version_id'), table_name='hs_sections')
    op.drop_table('hs_sections')
    op.drop_table('tariff_versions')
    op.drop_table('tax_types')
    op.drop_index('ix_glossary_search', table_name='glossary', postgresql_using='gin')
    op.drop_table('glossary')

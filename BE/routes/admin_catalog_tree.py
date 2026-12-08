"""Struttura del catalogo (pulsante «Struttura Drive» in Materiali e storage)."""
from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from core.database import get_db
from core.security import get_admin_user
from models.user import User
from services.catalog_tree import create_folder, delete_empty_folder, move_folder, rename_folder, tree

router = APIRouter(prefix='/admin/material-storage/structure', tags=['admin-catalog-tree'])


class FolderRequest(BaseModel):
    subject_id: int = Field(gt=0)
    path_segments: list[str] = Field(min_length=1, max_length=8)


class RenameRequest(FolderRequest):
    name: str = Field(min_length=1, max_length=80)


class MoveRequest(FolderRequest):
    destination_subject_id: int = Field(gt=0)
    destination_path: list[str] = Field(default_factory=list, max_length=8)


def _run(db: Session, fn, *args):
    try:
        return fn(*args)
    except ValueError as exc:
        db.rollback()
        raise HTTPException(400, str(exc)) from exc


@router.get('/tree')
def structure_tree(current_user: User = Depends(get_admin_user), db: Session = Depends(get_db)):
    return tree(db)


@router.post('/folders')
def structure_create_folder(request: FolderRequest, current_user: User = Depends(get_admin_user),
                            db: Session = Depends(get_db)):
    return _run(db, create_folder, db, current_user, request.subject_id, request.path_segments)


@router.post('/folders/rename')
def structure_rename_folder(request: RenameRequest, current_user: User = Depends(get_admin_user),
                            db: Session = Depends(get_db)):
    return _run(db, rename_folder, db, current_user, request.subject_id, request.path_segments, request.name)


@router.post('/folders/move')
def structure_move_folder(request: MoveRequest, current_user: User = Depends(get_admin_user),
                          db: Session = Depends(get_db)):
    return _run(db, move_folder, db, current_user, request.subject_id, request.path_segments,
                request.destination_subject_id, request.destination_path)


@router.post('/folders/delete-empty')
def structure_delete_empty_folder(request: FolderRequest, current_user: User = Depends(get_admin_user),
                                  db: Session = Depends(get_db)):
    return _run(db, delete_empty_folder, db, request.subject_id, request.path_segments)


class ImportRequest(BaseModel):
    file_id: str = Field(min_length=8, max_length=128, pattern=r'^[A-Za-z0-9_-]+$')
    subject_id: int = Field(gt=0)
    path_segments: list[str] = Field(default_factory=list, max_length=8)


@router.post('/import')
async def structure_import(request: ImportRequest, current_user: User = Depends(get_admin_user),
                           db: Session = Depends(get_db)):
    """Mette un file già su Drive nella materia e nella cartella scelte, subito visibile.
    Non scarica il file: dimensione e impronta vengono da Drive."""
    import hashlib
    import json
    from datetime import datetime, timezone

    from models.public_material import PublicMaterial
    from models.subject import Subject
    from services.catalog_tree import clean_path
    from services.drive_material_catalog import FOLDER_MIME, verify_under_root
    from services.drive_material_storage import _access_token, _session

    subject = db.query(Subject).filter(Subject.id == request.subject_id, Subject.is_active.is_(True)).first()
    if subject is None:
        raise HTTPException(404, 'Materia non trovata.')
    try:
        path = clean_path(request.path_segments, allow_empty=True)
    except ValueError as exc:
        raise HTTPException(400, str(exc)) from exc
    if db.query(PublicMaterial.id).filter(PublicMaterial.drive_file_id == request.file_id,
                                          PublicMaterial.status != 'removed').first():
        raise HTTPException(409, 'File già presente nel catalogo.')
    async with await _session() as client:
        headers = {'Authorization': f'Bearer {await _access_token(client)}'}
        entry = await verify_under_root(client, headers, request.file_id)
        mime = entry.get('mimeType') or 'application/octet-stream'
        if mime == FOLDER_MIME:
            raise HTTPException(400, 'Scegli un file, non una cartella.')
        if mime.startswith('application/vnd.google-apps.'):
            raise HTTPException(400, 'Documento Google: esportalo come file prima di importarlo.')
        digest = (entry.get('appProperties') or {}).get('sha256')
        if not digest:
            try:
                meta = await client.get(f'https://www.googleapis.com/drive/v3/files/{request.file_id}', headers=headers,
                                        params={'fields': 'sha256Checksum', 'supportsAllDrives': 'true'})
                meta.raise_for_status()
                digest = meta.json().get('sha256Checksum')
            except Exception:
                digest = None
    digest = (digest or hashlib.sha256(f"drive:{request.file_id}".encode()).hexdigest()).lower()[:64]
    name = str(entry.get('name') or 'materiale')[:255]
    now = datetime.now(timezone.utc)
    row = PublicMaterial(subject_id=subject.id, uploaded_by=None,
        university=subject.university, university_code=subject.university_code or '',
        department=subject.department, department_code=subject.department_code or '',
        course=subject.course, course_code=subject.course_code or '',
        title=name[:250], original_name=name,
        stored_name=f'drive-import/{request.file_id}', file_path=f'drive://{request.file_id}',
        catalog_path_json=json.dumps(path, ensure_ascii=False),
        mime_type=mime, size=int(entry.get('size') or 0),
        file_hash=digest, drive_file_id=request.file_id, drive_copied_at=now,
        audience_type='public', audience_id=None,
        status='published', is_visible=True, visibility_state='visible',
        approved_by=current_user.id, approved_at=now, contributor_mode='anonymous')
    db.add(row)
    try:
        db.commit()
        db.refresh(row)
    except Exception:
        db.rollback()
        raise HTTPException(409, 'File non registrato: forse è già nel catalogo.')
    return {'id': row.id, 'name': name, 'path': path}

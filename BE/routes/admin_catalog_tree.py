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

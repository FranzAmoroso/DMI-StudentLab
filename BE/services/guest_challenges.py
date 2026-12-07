"""Sfide degli ospiti: chi non ha un account sceglie un nickname e sfida un utente (dalla lista o a caso).

- L'ospite gioca subito 12 domande, senza soluzioni sul dispositivo; alla consegna il server corregge.
- L'utente sfidato trova la sfida in «Le mie sfide → Ospiti»: Accetta (stesse 12 domande, in un tentativo
  «simulation» suo: prende i punti normali del quiz, services/game_pending.py) oppure Rifiuta.
- L'ospite non prende punti e non ha account: la sfida è legata a un codice segreto salvato solo sul suo
  dispositivo (qui c'è solo l'hash). Dura 48 ore; se l'utente non gioca si vede solo il risultato dell'ospite,
  senza vittoria né sconfitta.
- Limiti: sfide per rete (indirizzo, salvato come hash), sfide in attesa per utente, ospiti dalla stessa rete
  verso lo stesso utente. Si rispettano «Ricevi sfide», la visibilità nella community e gli utenti disattivati.
"""
from __future__ import annotations

import hashlib
import random
import re
import secrets
from datetime import datetime, timedelta, timezone

from sqlalchemy import func

from models.game_guest import GameGuestChallenge
from models.quiz_attempt import QuizAttempt
from models.user import User
from services import challenge_modes as cm
from services import game_challenges as gc
from services.answer_guard import public_question

QUESTIONS = cm.QUESTIONS
HOURS = 48
PLAY_HOURS = 6                      # l'ospite deve consegnare entro 6 ore, poi la sfida scade
MAX_PER_NETWORK_HOUR = 10
MAX_PENDING_PER_OPPONENT = 5
MAX_SAME_NETWORK_OPPONENT_DAY = 3
NICK = re.compile(r"^[0-9A-Za-zÀ-ÖØ-öø-ÿ _.\-']{2,24}$")


def now_utc() -> datetime:
    return datetime.now(timezone.utc)


def _aware(value: datetime | None) -> datetime | None:
    if value is not None and value.tzinfo is None:
        return value.replace(tzinfo=timezone.utc)
    return value


def hash_token(token: str) -> str:
    return hashlib.sha256((token or '').encode()).hexdigest()


def hash_ip(ip: str) -> str:
    return hashlib.sha256(('ospite:' + (ip or 'sconosciuto')).encode()).hexdigest()[:40]


def clean_nickname(raw: str | None) -> str:
    value = ' '.join(str(raw or '').split())
    if not NICK.match(value):
        raise ValueError('Il nickname deve avere da 2 a 24 caratteri: lettere, numeri, spazi, punto o trattino.')
    return value


def short_name(user: User | None) -> str:
    """Agli ospiti si mostra nome e iniziale del cognome, non il nome completo."""
    if user is None:
        return 'Utente'
    first = (user.first_name or '').strip()
    last = (user.last_name or '').strip()
    return (f'{first} {last[:1]}.' if last else first).strip() or 'Utente'


# ---------------------------------------------------------------- creazione (ospite)

def _questions_for(db, config: dict) -> tuple[list[dict], str]:
    if config['mode'] == 'casuale':
        if config['scope'] != 'cultura':
            raise ValueError('Da ospite la sfida casuale è con Cultura generale: per l\'università scegli la materia.')
        return cm.draw_casual(db, None, 'cultura'), 'cultura'
    return cm.draw_selected(db, config['selections']), config['scope']


def create(db, nickname: str, opponent_id: int, config: dict, ip: str) -> tuple[GameGuestChallenge, str]:
    nickname = clean_nickname(nickname)
    config = cm.normalize(config)
    config['pick'] = 'stesse' if config['mode'] == 'casuale' else config.get('pick')
    ip_hash = hash_ip(ip)
    hour_ago, day_ago = now_utc() - timedelta(hours=1), now_utc() - timedelta(days=1)
    recent = db.query(func.count(GameGuestChallenge.id)).filter(GameGuestChallenge.ip_hash == ip_hash,
                                                                GameGuestChallenge.created_at >= hour_ago).scalar() or 0
    if recent >= MAX_PER_NETWORK_HOUR:
        raise PermissionError('Troppe sfide da questa rete: riprova tra un\'ora o accedi.')
    opponent = db.query(User).filter(User.id == opponent_id, User.is_active.is_(True),
                                      User.email_verified_at.isnot(None)).first()
    if opponent is None:
        raise ValueError('L\'utente non è disponibile.')
    if not gc.accepts_challenges(db, opponent.id):
        raise PermissionError('Questo utente non riceve sfide.')
    pending = db.query(func.count(GameGuestChallenge.id)).filter(
        GameGuestChallenge.opponent_id == opponent.id,
        GameGuestChallenge.status.in_(('playing', 'pending'))).scalar() or 0
    if pending >= MAX_PENDING_PER_OPPONENT:
        raise PermissionError('Questo utente ha già molte sfide da giocare: riprova più tardi.')
    same = db.query(func.count(GameGuestChallenge.id)).filter(
        GameGuestChallenge.opponent_id == opponent.id, GameGuestChallenge.ip_hash == ip_hash,
        GameGuestChallenge.created_at >= day_ago).scalar() or 0
    if same >= MAX_SAME_NETWORK_OPPONENT_DAY:
        raise PermissionError('Hai già sfidato questo utente 3 volte oggi: riprova domani.')
    questions, scope = _questions_for(db, config)
    if not questions:
        raise ValueError('Non ci sono domande disponibili per questa sfida.')
    weights = [float(q.get('challenge_weight') or 1) for q in questions]
    token = secrets.token_urlsafe(24)
    row = GameGuestChallenge(nickname=nickname, token_hash=hash_token(token), ip_hash=ip_hash,
                             opponent_id=opponent.id, config={**config, 'scope': scope},
                             questions_snapshot=questions, status='playing',
                             weight=round(sum(weights) / len(weights), 2),
                             expires_at=now_utc() + timedelta(hours=PLAY_HOURS))
    db.add(row)
    db.commit()
    db.refresh(row)
    return row, token


def public_questions(row: GameGuestChallenge) -> list[dict]:
    return [public_question({k: v for k, v in q.items() if k not in ('challenge_weight', 'challenge_source')})
            for q in row.questions_snapshot or [] if isinstance(q, dict)]


def by_token(db, challenge_id: int, token: str | None) -> GameGuestChallenge:
    row = db.get(GameGuestChallenge, challenge_id)
    if row is None or not token or not secrets.compare_digest(row.token_hash, hash_token(token)):
        raise LookupError('Sfida non trovata.')
    return row


def complete(db, row: GameGuestChallenge, answers: dict[str, str | None]) -> GameGuestChallenge:
    refresh(db, row)
    if row.status != 'playing':
        raise ValueError('Questa sfida è già stata consegnata o è scaduta.')
    ids = [str(q.get('id_question')) for q in row.questions_snapshot or []]
    chosen = {qid: (str(answers.get(qid)) if answers.get(qid) is not None else None) for qid in ids}
    correct = sum(1 for q in row.questions_snapshot or []
                  if chosen.get(str(q.get('id_question'))) is not None
                  and chosen[str(q.get('id_question'))] == str(q.get('id_correct')))
    now = now_utc()
    row.guest_answers = chosen
    row.guest_correct = correct
    row.guest_elapsed_seconds = max(0, int((now - _aware(row.created_at)).total_seconds()))
    row.guest_completed_at = now
    row.status = 'pending'
    row.expires_at = now + timedelta(hours=HOURS)
    gc._notify(db, row.opponent_id, 'Sfida da un ospite',
               f'{row.nickname} (ospite) ti ha sfidato: hai 48 ore per giocare. La trovi in Le mie sfide.', None)
    db.commit()
    return row


# ---------------------------------------------------------------- stato

def refresh(db, row: GameGuestChallenge) -> GameGuestChallenge:
    """Chiude la sfida quando l'utente ha consegnato, o la fa scadere."""
    changed = False
    if row.opponent_attempt_id and row.status in ('accepted', 'pending'):
        attempt = db.get(QuizAttempt, row.opponent_attempt_id)
        if attempt is not None and attempt.status == 'completed':
            row.opponent_correct = int(attempt.correct_count or 0)
            row.opponent_elapsed_seconds = int(attempt.elapsed_seconds or 0)
            row.winner = winner(row.guest_correct or 0, row.guest_elapsed_seconds,
                                row.opponent_correct, row.opponent_elapsed_seconds)
            row.status = 'completed'
            row.completed_at = now_utc()
            changed = True
    if row.status in ('playing', 'pending', 'accepted') and now_utc() > _aware(row.expires_at):
        row.status = 'expired'
        row.completed_at = now_utc()
        changed = True
    if changed:
        db.commit()
    return row


def winner(guest_correct: int, guest_seconds: int | None, opponent_correct: int, opponent_seconds: int | None) -> str:
    if guest_correct != opponent_correct:
        return 'guest' if guest_correct > opponent_correct else 'opponent'
    if guest_seconds is None or opponent_seconds is None or guest_seconds == opponent_seconds:
        return 'pari'
    return 'guest' if guest_seconds < opponent_seconds else 'opponent'


def review(row: GameGuestChallenge) -> list[dict]:
    """Le domande dell'ospite con la sua risposta, la giusta e le spiegazioni (solo dopo la consegna)."""
    answers = row.guest_answers or {}
    items = []
    for q in row.questions_snapshot or []:
        qid = str(q.get('id_question'))
        options = q.get('option') or []
        mine = answers.get(qid)
        text_of = {str(o.get('id')): o.get('text') for o in options if isinstance(o, dict)}
        explanations = q.get('question_response_explanation') or {}
        items.append({
            'question_id': qid, 'text': q.get('text'), 'argument': (q.get('metadata') or {}).get('argoment'),
            'selected_option_id': mine, 'selected_option_text': text_of.get(str(mine)) if mine else None,
            'correct_option_id': str(q.get('id_correct')), 'correct_option_text': text_of.get(str(q.get('id_correct'))),
            'is_correct': mine is not None and str(mine) == str(q.get('id_correct')),
            'formal_explanation': q.get('formal_explanation'), 'informal_explanation': q.get('informal_explanation'),
            'correct_answer_explanation': explanations.get(str(q.get('id_correct')))
            if isinstance(explanations, dict) else None,
        })
    return items


def guest_view(db, row: GameGuestChallenge) -> dict:
    refresh(db, row)
    opponent = db.get(User, row.opponent_id)
    done = row.guest_completed_at is not None
    return {
        'id': row.id, 'nickname': row.nickname, 'status': row.status, 'opponent': short_name(opponent),
        'config': row.config, 'questions': QUESTIONS if not row.questions_snapshot else len(row.questions_snapshot),
        'guest_correct': row.guest_correct, 'guest_elapsed_seconds': row.guest_elapsed_seconds,
        'opponent_correct': row.opponent_correct if row.status == 'completed' else None,
        'opponent_elapsed_seconds': row.opponent_elapsed_seconds if row.status == 'completed' else None,
        'result': _result_for('guest', row.winner) if row.status == 'completed' else None,
        'expires_at': _aware(row.expires_at).isoformat() if row.expires_at else None,
        'review': review(row) if done else [],
        'play_questions': public_questions(row) if row.status == 'playing' else [],
    }


def _result_for(side: str, win: str | None) -> str | None:
    if win is None:
        return None
    if win == 'pari':
        return 'draw'
    return 'win' if win == side else 'loss'


# ---------------------------------------------------------------- utente sfidato

def received(db, user: User) -> list[dict]:
    since = now_utc() - timedelta(days=30)
    rows = (db.query(GameGuestChallenge)
            .filter(GameGuestChallenge.opponent_id == user.id, GameGuestChallenge.status != 'playing',
                    GameGuestChallenge.created_at >= since)
            .order_by(GameGuestChallenge.created_at.desc()).limit(50).all())
    return [user_view(db, row) for row in rows]


def user_view(db, row: GameGuestChallenge) -> dict:
    refresh(db, row)
    attempt = db.get(QuizAttempt, row.opponent_attempt_id) if row.opponent_attempt_id else None
    return {
        'id': row.id, 'nickname': row.nickname, 'status': row.status, 'config': row.config,
        'to_play': row.status == 'pending' or (row.status == 'accepted' and attempt is not None
                                                and attempt.status == 'in_progress'),
        'guest_correct': row.guest_correct, 'guest_elapsed_seconds': row.guest_elapsed_seconds,
        'opponent_correct': row.opponent_correct, 'opponent_elapsed_seconds': row.opponent_elapsed_seconds,
        'result': _result_for('opponent', row.winner) if row.status == 'completed' else None,
        'opponent_attempt_id': row.opponent_attempt_id,
        'expires_at': _aware(row.expires_at).isoformat() if row.expires_at else None,
        'created_at': _aware(row.created_at).isoformat() if row.created_at else None,
    }


def own(db, challenge_id: int, user: User) -> GameGuestChallenge:
    row = db.get(GameGuestChallenge, challenge_id)
    if row is None or row.opponent_id != user.id:
        raise LookupError('Sfida non trovata.')
    return row


def accept(db, row: GameGuestChallenge, user: User) -> dict:
    refresh(db, row)
    from services.quiz_attempt_service import _public_attempt
    if row.status == 'accepted' and row.opponent_attempt_id:
        attempt = db.get(QuizAttempt, row.opponent_attempt_id)
        if attempt is not None and attempt.status == 'in_progress':
            return _public_attempt(attempt)
    if row.status != 'pending':
        raise ValueError('Questa sfida non è da giocare.')
    questions = cm.draw_same(row.questions_snapshot)
    _, attempt = gc._attempt_with(db, user, questions, (row.config or {}).get('scope', 'cultura'))
    row.opponent_attempt_id = attempt['attempt_id']
    row.status = 'accepted'
    db.commit()
    return attempt


def decline(db, row: GameGuestChallenge) -> None:
    refresh(db, row)
    if row.status != 'pending':
        raise ValueError('Questa sfida non si può più rifiutare.')
    row.status = 'declined'
    row.completed_at = now_utc()
    db.commit()


# ---------------------------------------------------------------- giocatori per gli ospiti

def players(db, query: str = '', limit: int = 40) -> list[dict]:
    """Chi riceve sfide ed è visibile nella community; agli ospiti solo nome e iniziale del cognome."""
    from models.game import GamePlayerSettings
    from services.community_visibility import visibility_condition
    from services.game_classes import class_info
    refused = db.query(GamePlayerSettings.user_id).filter(GamePlayerSettings.accept_challenges.is_(False))
    q = (db.query(User, GamePlayerSettings.rank_level)
         .outerjoin(GamePlayerSettings, GamePlayerSettings.user_id == User.id)
         .filter(User.is_active.is_(True), User.email_verified_at.isnot(None), visibility_condition(db),
                 ~User.id.in_(refused)))
    text = ' '.join((query or '').split())
    if len(text) >= 2:
        like = f'%{text}%'
        q = q.filter((User.first_name.ilike(like)) | (User.last_name.ilike(like)))
    rows = q.order_by(GamePlayerSettings.rank_level.asc().nulls_first(), User.id.desc()).limit(limit).all()
    return [{'id': u.id, 'name': short_name(u),
             'role': 'teacher' if (getattr(u, 'role', '') or '') == 'teacher' else 'student',
             'class_name': class_info(int(level or 0)).get('name'), 'class_level': int(level or 0)}
            for u, level in rows]


def random_player(db) -> dict:
    items = players(db, '', 200)
    if not items:
        raise ValueError('Non ci sono avversari disponibili in questo momento.')
    return random.choice(items)

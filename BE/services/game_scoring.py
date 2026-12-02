"""Punteggio delle Esercitazioni (e, più avanti, delle sfide).

Regole (modificabili qui):
- peso della materia = CFU ÷ 6 (6 CFU = ×1, 9 = ×1,5, 12 = ×2); senza CFU vale ×1;
- ogni domanda a risposta multipla corretta vale POINTS_PER_CORRECT × peso;
- bonus velocità fino a +MAX_SPEED_BONUS: pieno se in media rispondi entro un terzo del tempo
  per domanda, zero se usi tutto il tempo; il tempo è quello misurato dal server;
- valgono solo i quiz con correzione alla consegna (modalità «Quiz»): in «Esercitati» la risposta
  giusta si vede subito, quindi non darebbe un punteggio onesto;
- una stessa domanda dà punti una sola volta al giorno per persona.
Sfide (tabelle già pronte, si attivano con CHALLENGES_ENABLED): vittoria +WIN_BONUS × peso,
mancata risposta entro CHALLENGE_HOURS ore -NO_SHOW_PENALTY × peso, in diretta tutto ×LIVE_MULTIPLIER.
"""
import logging
from datetime import timedelta

from sqlalchemy import func

from models.game import GameBadge, GameQuestionAward, GameScore
from models.quiz_attempt import QuizAttempt, QuizAttemptAnswer
from models.subject import Subject
from models.user_engagement import UserEngagement, UserPointEvent
from services.user_engagement import today_rome

log = logging.getLogger(__name__)

CHALLENGES_ENABLED = False
POINTS_PER_CORRECT = 10
MAX_SPEED_BONUS = 0.5
DEFAULT_SECONDS_PER_QUESTION = 30
CFU_UNIT = 6
WIN_BONUS = 15
NO_SHOW_PENALTY = 10
LIVE_MULTIPLIER = 2
CHALLENGE_HOURS = 48
FRIENDSHIP_LEVELS = (1, 5, 25, 100)
SCORED_MODES = ('simulation',)


def weight_for(cfu: int | None) -> float:
    if not cfu or cfu <= 0:
        return 1.0
    return round(max(0.5, min(3.0, cfu / CFU_UNIT)), 2)


def speed_fraction(average_seconds: float | None, seconds_per_question: float) -> float:
    """1 se in media rispondi entro un terzo del tempo, 0 se usi tutto il tempo, lineare in mezzo."""
    if average_seconds is None or seconds_per_question <= 0:
        return 0.0
    fast = seconds_per_question / 3
    if average_seconds <= fast:
        return 1.0
    if average_seconds >= seconds_per_question:
        return 0.0
    return round((seconds_per_question - average_seconds) / (seconds_per_question - fast), 3)


def points_for(correct: int, weight: float, speed: float) -> tuple[int, int]:
    """(punti base, bonus velocità)."""
    base = round(correct * POINTS_PER_CORRECT * weight)
    return base, round(base * MAX_SPEED_BONUS * max(0.0, min(1.0, speed)))


def level_for(count: int, levels: tuple[int, ...] = FRIENDSHIP_LEVELS) -> int:
    return sum(1 for threshold in levels if count >= threshold)


def question_key(attempt: QuizAttempt, question_id: str) -> str:
    return '/'.join(str(v or '').strip().lower() for v in
                    (attempt.department, attempt.course, attempt.subject, question_id))[:400]


def subject_cfu(db, department: str, course: str, subject: str) -> int | None:
    names = {subject.strip().lower(), subject.strip().lower().replace('_', ' ')}
    row = (db.query(Subject.cfu)
           .filter(func.lower(Subject.department_code) == department.strip().lower(),
                   func.lower(Subject.course_code) == course.strip().lower(),
                   func.lower(Subject.name).in_(names))
           .first())
    return row[0] if row else None


def _add_points(db, user_id: int, points: int, kind: str, day, note: str | None) -> None:
    """Somma i punti al totale che c'è già (accessi giornalieri + esercitazioni + sfide)."""
    if points == 0:
        return
    row = db.get(UserEngagement, user_id)
    if row is None:
        row = UserEngagement(user_id=user_id, points=0)
        db.add(row)
        db.flush()
    row.points = (row.points or 0) + points
    db.add(UserPointEvent(user_id=user_id, kind=kind, points=points, day=day, note=(note or '')[:200] or None))


def score_data(row: GameScore | None) -> dict | None:
    if row is None:
        return None
    return {'total': row.total, 'base': row.base_points, 'speed_bonus': row.speed_bonus,
            'win_bonus': row.win_bonus, 'multiplier': row.multiplier, 'correct': row.correct,
            'scored_questions': row.scored_questions, 'weight': row.weight, 'cfu': row.cfu}


def award_practice(db, attempt: QuizAttempt) -> dict | None:
    """Punti di un quiz consegnato (modalità «Quiz»). Sicuro da chiamare più volte: assegna una volta sola."""
    if attempt is None or attempt.status != 'completed' or attempt.execution_mode not in SCORED_MODES:
        return None
    existing = (db.query(GameScore).filter(GameScore.user_id == attempt.user_id,
                                           GameScore.attempt_id == attempt.id,
                                           GameScore.source == 'practice').first())
    if existing is not None:
        return score_data(existing)
    answers = (db.query(QuizAttemptAnswer)
               .filter(QuizAttemptAnswer.attempt_id == attempt.id,
                       QuizAttemptAnswer.question_type == 'multiple_choice').all())
    if not answers:
        return None
    day = today_rome()
    keys = {a.question_id: question_key(attempt, a.question_id) for a in answers if a.is_correct}
    already = set()
    if keys:
        already = {r[0] for r in db.query(GameQuestionAward.question_key)
                   .filter(GameQuestionAward.user_id == attempt.user_id, GameQuestionAward.day == day,
                           GameQuestionAward.question_key.in_(list(keys.values())))}
    new_keys = [k for k in dict.fromkeys(keys.values()) if k not in already]

    cfu = subject_cfu(db, attempt.department, attempt.course, attempt.subject)
    weight = weight_for(cfu)
    count = max(1, attempt.question_count or len(answers))
    per_question = (attempt.time_limit_seconds / count) if attempt.time_limit_seconds else DEFAULT_SECONDS_PER_QUESTION
    average = (attempt.elapsed_seconds / count) if attempt.elapsed_seconds is not None else None
    base, bonus = points_for(len(new_keys), weight, speed_fraction(average, per_question))

    row = GameScore(user_id=attempt.user_id, source='practice', attempt_id=attempt.id, subject=attempt.subject,
                    cfu=cfu, weight=weight, correct=len(keys), scored_questions=len(new_keys),
                    base_points=base, speed_bonus=bonus, multiplier=1, total=base + bonus)
    db.add(row)
    for key in new_keys:
        db.add(GameQuestionAward(user_id=attempt.user_id, question_key=key, day=day))
    _add_points(db, attempt.user_id, row.total, 'practice', day, attempt.subject)
    _bump_badge(db, attempt.user_id, 'correct', len(new_keys), (100, 500, 1000, 5000))
    db.commit()
    log.info('Punteggio: utente %s +%s (quiz %s, peso %s)', attempt.user_id, row.total, attempt.id, weight)
    return score_data(row)


def _bump_badge(db, user_id: int, code: str, amount: int, levels: tuple[int, ...],
                partner_id: int | None = None) -> None:
    if amount <= 0:
        return
    badge = (db.query(GameBadge).filter(GameBadge.user_id == user_id, GameBadge.code == code,
                                        GameBadge.partner_user_id.is_(None) if partner_id is None
                                        else GameBadge.partner_user_id == partner_id).first())
    if badge is None:
        badge = GameBadge(user_id=user_id, code=code, partner_user_id=partner_id, count=0, level=0)
        db.add(badge)
    badge.count = (badge.count or 0) + amount
    badge.level = level_for(badge.count, levels)
    badge.updated_at = func.now()


def player_summary(db, user_id: int) -> dict:
    row = db.get(UserEngagement, user_id)
    points = (row.points if row else 0) or 0
    better = db.query(func.count(UserEngagement.user_id)).filter(UserEngagement.points > points).scalar() or 0
    since = today_rome() - timedelta(days=7)
    week = (db.query(func.coalesce(func.sum(UserPointEvent.points), 0))
            .filter(UserPointEvent.user_id == user_id, UserPointEvent.day > since).scalar() or 0)
    badges = (db.query(GameBadge).filter(GameBadge.user_id == user_id, GameBadge.level > 0)
              .order_by(GameBadge.updated_at.desc()).all())
    return {
        'points': points, 'rank': better + 1, 'week_points': int(week),
        'streak': (row.current_streak if row else 0) or 0,
        'badges': [{'code': b.code, 'level': b.level, 'count': b.count, 'partner_user_id': b.partner_user_id}
                   for b in badges],
        'challenges_enabled': CHALLENGES_ENABLED,
    }

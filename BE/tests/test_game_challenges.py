"""Sfide: numero di domande pesato, esito, penalità, media dei tempi di risposta."""
from types import SimpleNamespace

from services import game_challenges as gc
from services import game_scoring as gs


def test_question_count_same_max_points():
    assert gc.question_count_for(1.0) == 12
    assert gc.question_count_for(1.5) == 8
    assert gc.question_count_for(2.0) == 6
    assert gc.question_count_for(3.0) == 4 and gc.question_count_for(0.5) == 20
    for weight in (1.0, 1.5, 2.0):
        base, _ = gs.points_for(gc.question_count_for(weight), weight, 0)
        assert base == 120


def test_outcome_bonus():
    assert gc.outcome(100, 80) == (25, 0, 'win')
    assert gc.outcome(80, 100) == (0, 25, 'loss')
    assert gc.outcome(90, 90) == (9, 9, 'draw')
    assert gc.outcome(0, 0) == (0, 0, 'draw')


def test_penalty():
    assert gs.penalty_for(1.0) == 10 and gs.penalty_for(1.5) == 15 and gs.penalty_for(None) == 10


def test_average_seconds():
    answers = [SimpleNamespace(is_answered=True, response_time_seconds=s) for s in (4, 6, 8, 10)]
    assert gs.average_seconds(answers, 400, 4) == 7
    assert gs.average_seconds([], 120, 4) == 30
    assert gs.average_seconds([], None, 4) is None


def test_nine_badges():
    assert len(gs.BADGES) == 9
    assert gs.level_for(7, gs.BADGES['streak'][1]) == 2

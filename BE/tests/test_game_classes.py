"""Classi: soglie, sfide vinte richieste, badge per le ultime due, niente salti."""
from services import game_classes as gcl


def test_thresholds_and_wins():
    points = [c[3] for c in gcl.CLASSES]
    assert points == [0, 50_000, 150_000, 300_000, 320_000, 420_000, 570_000, 770_000, 1_020_000]
    assert [gcl.wins_for(p) for p in points] == [0, 5, 15, 30, 32, 42, 57, 77, 102]


def test_level_needs_points_and_wins():
    assert gcl.level_for(49_999, 100, {}) == 0
    assert gcl.level_for(60_000, 4, {}) == 0
    assert gcl.level_for(60_000, 5, {}) == 1
    assert gcl.level_for(310_000, 30, {}) == 3
    assert gcl.level_for(310_000, 14, {}) == 1      # senza vittorie non sale


def test_last_classes_need_badges():
    many = 10_000
    assert gcl.level_for(800_000, many, {}) == 6
    assert gcl.level_for(800_000, many, {'streak': 3, 'explorer': 3}) == 7
    full = {'streak': 4, 'explorer': 4, 'perfect': 3}
    assert gcl.level_for(2_000_000, many, full) == 8
    assert gcl.level_for(2_000_000, many, {'streak': 4, 'explorer': 4}) == 7


def test_requirements_are_concrete_counts():
    top = gcl.class_info(8)
    counts = {b['code']: b['count'] for b in top['badges']}
    assert counts == {'streak': 100, 'explorer': 20, 'perfect': 25}
    assert {b['code']: b['count'] for b in gcl.class_info(7)['badges']} == {'streak': 30, 'explorer': 10}

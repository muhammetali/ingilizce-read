from itertools import pairwise

from apps.pipeline.timing_map import MIN_WORD_MS, Mark, Word, map_timings


def marks(symbols: str, step: int = 100) -> list[Mark]:
    """One mark per character, each `step` milliseconds long."""
    return [Mark(symbol, i * step, (i + 1) * step) for i, symbol in enumerate(symbols)]


def spans(times):
    return [(time.start_ms, time.end_ms) for time in times]


def test_words_separated_by_spaces():
    times = map_timings([Word("ðə", 3), Word("bʌs", 3)], marks("ðə bʌs"), 600)
    assert spans(times) == [(0, 200), (300, 600)]
    assert not any(time.is_guessed for time in times)


def test_words_the_engine_joined_are_still_separated():
    times = map_timings([Word("ʌv", 2), Word("ðə", 3)], marks("ʌvðə"), 400)
    assert spans(times) == [(0, 200), (200, 400)]


def test_a_word_read_as_two_groups_takes_both():
    # "8:30" is one word for us and two words for the engine
    times = map_timings([Word("ˈeɪt θˈɜːɾi", 4), Word("nˈaʊ", 3)], marks("ˈeɪt θˈɜːɾi nˈaʊ"), 1600)
    assert spans(times) == [(0, 1100), (1200, 1600)]


def test_stress_mark_belongs_to_the_following_word():
    times = map_timings([Word("ˈoʊ", 2)], marks(" ˈoʊ"), 400)
    assert spans(times) == [(100, 400)]


def test_punctuation_and_extra_engine_sounds_are_ignored():
    times = map_timings([Word("noʊ", 2), Word("bʌs", 3)], marks("noʊ, ʌ bʌs!"), 1100)
    assert times[0].end_ms == 300
    assert times[1].start_ms == 700
    assert times[1].end_ms == 1000


def test_a_word_pronounced_differently_takes_the_unused_sound_in_its_place():
    # "A" on its own is read as the letter name, inside the sentence as a weak vowel
    times = map_timings([Word("ˈeɪ", 1), Word("ɹˈɛd", 3)], marks("ɐ ɹˈɛd"), 600)
    assert spans(times) == [(0, 100), (200, 600)]
    assert not any(time.is_guessed for time in times)


def test_two_unmatched_words_take_one_unused_sound_group_each():
    words = [Word("ðə", 3), Word("qq", 2), Word("qq", 2), Word("bʌs", 3)]
    times = map_timings(words, marks("ðə ɐ i bʌs"), 1100)
    assert spans(times) == [(0, 200), (300, 400), (500, 600), (700, 1000)]


def test_the_unmatched_end_of_a_neighbour_is_not_taken():
    # the engine's "z" belongs to the first word, which only partly matched
    times = map_timings([Word("bʌs", 3), Word("qqq", 3), Word("noʊ", 3)], marks("bʌz noʊ"), 800)
    assert times[1].is_guessed


def test_a_word_the_engine_skipped_is_interpolated_between_its_neighbours():
    times = map_timings([Word("noʊ", 2), Word("qqq", 3), Word("bʌs", 3)], marks("noʊ    bʌs"), 1000)
    assert spans(times) == [(0, 300), (300, 700), (700, 1000)]
    assert [time.is_guessed for time in times] == [False, True, False]


def test_without_engine_output_every_word_is_shared_by_length():
    times = map_timings([Word("a", 1), Word("b", 3)], [], 800)
    assert spans(times) == [(0, 200), (200, 800)]
    assert all(time.is_guessed for time in times)


def test_times_never_overlap_and_never_pass_the_end():
    words = [Word("a", 1), Word("b", 1), Word("c", 1)]
    crowded = [Mark("a", 0, 10), Mark("b", 5, 20), Mark("c", 990, 1200)]
    times = map_timings(words, crowded, 1000)
    assert times[0].end_ms - times[0].start_ms >= MIN_WORD_MS
    for earlier, later in pairwise(times):
        assert earlier.end_ms <= later.start_ms
    assert times[-1].end_ms <= 1000


def test_a_word_that_sounds_otherwise_than_alone_is_pointed_out():
    # "live" alone is an adjective, "I live here" has the verb
    times = map_timings([Word("lˈaɪv", 4), Word("hˈɪɹ", 4)], marks("lˈɪv hˈɪɹ"), 900)
    assert [time.is_different for time in times] == [True, False]


def test_a_sound_that_only_leans_on_its_neighbour_is_the_same():
    # "it is" is spoken with a soft t; "her" gets its r before a vowel
    times = map_timings([Word("ɪt", 2), Word("ɪz", 2), Word("hɜː", 3)], marks("ɪɾ ɪz hɜːɹ"), 1000)
    assert not any(time.is_different for time in times)

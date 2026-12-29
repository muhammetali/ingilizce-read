import pytest

from pipeline.speech import speech_text


@pytest.mark.parametrize(
    ("shown", "spoken"),
    [
        ("Her name is Mrs. Clark.", "Her name is Mrs Clark."),
        ("Mr. Brown and Dr. Lee are here.", "Mr Brown and Dr Lee are here."),
        ("It is 8:30, and she is late.", "It is 8 30, and she is late."),
        ("Come at 8:00.", "Come at 8 o'clock."),
        ("The bus is at 9:05.", "The bus is at 9 oh 5."),
        ("It costs 2.5 pounds.", "It costs 2.5 pounds."),
        ("She is a Dr.", "She is a Dr."),
    ],
)
def test_speech_text(shown, spoken):
    assert speech_text(shown, "en") == spoken


def test_unknown_language_is_an_error():
    with pytest.raises(ValueError):
        speech_text("Merhaba", "xx")

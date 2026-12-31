from store_try import APP, trouble

CRASH = f"""\
12-31 19:02:43.812 21682 21682 E AndroidRuntime: FATAL EXCEPTION: main
12-31 19:02:43.812 21682 21682 E AndroidRuntime: Process: {APP}, PID: 21682
12-31 19:02:43.812 21682 21682 E AndroidRuntime: java.lang.RuntimeException: no instance of WorkDatabase
12-31 19:05:00.000   300   300 E AndroidRuntime: Process: org.example.other, PID: 300
"""


def test_an_app_that_stays_open_is_in_order():
    assert trouble(["21682", "21682"], CRASH) is None


def test_an_app_that_closes_itself_is_shown_with_its_last_words():
    said = trouble(["21682", ""], CRASH)
    assert "no instance of WorkDatabase" in said
    assert "org.example.other" not in said


def test_an_app_that_is_started_again_and_again_is_not_in_order():
    assert trouble(["21682", "21700"], CRASH)


def test_an_app_that_never_came_up_is_not_in_order():
    assert trouble(["", ""], "")

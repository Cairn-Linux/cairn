#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Runs bin/cairn-volume with a stand-in wpctl on PATH (#171, ADR-0064).

Standard library only. The stand-in writes what it was asked, the locale
it was given and whether it could reach the helper's lock, and answers
get-volume as wpctl does, so no test ever changes this computer's sound.
XDG_RUNTIME_DIR is a folder of the test's own, so even the real wpctl
would find no PipeWire there. flock and timeout are the system's own,
except where a test puts a flock that fails first on PATH. A running bar
is the test itself, holding the lock on the bar's file as
cairn-volume-bar does, so no test ever starts a real bar. The keys
themselves are tried in the VM and on the kids' laptop
(docs/research/kiosk-containment.md).
"""

import fcntl
import os
import pathlib
import subprocess
import tempfile
import time
import unittest

HELPER = pathlib.Path(__file__).resolve().parent.parent / "bin" / "cairn-volume"

# What wpctl prints for get-volume, in the C locale.
ANSWER = "Volume: 0.55"

# Writes each call, its LC_ALL and whether descriptor 9 is open to $STATE,
# and for get-volume whether the press's lock was still held then.
# $STATE/fail makes every call fail as wpctl does when PipeWire is not
# there, and $STATE/fail-<command> only that command; $STATE/hang-<command>
# makes that command hang, and $STATE/slow-<command> take 0.3 s.
WPCTL = r"""#!/bin/bash
echo "wpctl $*" >> "$STATE/calls"
if [ -e /proc/self/fd/9 ]; then fd9=open; else fd9=closed; fi
echo "${LC_ALL-unset} $fd9" >> "$STATE/seen"
if [ "$1" = get-volume ]; then
    lock="${XDG_RUNTIME_DIR-}/cairn/volume.lock"
    if [ ! -e "$lock" ]; then
        echo none >> "$STATE/lock-at-read"
    elif /usr/bin/flock --nonblock "$lock" true; then
        echo free >> "$STATE/lock-at-read"
    else
        echo held >> "$STATE/lock-at-read"
    fi
fi
if [ -e "$STATE/hang-$1" ]; then
    sleep 30
fi
if [ -e "$STATE/slow-$1" ]; then
    sleep 0.3
fi
if [ -e "$STATE/fail" ] || [ -e "$STATE/fail-$1" ]; then
    echo "Could not connect to PipeWire" >&2
    exit 2
fi
if [ "$1" = get-volume ]; then
    cat "$STATE/answer"
fi
exit 0
"""

# What each key asks, then the question every press ends with.
READ = "wpctl get-volume @DEFAULT_AUDIO_SINK@"
UP = [
    "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0",
    "wpctl set-volume --limit 1.0 @DEFAULT_AUDIO_SINK@ 5%+",
    READ,
]
DOWN = ["wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-", READ]
MUTE = ["wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle", READ]

NO_BAR = "No volume bar is running, so nothing shows the change."

# Longer than any test needs: a helper that hangs fails its test instead of
# stopping the whole run.
PATIENCE = 30


class VolumeHelperTest(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        root = pathlib.Path(self.folder.name)
        self.state = root / "state"
        self.state.mkdir()
        (self.state / "answer").write_text(ANSWER + "\n")
        self.bin = root / "bin"
        self.bin.mkdir()
        wpctl = self.bin / "wpctl"
        wpctl.write_text(WPCTL)
        wpctl.chmod(0o755)
        # The session's runtime folder, with the cairn folder the launcher
        # makes at the start of every kiosk session.
        self.runtime = root / "run"
        (self.runtime / "cairn").mkdir(parents=True)

    def tearDown(self):
        self.folder.cleanup()

    def environment(self, runtime=True):
        environment = {
            "PATH": f"{self.bin}:/usr/bin:/bin",
            "STATE": str(self.state),
            # The helper must not take the locale it is given.
            "LC_ALL": "de_DE.UTF-8",
        }
        if runtime:
            environment["XDG_RUNTIME_DIR"] = str(self.runtime)
        return environment

    def run_helper(self, *arguments, runtime=True):
        return subprocess.run(
            [str(HELPER), *arguments], env=self.environment(runtime), capture_output=True,
            text=True, check=False, timeout=PATIENCE
        )

    def start_helper(self, *arguments):
        """Starts the helper and returns at once, as labwc does."""
        press = subprocess.Popen(
            [str(HELPER), *arguments], env=self.environment(), stdout=subprocess.PIPE,
            stderr=subprocess.PIPE, text=True
        )
        self.addCleanup(self.end, press)
        return press

    @staticmethod
    def end(press):
        """Ends a press a failed test left running."""
        if press.poll() is None:
            press.kill()
        press.wait(timeout=PATIENCE)
        press.stdout.close()
        press.stderr.close()

    def wait_for_calls(self, count):
        """Waits until the stand-in wpctl has been asked `count` times."""
        deadline = time.monotonic() + PATIENCE
        while len(self.calls()) < count:
            self.assertLess(time.monotonic(), deadline, self.calls())
            time.sleep(0.01)

    def held_lock(self):
        """The press's lock, held by the test as a press at work holds it."""
        lock = open(self.runtime / "cairn" / "volume.lock", "a")
        fcntl.flock(lock, fcntl.LOCK_EX)
        return lock

    def stand_in_flock(self, status):
        """A flock that fails with `status`, first on PATH."""
        flock = self.bin / "flock"
        flock.write_text(f"#!/bin/bash\necho \"flock: failed\" >&2\nexit {status}\n")
        flock.chmod(0o755)

    def calls(self):
        log = self.state / "calls"
        return log.read_text().splitlines() if log.exists() else []

    def run_with_a_bar(self, *arguments):
        """Runs the helper while the test holds the bar's lock, as a
        running cairn-volume-bar does. Returns the run and the bar's file."""
        bar = self.runtime / "cairn" / "volume-bar"
        bar.write_text("")
        with open(bar) as held:
            fcntl.flock(held, fcntl.LOCK_EX)
            result = self.run_helper(*arguments)
        return result, bar.read_text()

    def test_has_the_licence_line_and_stops_on_errors(self):
        text = HELPER.read_text()
        self.assertTrue(text.startswith("#!/bin/bash\n# SPDX-License-Identifier: Apache-2.0"))
        self.assertIn("\nset -ouex pipefail\n", text)

    def test_up_turns_the_sound_back_on_then_steps_up_to_full_at_most(self):
        # A child whose sound is off presses up first (#171).
        result = self.run_helper("up")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls(), UP)

    def test_down_steps_down_and_leaves_a_muted_speaker_muted(self):
        result = self.run_helper("down")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls(), DOWN)

    def test_mute_turns_the_sound_off_or_on(self):
        result = self.run_helper("mute")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls(), MUTE)

    def test_anything_else_is_refused_before_wpctl(self):
        for arguments in ((), ("loud",), ("",), ("UP",)):
            with self.subTest(arguments=arguments):
                result = self.run_helper(*arguments)
                self.assertEqual(result.returncode, 2)
                self.assertIn("Usage: cairn-volume up|down|mute", result.stderr)
                self.assertEqual(self.calls(), [])

    def test_up_or_down_while_another_press_is_at_work_is_dropped_at_once(self):
        # A held key runs the helper 25 times a second; the presses must
        # never pile up, and the one at work has the lock. A press that
        # waited for the lock would step on after the key was let go.
        for key in ("up", "down"):
            with self.subTest(key=key):
                with self.held_lock():
                    start = time.monotonic()
                    result = self.run_helper(key)
                    took = time.monotonic() - start
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(self.calls(), [])
                self.assertLess(took, 0.5)

    def test_a_mute_waits_for_the_press_at_work(self):
        # Mute never repeats, so a Mute that came during another press and
        # was dropped would lose a toggle: two quick taps would leave the
        # sound off. Each press runs whole, one after the other.
        (self.state / "slow-set-mute").touch()
        first = self.start_helper("mute")
        self.wait_for_calls(1)
        second = self.start_helper("mute")
        for press in (first, second):
            _, errors = press.communicate(timeout=PATIENCE)
            self.assertEqual(press.returncode, 0, errors)
        self.assertEqual(self.calls(), MUTE + MUTE)

    def test_a_mute_goes_on_when_the_press_at_work_lets_go(self):
        with self.held_lock():
            press = self.start_helper("mute")
            time.sleep(1)
            self.assertEqual(self.calls(), [])
        _, errors = press.communicate(timeout=PATIENCE)
        self.assertEqual(press.returncode, 0, errors)
        self.assertEqual(self.calls(), MUTE)

    def test_a_mute_waits_five_seconds_at_most(self):
        # A press at work holds the lock for a moment. One that holds it
        # for five seconds is waiting on a wpctl that hangs, and the Mute
        # ends rather than wait on.
        with self.held_lock():
            start = time.monotonic()
            result = self.run_helper("mute")
            took = time.monotonic() - start
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls(), [])
        self.assertGreaterEqual(took, 4.9)
        self.assertLess(took, 8)

    def test_a_flock_that_fails_never_stops_the_keys(self):
        # flock answers 75 only for a lock that is taken. Any other failure,
        # as from a flock that is missing (127) or a kernel with no locks
        # left (71), goes on without the lock and says so.
        for status in (1, 71, 127):
            with self.subTest(status=status):
                self.stand_in_flock(status)
                (self.state / "calls").unlink(missing_ok=True)
                for key, expected in (("up", UP), ("down", DOWN), ("mute", MUTE)):
                    result = self.run_helper(key)
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertIn("so this press goes on without it.", result.stderr)
                    self.assertEqual(self.calls()[-len(expected):], expected)
                self.assertEqual(len(self.calls()), len(UP) + len(DOWN) + len(MUTE))

    def test_the_lock_is_let_go_when_the_press_is_done(self):
        self.run_helper("up")
        with open(self.runtime / "cairn" / "volume.lock", "a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)

    def test_wpctl_gets_the_c_locale_and_not_the_lock(self):
        # A wpctl that hung on with the lock would drop every press after it.
        self.run_helper("up")
        seen = (self.state / "seen").read_text().splitlines()
        self.assertEqual(len(seen), len(UP))
        for line in seen:
            self.assertEqual(line, "C closed")

    def test_no_runtime_folder_still_changes_the_volume(self):
        # No lock must never mean no volume keys.
        result = self.run_helper("up", runtime=False)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls(), UP)

    def test_a_wpctl_that_fails_is_noted_and_the_rest_still_runs(self):
        (self.state / "fail").touch()
        result = self.run_helper("up")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls(), UP)
        self.assertIn("wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 failed or took too long.", result.stderr)
        self.assertIn("Could not connect to PipeWire", result.stderr)

    def test_a_wpctl_that_hangs_is_stopped_after_two_seconds(self):
        (self.state / "hang-set-volume").touch()
        start = time.monotonic()
        result = self.run_helper("up")
        took = time.monotonic() - start
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls(), UP)
        self.assertIn("set-volume --limit 1.0 @DEFAULT_AUDIO_SINK@ 5%+ failed or took too long.",
                      result.stderr)
        self.assertGreaterEqual(took, 1.9)
        self.assertLess(took, 4)

    def test_a_running_bar_is_told_what_wpctl_says_after_each_key(self):
        # Every press writes, at 0% and 100% too, so the child sees the key
        # worked (#171). Down while muted shows the speaker still muted.
        for key, answer in (("up", "Volume: 0.55"), ("down", "Volume: 0.45 [MUTED]"),
                            ("mute", "Volume: 0.45 [MUTED]"), ("up", "Volume: 1.00")):
            with self.subTest(key=key, answer=answer):
                (self.state / "answer").write_text(answer + "\n")
                result, written = self.run_with_a_bar(key)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(written, answer + "\n")
                self.assertNotIn(NO_BAR, result.stderr)

    def test_the_file_ends_with_the_newest_state(self):
        # Two presses in a row to one running bar: the file holds the second
        # answer alone, and the bar reads only its first line.
        bar = self.runtime / "cairn" / "volume-bar"
        bar.write_text("")
        with open(bar) as held:
            fcntl.flock(held, fcntl.LOCK_EX)
            for key, answer in (("mute", "Volume: 0.45 [MUTED]"), ("up", "Volume: 0.50")):
                (self.state / "answer").write_text(answer + "\n")
                result = self.run_helper(key)
                self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(bar.read_text(), "Volume: 0.50\n")

    def test_the_press_keeps_its_lock_until_the_bar_is_told(self):
        # Under the lock, no older press can write after a newer one.
        self.run_with_a_bar("down")
        self.run_with_a_bar("mute")
        self.assertEqual((self.state / "lock-at-read").read_text().splitlines(), ["held", "held"])

    def test_only_the_first_line_of_the_answer_is_written(self):
        (self.state / "answer").write_text("Volume: 0.55\nVolume: 0.99\n")
        _, written = self.run_with_a_bar("up")
        self.assertEqual(written, "Volume: 0.55\n")

    def test_no_bar_file_still_changes_the_volume_and_says_so(self):
        result = self.run_helper("up")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls(), UP)
        self.assertIn(NO_BAR, result.stderr)
        self.assertFalse((self.runtime / "cairn" / "volume-bar").exists())

    def test_a_bar_file_nobody_holds_is_left_alone(self):
        # A bar that has crashed leaves its file, and the kernel lets go of
        # its lock.
        bar = self.runtime / "cairn" / "volume-bar"
        bar.write_text("Volume: 0.10\n")
        result = self.run_helper("up")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls(), UP)
        self.assertIn(NO_BAR, result.stderr)
        self.assertEqual(bar.read_text(), "Volume: 0.10\n")

    def test_no_answer_from_wpctl_is_an_empty_line(self):
        # The bar then says the sound is not working.
        (self.state / "fail-get-volume").touch()
        result, written = self.run_with_a_bar("up")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(written, "\n")

    def test_a_question_that_hangs_is_stopped_and_is_an_empty_line(self):
        (self.state / "hang-get-volume").touch()
        start = time.monotonic()
        result, written = self.run_with_a_bar("down")
        took = time.monotonic() - start
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(written, "\n")
        self.assertGreaterEqual(took, 1.9)
        self.assertLess(took, 4)

    def test_a_dropped_press_tells_the_bar_nothing(self):
        bar = self.runtime / "cairn" / "volume-bar"
        bar.write_text("Volume: 0.10\n")
        with self.held_lock(), open(bar) as held:
            fcntl.flock(held, fcntl.LOCK_EX)
            result = self.run_helper("up")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(bar.read_text(), "Volume: 0.10\n")


if __name__ == "__main__":
    unittest.main()

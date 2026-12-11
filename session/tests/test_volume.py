#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Runs bin/cairn-volume with a stand-in wpctl on PATH (#171, ADR-0064).

Standard library only. The stand-in writes what it was asked, the locale
it was given and whether it could reach the helper's lock, and answers
get-volume as wpctl does, so no test ever changes this computer's sound.
XDG_RUNTIME_DIR is a folder of the test's own, so even the real wpctl
would find no PipeWire there. flock and timeout are the system's own.
The keys themselves are tried in the VM and on the kids' laptop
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

# Writes each call, its LC_ALL and whether descriptor 9 is open to $STATE.
# $STATE/fail makes every call fail as wpctl does when PipeWire is not
# there; $STATE/hang-<command> makes that command hang.
WPCTL = r"""#!/bin/bash
echo "wpctl $*" >> "$STATE/calls"
if [ -e /proc/self/fd/9 ]; then fd9=open; else fd9=closed; fi
echo "${LC_ALL-unset} $fd9" >> "$STATE/seen"
if [ -e "$STATE/hang-$1" ]; then
    sleep 30
fi
if [ -e "$STATE/fail" ]; then
    echo "Could not connect to PipeWire" >&2
    exit 2
fi
if [ "$1" = get-volume ]; then
    cat "$STATE/answer"
fi
exit 0
"""

UP = [
    "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0",
    "wpctl set-volume --limit 1.0 @DEFAULT_AUDIO_SINK@ 5%+",
]
DOWN = ["wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"]
MUTE = ["wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"]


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

    def run_helper(self, *arguments, runtime=True):
        environment = {
            "PATH": f"{self.bin}:/usr/bin:/bin",
            "STATE": str(self.state),
            # The helper must not take the locale it is given.
            "LC_ALL": "de_DE.UTF-8",
        }
        if runtime:
            environment["XDG_RUNTIME_DIR"] = str(self.runtime)
        return subprocess.run(
            [str(HELPER), *arguments], env=environment, capture_output=True, text=True, check=False
        )

    def calls(self):
        log = self.state / "calls"
        return log.read_text().splitlines() if log.exists() else []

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

    def test_a_press_while_another_is_at_work_is_dropped(self):
        # A held key runs the helper 25 times a second; the presses must
        # never pile up, and the one at work has the lock.
        with open(self.runtime / "cairn" / "volume.lock", "a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            result = self.run_helper("up")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.calls(), [])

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
        self.assertLess(took, 10)


if __name__ == "__main__":
    unittest.main()

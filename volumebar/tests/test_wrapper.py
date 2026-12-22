#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""The volume bar's wrapper as CMake made it, run with stand-ins (ADR-0064).

Standard library only. Run by CTest with the made wrapper's path. The
bar's path in it is replaced by a stand-in that writes its arguments, and
`systemd-cat` is a stand-in on PATH, so no real bar ever starts.
"""

import pathlib
import re
import shlex
import subprocess
import sys
import tempfile
import unittest

WRAPPER = pathlib.Path(sys.argv.pop(1)) if len(sys.argv) > 1 else None


class WrapperTest(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.state = pathlib.Path(self.folder.name)
        self.bin = self.state / "bin"
        self.bin.mkdir()
        self.record = self.state / "arguments"
        bar = self.state / "cairn-volume-bar"
        # Quoted, so the temporary folder may have a space in its path.
        bar.write_text(f'#!/bin/bash\nprintf "%s\\n" "$@" > {shlex.quote(str(self.record))}\n')
        bar.chmod(0o755)
        self.text = WRAPPER.read_text()
        made = re.search(r"bar=\((\S+)/cairn-volume-bar ", self.text)
        self.assertIsNotNone(made, "the wrapper names the bar by its full path")
        self.libexec = made.group(1)
        self.wrapper = self.state / "wrapper"
        self.wrapper.write_text(self.text.replace(self.libexec + "/cairn-volume-bar",
                                                  shlex.quote(str(bar))))

    def tearDown(self):
        self.folder.cleanup()

    def stub(self, name, body):
        path = self.bin / name
        path.write_text(f"#!/bin/bash\n{body}\n")
        path.chmod(0o755)

    def run_wrapper(self, *arguments):
        environment = {"PATH": f"{self.bin}:/usr/bin:/bin"}
        return subprocess.run(["bash", str(self.wrapper), *arguments], env=environment, check=True,
                              capture_output=True, text=True)

    def test_has_the_licence_line_and_stops_on_errors(self):
        self.assertTrue(self.text.startswith("#!/bin/bash\n# SPDX-License-Identifier: Apache-2.0"))
        self.assertIn("\nset -ouex pipefail\n", self.text)

    def test_names_the_bar_in_cairns_own_programs_folder(self):
        # The build's libexec folder, never a name looked up on PATH.
        self.assertTrue(self.libexec.startswith("/"), self.libexec)
        self.assertTrue(self.libexec.endswith("/cairn"), self.libexec)

    def test_the_bar_writes_to_the_journal_under_its_own_name(self):
        self.stub("systemd-cat", 'echo "systemd-cat $*" >> ' + shlex.quote(str(self.state / "journal"))
                  + '\n[ "$2" = true ] && exit 0\nshift\nexec "$@"')
        self.run_wrapper()
        journal = (self.state / "journal").read_text().splitlines()
        self.assertEqual(journal[0], "systemd-cat --identifier=cairn-volume-bar true")
        self.assertEqual(journal[1].split()[:2], ["systemd-cat", "--identifier=cairn-volume-bar"])
        self.assertTrue(self.record.exists(), "systemd-cat started the bar")

    def test_no_journal_still_starts_the_bar(self):
        self.stub("systemd-cat", "exit 1")
        self.run_wrapper()
        self.assertTrue(self.record.exists())

    def test_passes_its_arguments_on(self):
        self.stub("systemd-cat", "exit 1")
        self.run_wrapper("--extra", "two words")
        self.assertEqual(self.record.read_text().splitlines(), ["--extra", "two words"])


if __name__ == "__main__":
    if WRAPPER is None:
        sys.exit("usage: test_wrapper.py WRAPPER")
    unittest.main()

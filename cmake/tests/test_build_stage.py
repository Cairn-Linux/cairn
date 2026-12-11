#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""The Containerfile's build stage compiles Cairn from the folders it
copies into /src (ADR-0038). A folder that the top-level CMakeLists.txt
adds but the stage leaves out stops the image's build at its first step,
and nothing but a build of the image shows it. The volume bar's folder was
nearly left out that way (ADR-0064), so this test names such a folder
first."""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CONTAINERFILE = ROOT / "Containerfile"


def added_folders():
    """The folders the top-level CMakeLists.txt adds, as it names them."""
    text = (ROOT / "CMakeLists.txt").read_text(encoding="utf-8")
    return re.findall(r"^\s*add_subdirectory\(\s*([^\s)]+)", text, re.MULTILINE)


def copied_into_src():
    """What the stage named build copies into /src, as its COPY lines name
    it: a folder, such as brand, or a file, such as CMakeLists.txt."""
    copied = []
    stage = None
    for line in CONTAINERFILE.read_text(encoding="utf-8").splitlines():
        words = line.split()
        if words[:1] == ["FROM"]:
            stage = words[3] if len(words) == 4 and words[2].upper() == "AS" else None
        elif stage == "build" and words[:1] == ["COPY"] and words[-1].startswith("/src/"):
            copied += [word for word in words[1:-1] if not word.startswith("--")]
    return copied


# The build stage runs the tests without the Containerfile, which is read
# here and nowhere in the stage. Only a missing Containerfile skips.
@unittest.skipUnless(CONTAINERFILE.is_file(), "the build stage does not copy the Containerfile")
class BuildStageTest(unittest.TestCase):
    def test_the_build_stage_copies_every_folder_cmake_adds(self):
        added = added_folders()
        copied = copied_into_src()
        # Both lists read as they should, or the test below proves nothing.
        self.assertIn("launcher", added)
        self.assertIn("launcher", copied)
        for folder in added:
            with self.subTest(folder=folder):
                self.assertTrue(
                    any(folder == source or folder.startswith(source + "/") for source in copied),
                    f"CMakeLists.txt adds {folder}, but the Containerfile's build stage "
                    f"copies nothing that holds it into /src.",
                )


if __name__ == "__main__":
    unittest.main()

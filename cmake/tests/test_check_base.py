#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""build_files/check-base.sh (#320): which names for the image's base the
build takes, and which it stops at. The script reads the base's own
version from os-release, so each case gives it an os-release of the
test's own. The versions and digests are Bazzite's, as the registry had
them on 2026-12-09."""

import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[2] / "build_files" / "check-base.sh"

BAZZITE = "ghcr.io/ublue-os/bazzite"
# Two stable builds and the testing build made on the first one's day:
# the version each one's os-release gives, and its digest.
PIN = "45.20261117.1"
PIN_DIGEST = "sha256:492f83c738838861464685aed341783c2ea2266c82a9f19f0c867fd301783fd4"
NEWER = "45.20261207"
NEWER_DIGEST = "sha256:c26449834016a830bd5531fdb96b100d709752b180012d941569bf778593a27f"
TESTING = "testing-45.20261117.1"
TESTING_DIGEST = "sha256:cb55e312bbeea9846593536432c81b72caa3fc81f572faa28c4c2043bd0f431f"

NO_VERSION = ("os-release has no OSTREE_VERSION, so the image cannot say which Bazzite "
              "it is built on.")
NO_NAME = "The base's name is empty, so the image's base label would be empty too."


def os_release(version):
    """The image's os-release, cut down to three lines, with the base's
    version quoted as Bazzite writes it."""
    return f"NAME=\"Cairn Linux\"\nOSTREE_VERSION='{version}'\nIMAGE_VERSION=dev.20261209-04a92a4\n"


# The image's build stage runs the tests without build_files/; the image's
# own build runs the script there, on the real base. Only the missing
# folder skips, so a script renamed or gone fails here.
@unittest.skipUnless(SCRIPT.parent.is_dir(), "the build stage does not copy build_files")
class CheckBaseTest(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        self.file = Path(self.folder.name) / "os-release"

    def tearDown(self):
        self.folder.cleanup()

    def run_script(self, *arguments):
        return subprocess.run(["bash", str(SCRIPT), *arguments], capture_output=True, text=True)

    def check(self, base, text):
        self.file.write_text(text)
        return self.run_script(base, str(self.file))

    def assert_takes(self, base, version):
        done = self.check(base, os_release(version))
        self.assertEqual((done.returncode, done.stdout),
                         (0, f"The image is built on Bazzite {version}.\n"), base)

    def assert_stops(self, base, version):
        tag = base.split("@")[0].rsplit(":", 1)[1]
        done = self.check(base, os_release(version))
        self.assertEqual((done.returncode, done.stdout), (1, ""), base)
        self.assertIn(f"The base's tag is {tag}, but the image at its digest says it is "
                      f"Bazzite {version}. podman reads only the digest, so beside a digest "
                      f"the tag must be {version} or stable-{version}.", done.stderr)

    def test_takes_the_names_the_containerfile_and_the_page_give(self):
        for base in (f"{BAZZITE}:stable-{PIN}@{PIN_DIGEST}", f"{BAZZITE}:{PIN}@{PIN_DIGEST}",
                     f"{BAZZITE}@{PIN_DIGEST}", f"{BAZZITE}:stable", BAZZITE):
            with self.subTest(base=base):
                self.assert_takes(base, PIN)

    def test_stops_a_tag_that_names_another_build_than_the_digest(self):
        cases = (
            # The slip the check is for: one of the two moved, the other did not.
            (f"stable-{NEWER}", PIN_DIGEST, PIN),
            (f"stable-{PIN}", NEWER_DIGEST, NEWER),
            # Near misses of the version.
            ("stable-45.20261117", PIN_DIGEST, PIN),
            (f"stable-{NEWER}.1", NEWER_DIGEST, NEWER),
            (f"stable-{NEWER}0", NEWER_DIGEST, NEWER),
            (f"stable-1{NEWER}", NEWER_DIGEST, NEWER),
            (f"stable-4.{NEWER}", NEWER_DIGEST, NEWER),
            # Another stream's build with the same number is another image.
            (f"testing-{PIN}", PIN_DIGEST, PIN),
            (f"unstable-{PIN}", PIN_DIGEST, PIN),
            (f"stable-{PIN}", TESTING_DIGEST, TESTING),
            (f"mirror-{PIN}", PIN_DIGEST, PIN),
        )
        for tag, digest, version in cases:
            with self.subTest(tag=tag, version=version):
                self.assert_stops(f"{BAZZITE}:{tag}@{digest}", version)

    def test_takes_a_testing_build_under_its_own_version(self):
        self.assert_takes(f"{BAZZITE}:{TESTING}@{TESTING_DIGEST}", TESTING)

    def test_compares_nothing_when_the_name_has_no_digest(self):
        # podman read the tag, so the tag is the image. The third is the
        # price: a copy on the PC under a wrong tag goes unseen.
        for base in ("localhost/my-base:1.2", "localhost/bazzite-mirror:45.20261117.1-rebuilt",
                     f"{BAZZITE}:stable-{NEWER}", "oci-archive:bazzite-45.20261207.tar"):
            with self.subTest(base=base):
                self.assert_takes(base, PIN)

    def test_compares_nothing_when_the_tag_has_no_dotted_number(self):
        # The last is the rule's limit: a version written with a dash is
        # not taken for one.
        for tag in ("stable", "latest", "stable-45", "stable-45-20261207"):
            with self.subTest(tag=tag):
                self.assert_takes(f"{BAZZITE}:{tag}@{PIN_DIGEST}", PIN)

    def test_a_registrys_port_is_not_a_tag(self):
        self.assert_takes(f"localhost:5000/bazzite@{PIN_DIGEST}", PIN)
        self.assert_takes("localhost:5000/bazzite", PIN)
        self.assert_stops(f"localhost:5000/bazzite:stable-{NEWER}@{PIN_DIGEST}", PIN)

    def test_reads_the_version_with_or_without_quotes(self):
        for line in (f"OSTREE_VERSION={PIN}\n", f'OSTREE_VERSION="{PIN}"\n'):
            with self.subTest(line=line):
                done = self.check(f"{BAZZITE}:stable-{PIN}@{PIN_DIGEST}", line)
                self.assertEqual((done.returncode, done.stdout),
                                 (0, f"The image is built on Bazzite {PIN}.\n"))

    def test_stops_when_os_release_names_no_version(self):
        for text in ('NAME="Cairn Linux"\n', "OSTREE_VERSION=\n", "OSTREE_VERSION=''\n"):
            with self.subTest(text=text):
                done = self.check(f"{BAZZITE}@{PIN_DIGEST}", text)
                self.assertEqual((done.returncode, done.stdout), (1, ""))
                self.assertIn(NO_VERSION, done.stderr)

    def test_stops_when_there_is_no_os_release(self):
        done = self.run_script(f"{BAZZITE}@{PIN_DIGEST}", str(self.file))
        self.assertNotEqual(done.returncode, 0)
        self.assertEqual(done.stdout, "")

    def test_stops_when_os_release_names_two_versions_or_a_pattern(self):
        # The version is compared letter for letter, never as a pattern.
        pin = f"{BAZZITE}:stable-{PIN}@{PIN_DIGEST}"
        for text in (os_release(PIN) + os_release(NEWER), "OSTREE_VERSION='*'\n",
                     "OSTREE_VERSION='?5.20261117.1'\n", f"OSTREE_VERSION='{PIN}'\r\n"):
            with self.subTest(text=text):
                done = self.check(pin, text)
                self.assertEqual((done.returncode, done.stdout), (1, ""))

    def test_stops_without_a_name_in_its_own_words(self):
        self.file.write_text(os_release(PIN))
        for arguments in ((), ("",), ("", str(self.file))):
            with self.subTest(arguments=arguments):
                done = self.run_script(*arguments)
                self.assertEqual((done.returncode, done.stdout), (1, ""))
                self.assertIn(NO_NAME, done.stderr)

    def test_has_the_licence_line(self):
        self.assertEqual(SCRIPT.read_text().splitlines()[1],
                         "# SPDX-License-Identifier: Apache-2.0")


if __name__ == "__main__":
    unittest.main()

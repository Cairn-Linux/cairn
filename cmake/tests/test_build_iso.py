#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""tools/build-iso.sh's own steps (#327): which image and checkout may
become an ISO to give away, what the ISO is called, and its checksum.

Standard library only. The script runs only when executed, so sourcing it
here defines its steps without asking for root. `podman` is a stand-in
that answers for one image from files in a temporary folder, writes what
it was asked to a log, and refuses any question the script does not ask.
`git` is the real one, in a checkout the test makes.

WholeRunTest runs the script from its first line to its last, as root of
a user namespace of its own, with stand-ins for `runuser`, `chown` and
the builder. It checks the order of the steps and what is left behind.
The real builder, and the real `sudo` and `runuser`, run only by hand
(docs/DEVELOPMENT.md, "Building the installer").
"""

import hashlib
import os
import pathlib
import pwd
import re
import shlex
import shutil
import subprocess
import tempfile
import unittest

REPO = pathlib.Path(__file__).resolve().parents[2]
SCRIPT = REPO / "tools" / "build-iso.sh"

IMAGE = "localhost/cairn:dev"
IMAGE_ID = "0123456789abcdef" * 4
BUILDER = "example.invalid/bootc-image-builder@sha256:" + "0" * 64
INSTALLER = b"not a real installer\n" * 1000
VERSION = "dev.20261102-e005b7a"

USAGE = "sudo tools/build-iso.sh [--test] [config.toml]"
AGAIN = 'Build the image again with the command in docs/DEVELOPMENT.md, "Building the image".'
TEST_HINT = "For an ISO that is only a test, add --test."
LABEL_READ = ('podman image inspect --format {{index .Labels "org.opencontainers.image.%s"}} '
              + IMAGE)
OS_RELEASE_READ = f"podman run --rm --network=none {IMAGE} cat /usr/lib/os-release"

# Versions the ISO's name must never carry: each could leave the output
# folder, be read as an option, hide the file or break a line of the
# script.
UGLY = [
    "../../etc/passwd", "a/b", "/abs", "dev 1", " dev", "-rf", "--help", ".", "..", ".hidden",
    "_dev", "Dev.1", "dév.1", "dev\n1", "dev\t1", "dev;id", "$(id)", "`id`", "dev*", "dev'1",
    'dev"1', "dev\\1", "a" * 65,
]

# podman as build-iso.sh asks it, for the one image. Each label and the
# image's os-release are files in $STATE; with no such files there is no
# such image, and it says so as podman does. Root and the person have the
# same image, so nothing is copied between them. The builder leaves what
# bootc-image-builder leaves: bootiso/install.iso and its plan.
PODMAN = r"""#!/bin/sh
printf 'podman %s\n' "$*" >> "$STATE/calls"
image=localhost/cairn:dev
if [ ! -e "$STATE/version" ]; then
    echo "Error: $image: image not known" >&2
    exit 125
elif [ $# -eq 5 ] && [ "$1 $2 $3" = "image inspect --format" ] && [ "$5" = "$image" ]; then
    case "$4" in
    '{{index .Labels "org.opencontainers.image.version"}}') cat "$STATE/version" ;;
    '{{index .Labels "org.opencontainers.image.revision"}}') cat "$STATE/revision" ;;
    '{{.Id}}') echo "$IMAGE_ID" ;;
    *)
        echo "podman stand-in: not something build-iso.sh reads: $4" >&2
        exit 2
        ;;
    esac
elif [ "$*" = "run --rm --network=none $image cat /usr/lib/os-release" ]; then
    cat "$STATE/os-release"
elif [ "$*" = "create $image true" ]; then
    echo container-1
elif [ $# -eq 3 ] && [ "$1 $2" = "cp container-1:/etc/pki/rpm-gpg/." ] && [ -d "$3" ]; then
    :
elif [ "$*" = "rm container-1" ]; then
    echo container-1
elif [ "$1 $2 $3" = "run --rm --privileged" ]; then
    for argument in "$@"; do
        case "$argument" in
        *:/output) work=${argument%:/output} ;;
        esac
    done
    mkdir "$work/bootiso"
    cp "$STATE/install.iso" "$work/bootiso/install.iso"
    echo '{}' > "$work/manifest-anaconda-iso.json"
else
    echo "podman stand-in: not a question build-iso.sh asks: $*" >&2
    exit 2
fi
"""

# runuser as build-iso.sh's as_user calls it. The test already runs as the
# person asked for, so this runs the command itself, with the test's PATH
# in place of the bare one asked for, which would find the real podman.
RUNUSER = r"""#!/bin/sh
if [ $# -lt 9 ] || [ "$1 $2 $3 $4 $5 $6" != "-u $WHO -- env -i PATH=/usr/bin:/bin" ] \
    || [ "$7" != "HOME=$WHO_HOME" ] || [ "$8" != "XDG_RUNTIME_DIR=/run/user/$WHO_UID" ]; then
    echo "runuser stand-in: not how build-iso.sh asks: $*" >&2
    exit 2
fi
shift 8
exec "$@"
"""

# chown changes nothing here: inside the namespace the person's own number
# is nobody's. It writes what it was asked.
CHOWN = r"""#!/bin/sh
printf 'chown %s\n' "$*" >> "$STATE/calls"
"""

# os-release as the image's build writes it (build_files/name-and-logos.sh),
# shortened; image-version.sh adds the last line when it is given a version.
OS_RELEASE = 'NAME="Cairn Linux"\nID=cairn\nID_LIKE="fedora"\nVERSION_ID=45\nIMAGE_ID=cairn\n'


def said(output):
    """What the script said, without the lines of its trace."""
    return [line for line in output.splitlines() if not line.startswith("+")]


def without_size(lines):
    """The lines, with SIZE where the script says how big the ISO is: that
    is the room it takes on the disk, which differs from one to the next."""
    return [re.sub(r"\.iso, [0-9.]+[A-Z]?\.$", ".iso, SIZE.", line) for line in lines]


# The image's build stage copies neither the script nor disk_config, so
# there is nothing to check there. Only the missing folder skips, so a
# script renamed or gone fails here.
@unittest.skipUnless((REPO / "disk_config").is_dir(),
                     "the build stage does not copy tools/build-iso.sh")
class Steps(unittest.TestCase):
    """A checkout of the test's own, an image the stand-in podman answers
    for, and the script's steps loaded over both."""

    def setUp(self):
        self.folder = tempfile.TemporaryDirectory()
        work = pathlib.Path(self.folder.name)
        self.state = work / "state"
        self.state.mkdir()
        self.bin = work / "bin"
        self.bin.mkdir()
        self.stand_in("podman", PODMAN)
        home = work / "home"
        home.mkdir()
        # No setting of the person's own git reaches the test's checkout,
        # and git looks for a checkout no higher than the test's folder.
        # A UTF-8 locale, where [a-z] would take in more than 26 letters.
        self.env = {
            "PATH": f"{self.bin}:/usr/bin:/bin", "HOME": str(home), "STATE": str(self.state),
            "GIT_CONFIG_NOSYSTEM": "1", "GIT_CEILING_DIRECTORIES": str(work),
            "LANG": "en_US.UTF-8", "IMAGE_ID": IMAGE_ID,
        }
        self.checkout = work / "checkout"
        (self.checkout / "disk_config").mkdir(parents=True)
        (self.checkout / "disk_config" / "iso.toml").write_text("# Cairn's own\n")
        (self.checkout / "cairn.env").write_text('IMAGE_NAME="cairn"\n')
        # What the image's build leaves out, as this repository says it.
        shutil.copy(REPO / ".containerignore", self.checkout)
        self.git("init", "--quiet", "--initial-branch=main")
        self.git("add", ".")
        self.git("commit", "--quiet", "--message=The image's commit")
        self.head = self.git("rev-parse", "HEAD")
        self.image(VERSION, self.head, VERSION)

    def tearDown(self):
        self.folder.cleanup()

    def stand_in(self, name, text):
        (self.bin / name).write_text(text)
        (self.bin / name).chmod(0o755)

    def git(self, *arguments):
        return subprocess.run(
            ["git", "-C", str(self.checkout), "-c", "user.name=Test", "-c",
             "user.email=test@example.invalid", *arguments],
            env=self.env, check=True, capture_output=True, text=True).stdout.strip()

    def image(self, version, revision, os_version):
        """The image's two labels, and the version in its os-release; an
        empty one is a label or a line the build was not given."""
        (self.state / "version").write_text(version + "\n")
        (self.state / "revision").write_text(revision + "\n")
        line = f"IMAGE_VERSION={os_version}\n" if os_version else ""
        (self.state / "os-release").write_text(OS_RELEASE + line)

    def run_steps(self, snippet):
        """Sources the script, stands in for its as_user and names the
        image and the checkout, then runs `snippet` from the checkout.
        Returns (code, stdout, stderr)."""
        command = "\n".join([
            f"source {shlex.quote(str(SCRIPT))}",
            'as_user() { "$@"; }',
            f"image={IMAGE}",
            f"checkout={shlex.quote(str(self.checkout))}",
            'cd "${checkout}"',
            snippet,
        ])
        result = subprocess.run(["bash", "-c", command], env=self.env, stdin=subprocess.DEVNULL,
                                capture_output=True, text=True, check=False)
        return result.returncode, result.stdout, result.stderr

    def calls(self):
        log = self.state / "calls"
        return log.read_text().splitlines() if log.exists() else []

    def name_the_iso(self, test_iso="no"):
        """The name the script gives the ISO, or None and the last line it
        wrote when it stops."""
        code, stdout, stderr = self.run_steps(
            f'test_iso={test_iso}\nname_the_iso\nprintf "named: %s\\n" "${{iso}}"')
        if code == 0:
            self.assertTrue(stdout.startswith("named: "), stdout + stderr)
            self.assertEqual(stdout.count("\n"), 1, stdout)
            return stdout.removeprefix("named: ").removesuffix("\n"), ""
        self.assertEqual(code, 1, stdout + stderr)
        self.assertEqual(stdout, "")
        return None, stderr.splitlines()[-1]

    def assert_stops(self, words):
        """The script stops, and the last line it writes starts with
        `words` and ends with the way to build a test."""
        name, last = self.name_the_iso()
        self.assertIsNone(name)
        self.assertTrue(last.startswith(words), last)
        self.assertTrue(last.endswith(f" {TEST_HINT}"), last)
        return last


class VersionRuleTest(Steps):
    def fits(self, version):
        code, _, stderr = self.run_steps(f"fits_a_file_name {shlex.quote(version)}")
        self.assertIn(code, (0, 1), stderr)
        return code == 0

    def test_versions_as_the_build_makes_them_fit(self):
        for version in (VERSION, "test.20261207-first-guardian-769dbdd", "1", "1.0_rc-2",
                        "a" * 64):
            self.assertTrue(self.fits(version), version)

    def test_what_could_leave_the_folder_or_break_a_line_does_not_fit(self):
        for version in UGLY + [""]:
            self.assertFalse(self.fits(version), repr(version))

    def test_the_rule_leaves_the_locale_as_it_was(self):
        code, stdout, stderr = self.run_steps(
            'fits_a_file_name dev.1\necho "locale: ${LC_ALL-unset} ${LANG}"')
        self.assertEqual(code, 0, stderr)
        self.assertIn("locale: unset en_US.UTF-8", stdout.splitlines())


class ArgumentsTest(Steps):
    def read(self, *arguments):
        quoted = " ".join(shlex.quote(argument) for argument in arguments)
        code, stdout, stderr = self.run_steps(
            f'read_arguments {quoted}\nprintf "%s\\n" "test: ${{test_iso}}" "config: ${{config}}" '
            '"out: ${out}"')
        return code, stdout.splitlines(), said(stderr)

    def private_config(self):
        config = pathlib.Path(self.folder.name) / "private.toml"
        config.write_text("# a test Guardian\n")
        return config

    def test_cairns_own_config_makes_an_iso_to_give_away(self):
        own = self.checkout / "disk_config" / "iso.toml"
        for arguments in ((), ("disk_config/iso.toml",), (str(own),)):
            code, lines, errors = self.read(*arguments)
            self.assertEqual(code, 0, errors)
            self.assertEqual(lines, ["test: no", f"config: {own}", f"out: {self.checkout}/output"])

    def test_the_switch_makes_a_test_in_the_test_folder(self):
        code, lines, errors = self.read("--test")
        self.assertEqual(code, 0, errors)
        self.assertEqual(lines, ["test: yes", f"config: {self.checkout}/disk_config/iso.toml",
                                 f"out: {self.checkout}/output/test"])

    def test_a_private_config_is_a_test_without_the_switch(self):
        config = self.private_config()
        for arguments in ((str(config),), ("--test", str(config))):
            code, lines, errors = self.read(*arguments)
            self.assertEqual(code, 0, errors)
            self.assertEqual(lines, ["test: yes", f"config: {config}",
                                     f"out: {self.checkout}/output/test"])

    def test_a_copy_of_cairns_config_elsewhere_is_a_test(self):
        # Only the file in this checkout is Cairn's own.
        config = self.private_config()
        config.write_text((self.checkout / "disk_config" / "iso.toml").read_text())
        _, lines, _ = self.read(str(config))
        self.assertEqual(lines[0], "test: yes")

    def test_anything_else_stops_with_the_usage(self):
        config = self.private_config()
        for arguments in (("--tset",), ("-t",), ("--help",), (str(config), "--test"),
                          (str(config), str(config)), ("--test", "--test")):
            code, lines, errors = self.read(*arguments)
            self.assertEqual(code, 1, arguments)
            self.assertEqual(lines, [], arguments)
            self.assertEqual(errors, [f"Usage: {USAGE}"])

    def test_a_config_that_is_not_there_stops(self):
        missing = pathlib.Path(self.folder.name) / "missing.toml"
        code, lines, errors = self.read(str(missing))
        self.assertEqual(code, 1)
        self.assertEqual(lines, [])
        self.assertEqual(errors, [f"There is no config at {missing}."])


class ToGiveAwayTest(Steps):
    """An ISO from Cairn's own config, without --test."""

    def test_an_image_and_a_checkout_that_agree_are_named_for_the_version(self):
        self.assertEqual(self.name_the_iso(), (f"cairn-{VERSION}.iso", ""))

    def test_it_asks_podman_for_the_labels_and_os_release_and_nothing_else(self):
        self.name_the_iso()
        self.assertEqual(self.calls(),
                         [LABEL_READ % "version", LABEL_READ % "revision", OS_RELEASE_READ])

    def test_stops_without_a_version(self):
        # A plain `podman build` leaves both labels empty.
        self.image("", "", "")
        last = self.assert_stops(f"{IMAGE} does not say which version of Cairn it is.")
        self.assertEqual(
            last, f"{IMAGE} does not say which version of Cairn it is. {AGAIN} {TEST_HINT}")

    def test_stops_without_a_version_though_os_release_has_one(self):
        self.image("", self.head, VERSION)
        self.assert_stops(f"{IMAGE} does not say which version of Cairn it is.")

    def test_stops_without_a_commit(self):
        # A version alone, as the base's own label once gave.
        self.image("45.20261117", "", "45.20261117")
        last = self.assert_stops(f"{IMAGE} does not say which commit it was built from.")
        self.assertEqual(
            last, f"{IMAGE} does not say which commit it was built from. {AGAIN} {TEST_HINT}")

    def test_stops_when_os_release_names_no_version(self):
        # A label with no --build-arg CAIRN_VERSION beside it.
        self.image(VERSION, self.head, "")
        self.assert_stops(f"{IMAGE} is labelled version {VERSION}, but its os-release names no "
                          f"version, so Family's About page would show none. {AGAIN}")

    def test_stops_when_os_release_names_another_version(self):
        # A step podman kept from its cache.
        self.image(VERSION, self.head, "dev.20261101-0a1b2c3")
        last = self.assert_stops(f"{IMAGE} is labelled version {VERSION}, but its os-release "
                                 "says 'dev.20261101-0a1b2c3', which is what Family's About page "
                                 f"would show. {AGAIN}")
        self.assertIn(" If they still differ, add --no-cache to that command. ", last)

    def test_a_quoted_or_doubled_version_in_os_release_is_another_version(self):
        for line in (f'"{VERSION}"', f"{VERSION}\nIMAGE_VERSION={VERSION}"):
            self.image(VERSION, self.head, line)
            self.assert_stops(f"{IMAGE} is labelled version {VERSION}, but its os-release says ")

    def test_stops_when_the_checkout_is_at_another_commit(self):
        (self.checkout / "cairn.env").write_text('IMAGE_NAME="cairn"\nBIB_IMAGE="another"\n')
        self.git("commit", "--quiet", "--all", "--message=A later commit")
        later = self.git("rev-parse", "HEAD")
        self.assertNotEqual(later, self.head)
        self.assert_stops(f"This checkout is at commit {later}, but {IMAGE} was built from "
                          f"'{self.head}'. Check out that commit, or build the image again from "
                          "this checkout.")

    def test_stops_when_the_label_is_not_the_whole_commit(self):
        self.image(VERSION, self.head[:7], VERSION)
        self.assert_stops(f"This checkout is at commit {self.head}, but {IMAGE} was built from "
                          f"'{self.head[:7]}'.")

    def assert_stops_for_changes(self, *listed):
        """The script stops for changes that are not committed, and lists
        them, as git status does, above the line that says so."""
        code, stdout, stderr = self.run_steps("test_iso=no\nname_the_iso\necho not reached")
        self.assertEqual(code, 1, stderr)
        self.assertEqual(stdout, "")
        self.assertEqual(said(stderr)[-(len(listed) + 3):], [
            "", *listed, "",
            "This checkout has changes that are not committed, listed above, so the ISO would "
            "hold more than its commit says. Commit them or set them aside; if the image was "
            f"built with them, build it again. {TEST_HINT}"])

    def test_stops_when_a_tracked_file_has_changed(self):
        (self.checkout / "disk_config" / "iso.toml").write_text("# changed\n")
        self.assert_stops_for_changes(" M disk_config/iso.toml")

    def test_stops_when_a_change_is_staged(self):
        (self.checkout / "cairn.env").write_text('IMAGE_NAME="other"\n')
        self.git("add", "cairn.env")
        self.assert_stops_for_changes("M  cairn.env")

    def test_stops_when_a_tracked_file_is_gone(self):
        (self.checkout / "cairn.env").unlink()
        self.assert_stops_for_changes(" D cairn.env")

    def test_stops_for_a_new_file_the_images_build_would_read(self):
        # The file nobody remembered to `git add`.
        (self.checkout / "system_files" / "etc").mkdir(parents=True)
        (self.checkout / "system_files" / "etc" / "new.conf").write_text("not tracked\n")
        self.assert_stops_for_changes("?? system_files/")

    def test_a_new_files_name_cannot_break_the_line(self):
        (self.checkout / "new\nline $(id).txt").write_text("not tracked\n")
        self.assert_stops_for_changes('?? "new\\nline $(id).txt"')

    def test_what_the_images_build_leaves_out_does_not_count(self):
        # A real checkout always has these: the tools' own folder, a build
        # folder, and the last ISO with its log.
        for left_out in (".claude/settings.local.json", ".claude/worktrees/other/cairn.env",
                         "build/release/build.ninja", "guardian/build/x.o", "output/build-iso.log",
                         "output/test/bootiso/test-cairn.iso", "cmake/tests/__pycache__/x.pyc"):
            (self.checkout / left_out).parent.mkdir(parents=True, exist_ok=True)
            (self.checkout / left_out).write_text("left out\n")
        # git alone, with no list of what to leave out, names them.
        self.assertIn("?? .claude/", self.git("status", "--porcelain").splitlines())
        self.assertEqual(self.name_the_iso(), (f"cairn-{VERSION}.iso", ""))

    def test_a_file_the_persons_own_list_hides_still_counts(self):
        # The image's build knows nothing of that list, and would read it.
        ignore = pathlib.Path(self.env["HOME"]) / ".config" / "git" / "ignore"
        ignore.parent.mkdir(parents=True)
        ignore.write_text("*.bak\n")
        (self.checkout / "cairn.env.bak").write_text("an older one\n")
        self.assertEqual(self.git("status", "--porcelain"), "")
        self.assert_stops_for_changes("?? cairn.env.bak")

    def test_stops_where_there_is_no_git_checkout(self):
        bare = pathlib.Path(self.folder.name) / "copied"
        (bare / "disk_config").mkdir(parents=True)
        self.checkout = bare
        self.assert_stops("This folder is not a git checkout, so nothing says its "
                          "disk_config/iso.toml and cairn.env are those of the image's commit.")

    def test_an_ugly_version_stops_and_is_said_on_one_line(self):
        for version in UGLY:
            self.image(version, self.head, version)
            name, last = self.name_the_iso()
            self.assertIsNone(name, repr(version))
            self.assertIn("which the ISO's name cannot hold", last, repr(version))
            self.assertTrue(last.startswith(f"{IMAGE} says its version is "), last)
            self.assertTrue(last.endswith(f"{AGAIN} {TEST_HINT}"), last)

    def test_stops_with_podmans_own_words_when_the_image_is_not_there(self):
        for test_iso in ("no", "yes"):
            (self.state / "version").unlink(missing_ok=True)
            code, stdout, stderr = self.run_steps(
                f"test_iso={test_iso}\nname_the_iso\necho not reached")
            self.assertEqual(code, 125, stderr)
            self.assertEqual(stdout, "")
            self.assertEqual(said(stderr), [f"Error: {IMAGE}: image not known"])

    def test_stops_when_the_image_cannot_be_looked_into(self):
        # podman's own failure is not taken for an os-release with no
        # version in it.
        (self.state / "os-release").unlink()
        code, stdout, stderr = self.run_steps("test_iso=no\nname_the_iso\necho not reached")
        self.assertNotEqual(code, 0)
        self.assertEqual(stdout, "")
        self.assertNotIn("os-release names no version", stderr)
        self.assertNotIn(TEST_HINT, stderr)

    def test_nothing_runs_after_the_line_that_stops_it(self):
        self.image("", "", "")
        code, stdout, stderr = self.run_steps("test_iso=no\nname_the_iso\necho not reached")
        self.assertEqual(code, 1)
        self.assertEqual(stdout, "")
        self.assertEqual(stderr.splitlines()[-1],
                         f"{IMAGE} does not say which version of Cairn it is. {AGAIN} {TEST_HINT}")
        # It stopped before it looked inside the image or at the checkout.
        self.assertEqual(self.calls(), [LABEL_READ % "version", LABEL_READ % "revision"])


class TestIsoTest(Steps):
    """--test, or a private config: built from anything, and named a test."""

    def test_carries_on_without_a_version_or_a_commit(self):
        self.image("", "", "")
        self.assertEqual(self.name_the_iso("yes"), ("test-cairn.iso", ""))

    def test_carries_the_version_when_one_fits(self):
        self.assertEqual(self.name_the_iso("yes"), (f"test-cairn-{VERSION}.iso", ""))

    def test_carries_on_whatever_os_release_and_the_checkout_say(self):
        self.image(VERSION, "0" * 40, "")
        (self.checkout / "disk_config" / "iso.toml").write_text("# changed\n")
        self.assertEqual(self.name_the_iso("yes"), (f"test-cairn-{VERSION}.iso", ""))

    def test_no_version_gives_one_to_give_away_a_tests_name(self):
        # A version may itself say test. The two kinds of name still start
        # differently, so neither is ever taken for the other.
        for version in ("test", "test-1", "test.20261207-first-guardian-769dbdd", "cairn-test"):
            self.image(version, self.head, version)
            self.assertEqual(self.name_the_iso("no"), (f"cairn-{version}.iso", ""))
            self.assertEqual(self.name_the_iso("yes"), (f"test-cairn-{version}.iso", ""))

    def test_reads_only_the_two_labels(self):
        self.name_the_iso("yes")
        self.assertEqual(self.calls(), [LABEL_READ % "version", LABEL_READ % "revision"])

    def test_an_ugly_version_never_reaches_the_name(self):
        for version in UGLY:
            self.image(version, self.head, version)
            self.assertEqual(self.name_the_iso("yes"), ("test-cairn.iso", ""), repr(version))


class NameAndSumTest(Steps):
    def test_the_iso_and_its_checksum_carry_the_name_and_sha256sum_accepts_them(self):
        bootiso = pathlib.Path(self.folder.name) / "output" / "bootiso"
        bootiso.mkdir(parents=True)
        (bootiso / "install.iso").write_bytes(INSTALLER)
        for name in (f"cairn-{VERSION}.iso", f"test-cairn-{VERSION}.iso", "test-cairn.iso"):
            code, stdout, stderr = self.run_steps(
                f"iso={name}\ncd {shlex.quote(str(bootiso))}\nname_and_sum")
            self.assertEqual(code, 0, stderr)
            digest = hashlib.sha256(INSTALLER).hexdigest()
            self.assertEqual(stdout, f"{digest}  {name}\n")
            self.assertEqual(sorted(path.name for path in bootiso.iterdir()),
                             [name, f"{name}.sha256"])
            self.assertEqual((bootiso / f"{name}.sha256").read_text(), f"{digest}  {name}\n")
            checked = subprocess.run(["sha256sum", "--check", f"{name}.sha256"], cwd=bootiso,
                                     capture_output=True, text=True, check=False)
            self.assertEqual(checked.returncode, 0, checked.stderr)
            self.assertEqual(checked.stdout, f"{name}: OK\n")
            # The next round starts from the builder's own name again.
            (bootiso / name).rename(bootiso / "install.iso")
            (bootiso / f"{name}.sha256").unlink()


def can_be_root_of_its_own_namespace():
    """Whether the script can be run as root of a user namespace, which is
    how it passes its own check for sudo here. The person needs a login
    session, as the script asks, and must not be root already."""
    if os.getuid() == 0 or not pathlib.Path(f"/run/user/{os.getuid()}").is_dir():
        return False
    try:
        result = subprocess.run(["unshare", "--user", "--map-root-user", "true"],
                                capture_output=True, timeout=10, check=False)
    except (OSError, subprocess.TimeoutExpired):
        return False
    return result.returncode == 0


@unittest.skipUnless(can_be_root_of_its_own_namespace(),
                     "needs unprivileged user namespaces and a login session")
class WholeRunTest(Steps):
    """The script from its first line to its last, in a checkout that
    holds a copy of it, with stand-ins for all that needs root."""

    def setUp(self):
        super().setUp()
        (self.checkout / "tools").mkdir()
        shutil.copy(SCRIPT, self.checkout / "tools")
        (self.checkout / "cairn.env").write_text(f'IMAGE_NAME="cairn"\nBIB_IMAGE="{BUILDER}"\n')
        self.git("add", ".")
        self.git("commit", "--quiet", "--message=With the script")
        self.head = self.git("rev-parse", "HEAD")
        self.image(VERSION, self.head, VERSION)
        (self.state / "install.iso").write_bytes(INSTALLER)
        self.stand_in("runuser", RUNUSER)
        self.stand_in("chown", CHOWN)
        me = pwd.getpwuid(os.getuid())
        self.sudo = {"SUDO_USER": me.pw_name, "SUDO_UID": str(me.pw_uid),
                     "SUDO_GID": str(me.pw_gid), "WHO": me.pw_name, "WHO_HOME": me.pw_dir,
                     "WHO_UID": str(me.pw_uid)}
        self.out = self.checkout / "output"

    def run_script(self, *arguments):
        """Returns (code, the lines it wrote), the trace left out."""
        result = subprocess.run(
            ["unshare", "--user", "--map-root-user", "bash",
             str(self.checkout / "tools" / "build-iso.sh"), *arguments],
            env=self.env | self.sudo, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT, text=True, check=False)
        return result.returncode, said(result.stdout)

    def assert_built(self, out, name, lines):
        """The folder holds the ISO by its name with a checksum that
        sha256sum accepts, the plan and the log, and nothing else."""
        self.assertEqual(sorted(path.name for path in out.iterdir()),
                         ["bootiso", "build-iso.log", "manifest-anaconda-iso.json"])
        self.assertEqual(sorted(path.name for path in (out / "bootiso").iterdir()),
                         [name, f"{name}.sha256"])
        self.assertEqual((out / "bootiso" / name).read_bytes(), INSTALLER)
        checked = subprocess.run(["sha256sum", "--check", f"{name}.sha256"], cwd=out / "bootiso",
                                 capture_output=True, text=True, check=False)
        self.assertEqual(checked.stdout, f"{name}: OK\n", checked.stderr)
        # The log holds the same last lines as the screen.
        log = said((out / "build-iso.log").read_text())
        self.assertEqual(without_size(log[-len(lines):]), lines)
        me = self.sudo["SUDO_UID"] + ":" + self.sudo["SUDO_GID"]
        self.assertIn(f"chown -R {me} {out}/bootiso {out}/manifest-anaconda-iso.json", self.calls())

    def test_an_iso_to_give_away(self):
        code, lines = self.run_script()
        self.assertEqual(code, 0, lines)
        name = f"cairn-{VERSION}.iso"
        last = [
            "",
            f"The installer is {self.out}/bootiso/{name}, SIZE.",
            f"Built from {IMAGE} ({IMAGE_ID[:12]}) with {self.checkout}/disk_config/iso.toml.",
            f"Cairn version {VERSION}, commit {self.head}.",
        ]
        self.assertEqual(without_size(lines[-4:]), last)
        self.assert_built(self.out, name, last)
        # The image and the checkout are asked about before anything is
        # made, and the builder is asked last.
        calls = self.calls()
        self.assertEqual([call.split(" ")[1] for call in calls],
                         ["image", "image", "run", "image", "image", "create", "cp", "rm", "run",
                          "-R"])
        self.assertEqual(calls[:3],
                         [LABEL_READ % "version", LABEL_READ % "revision", OS_RELEASE_READ])
        self.assertRegex(calls[8], "^podman run --rm --privileged .* "
                         + re.escape(f"{BUILDER} build --type anaconda-iso") + ".* "
                         + re.escape(IMAGE) + "$")

    def test_a_test_iso(self):
        code, lines = self.run_script("--test")
        self.assertEqual(code, 0, lines)
        name = f"test-cairn-{VERSION}.iso"
        last = [
            "",
            "This is a test ISO. It is not one to give away.",
            f"The installer is {self.out}/test/bootiso/{name}, SIZE.",
            f"Built from {IMAGE} ({IMAGE_ID[:12]}) with {self.checkout}/disk_config/iso.toml.",
            f"Cairn version {VERSION}, commit {self.head}.",
        ]
        self.assertEqual(without_size(lines[-5:]), last)
        self.assert_built(self.out / "test", name, last)
        # Nothing went where an ISO to give away goes.
        self.assertEqual([path.name for path in self.out.iterdir()], ["test"])

    def test_a_test_iso_from_an_image_that_says_nothing_and_a_private_config(self):
        self.image("", "", "")
        config = pathlib.Path(self.folder.name) / "private.toml"
        config.write_text("# a test Guardian\n")
        (self.checkout / "notes.txt").write_text("not committed\n")
        code, lines = self.run_script(str(config))
        self.assertEqual(code, 0, lines)
        last = [
            "",
            "This is a test ISO. It is not one to give away.",
            f"The installer is {self.out}/test/bootiso/test-cairn.iso, SIZE.",
            f"Built from {IMAGE} ({IMAGE_ID[:12]}) with {config}.",
            "Cairn version (none), commit (none).",
        ]
        self.assertEqual(without_size(lines[-5:]), last)
        self.assert_built(self.out / "test", "test-cairn.iso", last)

    def test_a_run_that_stops_makes_nothing_and_leaves_the_last_build_alone(self):
        earlier = {"build-iso.log": "the last build\n",
                   "bootiso/cairn-dev.20261101-0a1b2c3.iso": "an older installer\n",
                   "bootiso/cairn-dev.20261101-0a1b2c3.iso.sha256": "its checksum\n"}
        for with_an_earlier_build in (False, True):
            if with_an_earlier_build:
                (self.out / "bootiso").mkdir(parents=True)
                for name, text in earlier.items():
                    (self.out / name).write_text(text)
            (self.state / "calls").unlink(missing_ok=True)
            self.image("", "", "")
            code, lines = self.run_script()
            self.assertEqual(code, 1, lines)
            self.assertEqual(lines[-2:], ["", f"{IMAGE} does not say which version of Cairn it is. "
                                              f"{AGAIN} {TEST_HINT}"])
            # Only the two labels were read.
            self.assertEqual(self.calls(), [LABEL_READ % "version", LABEL_READ % "revision"])
            if with_an_earlier_build:
                found = {str(path.relative_to(self.out)): path.read_text()
                         for path in self.out.rglob("*") if path.is_file()}
                self.assertEqual(found, earlier)
            else:
                self.assertFalse(self.out.exists())

    def test_a_checkout_with_a_change_stops_before_anything_is_made(self):
        (self.checkout / "disk_config" / "iso.toml").write_text("# changed\n")
        code, lines = self.run_script()
        self.assertEqual(code, 1, lines)
        self.assertEqual(lines[-4:-1], ["", " M disk_config/iso.toml", ""])
        self.assertTrue(lines[-1].startswith("This checkout has changes that are not committed"))
        self.assertFalse(self.out.exists())
        self.assertEqual(self.calls(),
                         [LABEL_READ % "version", LABEL_READ % "revision", OS_RELEASE_READ])


class ScriptTest(Steps):
    def test_sourcing_it_runs_nothing(self):
        code, stdout, stderr = self.run_steps("echo loaded")
        self.assertEqual(code, 0, stderr)
        self.assertEqual(stdout, "loaded\n")
        self.assertEqual(self.calls(), [])
        self.assertEqual(said(stderr), [])

    def test_without_sudo_it_says_how_to_run_it(self):
        result = subprocess.run(["bash", str(SCRIPT), "--test"], env={"PATH": "/usr/bin:/bin"},
                                stdin=subprocess.DEVNULL, capture_output=True, text=True,
                                check=False)
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, "")
        self.assertEqual(said(result.stderr),
                         [f"Run this with sudo from your own account: {USAGE}"])

    def test_has_the_licence_line(self):
        self.assertEqual(SCRIPT.read_text().splitlines()[1],
                         "# SPDX-License-Identifier: Apache-2.0")


if __name__ == "__main__":
    unittest.main()

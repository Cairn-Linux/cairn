#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""tools/build-iso.sh's own steps (#327): which image and checkout may
become an ISO to give away, what the ISO is called, and its checksum.

Standard library only. The script runs only when executed, so sourcing it
here defines its steps without asking for root. `podman` is a stand-in
that answers for one image from files in a temporary folder, writes what
it was asked to a log, and refuses any question the script does not ask.
`git` is the real one, in a checkout the test makes, with a home folder
of the test's own for the settings a person might have.

WholeRunTest runs the script from its first line to its last, as root of
a user namespace of its own, with stand-ins for `runuser`, `chown` and
the builder. It checks the order of the steps, who asks for each, and
what is left behind. The real builder, and the real `sudo` and `runuser`,
run only by hand (docs/DEVELOPMENT.md, "Building the installer").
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
TEST_HINT = "For an ISO that is only a test, run this again with --test."
CHANGES = ("This checkout has changes that are not committed, listed above, so the ISO would hold "
           "more than its commit says. If the image was built without them, set them aside. If it "
           f"was built with them, commit them and build the image again. {TEST_HINT}")
NOT_LOOKED_AT = ("Git was told not to look at the files listed above, so nothing says they are "
                 "those of the image's commit. To let git look again, run 'git update-index "
                 "--no-skip-worktree' and then 'git update-index --no-assume-unchanged', each "
                 "with the file's name, and run this again. For a file in external/footpath, run "
                 "the two in that folder, with the name that follows external/footpath/. "
                 f"{TEST_HINT}")
NO_ANSWER = ("Git could not look at this checkout, so nothing says it holds the image's commit "
             "and no more. What git said is above. See that 'git status' works here from your own "
             f"account, and run this again. {TEST_HINT}")
NO_IMAGE = (f"podman could not look at {IMAGE}. What it said is above. If there is no such image, "
            'build it with the command in docs/DEVELOPMENT.md, "Building the image".')
LABEL_READ = ('podman image inspect --format {{index .Labels "org.opencontainers.image.%s"}} '
              + IMAGE_ID)
ID_READ = "podman image inspect --format {{.Id}} " + IMAGE
OS_RELEASE_READ = f"podman run --rm --network=none {IMAGE_ID} cat /usr/lib/os-release"
ROOTS_COPY = (f"Root's copy of {IMAGE} is not the image this run started from, so nothing was "
              "built. If the image was built again while this ran, run this again.")

# Versions the ISO's name must never carry: each could leave the output
# folder, be read as an option, hide the file or break a line of the
# script.
UGLY = [
    "../../etc/passwd", "a/b", "/abs", "dev 1", " dev", "-rf", "--help", ".", "..", ".hidden",
    "_dev", "Dev.1", "dév.1", "dev\n1", "dev\t1", "dev;id", "$(id)", "`id`", "dev*", "dev'1",
    'dev"1', "dev\\1", "a" * 65,
]

# podman as build-iso.sh asks it, for the one image, by its name or its
# id. Each label and the image's os-release are files in $STATE; with no
# such files there is no such image, and it says so as podman does. Root
# and the person share one store, so a copy between them changes
# nothing. With $STATE/another, another build gives the name to the
# image with that id once os-release has been read; the first image
# keeps its id. $STATE/meanwhile, a few lines of sh, runs once when
# root first looks for the image, after the checks and before the copy
# into root's storage, which takes minutes in a real run. The builder
# leaves what bootc-image-builder leaves, bootiso/install.iso and its
# plan, and keeps the config it was given as $STATE/config-given; with
# $STATE/builder-fails it fails as bootc-image-builder does when a
# download fails. It writes down each question, and who asked it: the
# runuser stand-in marks what it starts.
PODMAN = r"""#!/bin/sh
image=localhost/cairn:dev
named=$IMAGE_ID
if [ -e "$STATE/another" ] && grep -qs " cat /usr/lib/os-release$" "$STATE/calls"; then
    named=$(cat "$STATE/another")
fi
# A question about the image names its id, or the name while the name
# stands for it.
ours() { [ "$1" = "$IMAGE_ID" ] || [ "$1 $named" = "$image $IMAGE_ID" ]; }
printf 'podman %s\n' "$*" >> "$STATE/calls"
if [ "${AS_THE_PERSON-}" = yes ]; then who=person; else who=root; fi
printf '%s: podman %s\n' "$who" "$*" >> "$STATE/who"
if [ ! -e "$STATE/version" ]; then
    echo "Error: $image: image not known" >&2
    exit 125
elif [ "$*" = "image inspect --format {{.Id}} $image" ]; then
    if [ "$who" = root ] && [ -e "$STATE/meanwhile" ]; then
        sh "$STATE/meanwhile" > /dev/null
        rm "$STATE/meanwhile"
    fi
    echo "$named"
elif [ $# -eq 5 ] && [ "$1 $2 $3" = "image inspect --format" ] && ours "$5"; then
    case "$4" in
    '{{index .Labels "org.opencontainers.image.version"}}') cat "$STATE/version" ;;
    '{{index .Labels "org.opencontainers.image.revision"}}') cat "$STATE/revision" ;;
    *)
        echo "podman stand-in: not something build-iso.sh reads: $4" >&2
        exit 2
        ;;
    esac
elif [ $# -eq 6 ] && [ "$1 $2 $3 $5 $6" = "run --rm --network=none cat /usr/lib/os-release" ] \
    && ours "$4"; then
    cat "$STATE/os-release"
elif [ "$*" = "save $image" ]; then
    echo "the image $named"
elif [ "$*" = "load" ]; then
    cat > /dev/null
elif [ "$*" = "create $image true" ]; then
    echo container-1
elif [ $# -eq 3 ] && [ "$1 $2" = "cp container-1:/etc/pki/rpm-gpg/." ] && [ -d "$3" ]; then
    :
elif [ "$*" = "rm container-1" ]; then
    echo container-1
elif [ "$1 $2 $3" = "run --rm --privileged" ]; then
    if [ -e "$STATE/builder-fails" ]; then
        echo "error running osbuild: exit status 1" >&2
        exit 1
    fi
    for argument in "$@"; do
        case "$argument" in
        *:/output) work=${argument%:/output} ;;
        *:/config.toml:ro) cp "${argument%:/config.toml:ro}" "$STATE/config-given" ;;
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
# What it starts is marked as the person's.
RUNUSER = r"""#!/bin/sh
if [ $# -lt 9 ] || [ "$1 $2 $3 $4 $5 $6" != "-u $WHO -- env -i PATH=/usr/bin:/bin" ] \
    || [ "$7" != "HOME=$WHO_HOME" ] || [ "$8" != "XDG_RUNTIME_DIR=/run/user/$WHO_UID" ]; then
    echo "runuser stand-in: not how build-iso.sh asks: $*" >&2
    exit 2
fi
shift 8
AS_THE_PERSON=yes
export AS_THE_PERSON
exec "$@"
"""

# A real tool, after a line that says who asked for it. %s is the tool.
WHO_ASKS = r"""#!/bin/sh
if [ "${AS_THE_PERSON-}" = yes ]; then who=person; else who=root; fi
printf '%%s: %%s %%s\n' "$who" "${0##*/}" "$*" >> "$STATE/who"
exec %s "$@"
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
        # The folder as it really is, not as a link in TMPDIR names it:
        # the script's own paths are real ones (pwd -P, realpath).
        self.folder = tempfile.TemporaryDirectory(dir=os.path.realpath(tempfile.gettempdir()))
        work = pathlib.Path(self.folder.name)
        self.state = work / "state"
        self.state.mkdir()
        self.bin = work / "bin"
        self.bin.mkdir()
        self.stand_in("podman", PODMAN)
        self.home = work / "home"
        self.home.mkdir()
        # No setting of the real person's git reaches the test's checkout:
        # a case that needs one writes it in the test's own home. Git
        # looks for a checkout no higher than the test's folder. A UTF-8
        # locale, where [a-z] would take in more than 26 letters, and
        # English, so that sha256sum says OK.
        self.env = {
            "PATH": f"{self.bin}:/usr/bin:/bin", "HOME": str(self.home), "STATE": str(self.state),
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

    def git(self, *arguments, folder=None):
        """git in the checkout, or in `folder`, as somebody with a name.
        A submodule may come from a folder on this computer."""
        return subprocess.run(
            ["git", "-C", str(folder or self.checkout), "-c", "user.name=Test", "-c",
             "user.email=test@example.invalid", "-c", "protocol.file.allow=always", *arguments],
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

    def assert_named(self):
        self.assertEqual(self.name_the_iso(), (f"cairn-{VERSION}.iso", ""))

    def assert_stops(self, words):
        """The script stops, and the last line it writes starts with
        `words` and ends with the way to build a test."""
        name, last = self.name_the_iso()
        self.assertIsNone(name)
        self.assertTrue(last.startswith(words), last)
        self.assertTrue(last.endswith(f" {TEST_HINT}"), last)
        return last

    def assert_stops_with_a_list(self, line, *listed):
        """The script stops, with `listed` above the one line and nothing
        of its trace between them."""
        code, stdout, stderr = self.run_steps("test_iso=no\nname_the_iso\necho not reached")
        self.assertEqual(code, 1, stderr)
        self.assertEqual(stdout, "")
        self.assertEqual(stderr.splitlines()[-(len(listed) + 3):], ["", *listed, "", line])

    def assert_stops_for_changes(self, *listed):
        """The script stops for changes that are not committed, and lists
        them: a changed file as git status does, a new one after `??`."""
        self.assert_stops_with_a_list(CHANGES, *listed)

    def add_footpath(self):
        """Gives the checkout a submodule at external/footpath, as Cairn
        has, with an ignore list of its own, and makes that the image's
        commit. Returns the submodule's folder in the checkout."""
        source = pathlib.Path(self.folder.name) / "footpath"
        source.mkdir()
        self.git("init", "--quiet", "--initial-branch=main", folder=source)
        (source / "a.txt").write_text("one\n")
        (source / ".gitignore").write_text("*.log\n")
        self.git("add", ".", folder=source)
        self.git("commit", "--quiet", "--message=one", folder=source)
        self.git("submodule", "--quiet", "add", str(source), "external/footpath")
        self.git("commit", "--quiet", "--all", "--message=With the submodule")
        self.head = self.git("rev-parse", "HEAD")
        self.image(VERSION, self.head, VERSION)
        self.assert_named()
        return self.checkout / "external" / "footpath"

    def new_file(self, path="system_files/etc/new.conf"):
        """The file nobody remembered to `git add`."""
        (self.checkout / path).parent.mkdir(parents=True, exist_ok=True)
        (self.checkout / path).write_text("not tracked\n")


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


class ShownTest(Steps):
    """A label as the script's last lines show it."""

    def shown(self, label):
        code, stdout, stderr = self.run_steps(f"shown {shlex.quote(label)}")
        self.assertEqual(code, 0, stderr)
        self.assertTrue(stdout.endswith("\n"), repr(stdout))
        return stdout.removesuffix("\n")

    def test_a_plain_label_is_shown_as_it_is(self):
        for label in (VERSION, self.head, "Dev.1", "-n", "-e", "1"):
            self.assertEqual(self.shown(label), label)

    def test_no_label_is_said_in_a_word(self):
        self.assertEqual(self.shown(""), "(none)")

    def test_any_other_label_is_quoted_on_one_line(self):
        for label in ("dev 1", "dev\n1", "dev\x1b[31m1", "\x1b]0;title\x07", "$(id)", "dév.1",
                      "dev'1", "a/b"):
            shown = self.shown(label)
            self.assertNotEqual(shown, label)
            self.assertNotRegex(shown, r"[\x00-\x1f\x7f]", repr(label))
            # The shell reads it back as the label it was.
            read_back = subprocess.run(["bash", "-c", f"printf %s {shown}"], env=self.env,
                                       capture_output=True, check=True).stdout
            self.assertEqual(read_back, label.encode(), repr(label))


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
                          (str(config), str(config)), ("--test", "--test"), ("",),
                          ("--test", "")):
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

    def test_a_folder_is_no_config(self):
        folder = pathlib.Path(self.folder.name) / "a-folder.toml"
        folder.mkdir()
        code, lines, errors = self.read(str(folder))
        self.assertEqual(code, 1)
        self.assertEqual(lines, [])
        self.assertEqual(errors, [f"There is no config at {folder}."])


class ToGiveAwayTest(Steps):
    """An ISO from Cairn's own config, without --test."""

    def test_an_image_and_a_checkout_that_agree_are_named_for_the_version(self):
        self.assert_named()

    def test_it_asks_podman_for_the_id_and_by_it_the_labels_and_os_release(self):
        self.name_the_iso()
        self.assertEqual(self.calls(), [ID_READ, LABEL_READ % "version", LABEL_READ % "revision",
                                        OS_RELEASE_READ])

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
        # Family takes the last IMAGE_VERSION line, also an empty one and
        # one that starts with a space or a tab.
        for line in (f'"{VERSION}"', f"{VERSION}\nIMAGE_VERSION={VERSION}",
                     f"{VERSION}\nIMAGE_VERSION=",
                     f"{VERSION}\n\tIMAGE_VERSION=dev.20261101-0a1b2c3"):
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

    def test_an_ugly_commit_label_stops_and_is_said_on_one_line(self):
        for revision in ("abc\n$(touch made)", "`touch made`", "'; touch made; '", "-rf", "a b",
                         "\x1b]0;title\x07x", "A" * 40):
            self.image(VERSION, revision, VERSION)
            last = self.assert_stops(f"This checkout is at commit {self.head}, but {IMAGE} was "
                                     "built from ")
            self.assertNotRegex(last, r"[\x00-\x1f\x7f]", repr(revision))
            self.assertFalse((self.checkout / "made").exists(), repr(revision))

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
        self.new_file()
        self.assert_stops_for_changes("?? system_files/")

    def test_lists_changed_files_and_then_new_ones(self):
        (self.checkout / "disk_config" / "iso.toml").write_text("# changed\n")
        (self.checkout / "cairn.env").unlink()
        self.new_file()
        self.new_file("notes.txt")
        self.assert_stops_for_changes(" D cairn.env", " M disk_config/iso.toml", "?? notes.txt",
                                      "?? system_files/")

    def test_a_new_files_name_cannot_break_the_line(self):
        self.new_file("new\nline $(id).txt")
        self.assert_stops_for_changes('?? "new\\nline $(id).txt"')

    def test_what_the_images_build_leaves_out_does_not_count(self):
        # A real checkout always has these: the tools' own folder, build
        # folders at the top, inside a folder git tracks and inside a new
        # one, and the last ISO with its log.
        for left_out in (".claude/settings.local.json", ".claude/worktrees/other/cairn.env",
                         "build/release/build.ninja", "disk_config/build/x.o", "build-debug/x.o",
                         "guardian/build/x.o", "output/build-iso.log",
                         "output/test/bootiso/test-cairn.iso", "old.iso",
                         "disk_config/__pycache__/x.pyc", "docs/__pycache__/x.pyc"):
            self.new_file(left_out)
        # git alone, with no list of what to leave out, names them.
        self.assertIn("?? .claude/", self.git("status", "--porcelain").splitlines())
        self.assert_named()

    def test_a_file_the_persons_own_list_hides_still_counts(self):
        # The image's build knows nothing of that list, and would read it.
        ignore = self.home / ".config" / "git" / "ignore"
        ignore.parent.mkdir(parents=True)
        ignore.write_text("*.bak\n")
        self.new_file("cairn.env.bak")
        self.assertEqual(self.git("status", "--porcelain"), "")
        self.assert_stops_for_changes("?? cairn.env.bak")

    def test_stops_where_there_is_no_git_checkout(self):
        bare = pathlib.Path(self.folder.name) / "copied"
        (bare / "disk_config").mkdir(parents=True)
        self.checkout = bare
        self.assert_stops("This folder is not a git checkout, so nothing says its "
                          "disk_config/iso.toml and cairn.env are those of the image's commit. "
                          f"Run this from a checkout of '{self.head}'.")

    def test_an_ugly_version_stops_and_is_said_on_one_line(self):
        for version in UGLY:
            self.image(version, self.head, version)
            name, last = self.name_the_iso()
            self.assertIsNone(name, repr(version))
            self.assertIn("which the ISO's name cannot hold", last, repr(version))
            self.assertIn(" at most 64 characters in all. ", last)
            self.assertTrue(last.startswith(f"{IMAGE} says its version is "), last)
            self.assertTrue(last.endswith(f"{AGAIN} {TEST_HINT}"), last)

    def test_stops_with_one_line_when_the_image_is_not_there(self):
        # A test ISO needs an image too, so the line names no --test.
        for test_iso in ("no", "yes"):
            (self.state / "version").unlink(missing_ok=True)
            (self.state / "calls").unlink(missing_ok=True)
            code, stdout, stderr = self.run_steps(
                f"test_iso={test_iso}\nname_the_iso\necho not reached")
            self.assertEqual(code, 1, stderr)
            self.assertEqual(stdout, "")
            self.assertEqual(said(stderr), [f"Error: {IMAGE}: image not known", "", NO_IMAGE])
            self.assertEqual(stderr.splitlines()[-2:], ["", NO_IMAGE])
            self.assertEqual(self.calls(), [ID_READ])

    def test_stops_with_the_same_line_when_podman_fails_at_the_first_label(self):
        # podman found the image's id but cannot read its label: here a
        # folder stands where the stand-in keeps the label.
        (self.state / "version").unlink()
        (self.state / "version").mkdir()
        for test_iso in ("no", "yes"):
            code, stdout, stderr = self.run_steps(
                f"test_iso={test_iso}\nname_the_iso\necho not reached")
            self.assertEqual(code, 1, stderr)
            self.assertEqual(stdout, "")
            self.assertEqual(stderr.splitlines()[-2:], ["", NO_IMAGE])

    def test_stops_with_the_same_line_when_podman_fails_at_the_second_label(self):
        (self.state / "revision").unlink()
        for test_iso in ("no", "yes"):
            code, stdout, stderr = self.run_steps(
                f"test_iso={test_iso}\nname_the_iso\necho not reached")
            self.assertEqual(code, 1, stderr)
            self.assertEqual(stdout, "")
            self.assertEqual(stderr.splitlines()[-2:], ["", NO_IMAGE])

    def test_stops_when_os_release_cannot_be_read(self):
        # podman's own failure is not taken for an os-release with no
        # version in it.
        (self.state / "os-release").unlink()
        last = self.assert_stops(f"podman could not read os-release in {IMAGE}, so nothing says "
                                 "which version Family's About page would show. What podman said "
                                 "is above.")
        self.assertNotIn("os-release names no version", last)

    def test_nothing_runs_after_the_line_that_stops_it(self):
        self.image("", "", "")
        code, stdout, stderr = self.run_steps("test_iso=no\nname_the_iso\necho not reached")
        self.assertEqual(code, 1)
        self.assertEqual(stdout, "")
        self.assertEqual(stderr.splitlines()[-1],
                         f"{IMAGE} does not say which version of Cairn it is. {AGAIN} {TEST_HINT}")
        # It stopped before it looked inside the image or at the checkout.
        self.assertEqual(self.calls(), [ID_READ, LABEL_READ % "version", LABEL_READ % "revision"])


class WhatGitWouldPassOverTest(Steps):
    """Changes that plain `git status` does not show, by a setting of the
    person's own, by an ignore list or by a mark on a file, in the
    checkout and inside its submodule. The image's build reads them all
    the same, so each one stops an ISO to give away."""

    def person_sets(self, text):
        (self.home / ".gitconfig").write_text(text)

    def test_a_new_file_counts_when_git_is_set_to_show_none(self):
        self.new_file()
        for where in ("the person's own settings", "the checkout's"):
            if where == "the checkout's":
                (self.home / ".gitconfig").unlink()
                self.git("config", "status.showUntrackedFiles", "no")
            else:
                self.person_sets("[status]\n\tshowUntrackedFiles = no\n")
            self.assertEqual(self.git("status", "--porcelain"), "", where)
            self.assert_stops_for_changes("?? system_files/")

    def test_a_new_file_gitignore_hides_still_counts(self):
        (self.checkout / ".gitignore").write_text("dist/\n")
        self.git("add", ".gitignore")
        self.git("commit", "--quiet", "--message=An ignore list")
        self.head = self.git("rev-parse", "HEAD")
        self.image(VERSION, self.head, VERSION)
        self.assert_named()
        self.new_file("system_files/dist/new.conf")
        self.assertEqual(self.git("status", "--porcelain"), "")
        self.assert_stops_for_changes("?? system_files/")

    def test_a_new_file_the_checkouts_own_exclude_list_hides_still_counts(self):
        exclude = self.checkout / ".git" / "info" / "exclude"
        exclude.parent.mkdir(exist_ok=True)
        exclude.write_text("new.conf\n")
        self.new_file()
        self.assertEqual(self.git("status", "--porcelain"), "")
        self.assert_stops_for_changes("?? system_files/")

    def test_a_new_file_named_like_a_build_folder_still_counts(self):
        # The image's build would leave this one out: podman takes
        # `**/output/` for a file of that name too, and git does not. The
        # script stops for it all the same, which errs on the safe side.
        self.new_file("disk_config/output")
        self.assert_stops_for_changes("?? disk_config/output")

    def test_stops_for_a_file_git_was_told_not_to_look_at(self):
        # A known way to keep a private change out of git's sight, here
        # on the two files that go into the ISO itself.
        for flag, path, text in (
                ("--skip-worktree", "disk_config/iso.toml", "# changed: a test Guardian\n"),
                ("--assume-unchanged", "cairn.env", 'IMAGE_NAME="cairn"\nBIB_IMAGE="another"\n')):
            self.git("update-index", flag, path)
            (self.checkout / path).write_text(text)
            self.assertEqual(self.git("status", "--porcelain"), "", flag)
            self.assert_stops_with_a_list(NOT_LOOKED_AT, path)
            # The way back that the line gives: two commands, because one
            # command with both flags takes back only the second mark.
            self.git("update-index", "--no-skip-worktree", path)
            self.git("update-index", "--no-assume-unchanged", path)
            self.assert_stops_for_changes(f" M {path}")
            self.git("checkout", "--", path)
            self.assert_named()

    def test_stops_for_such_a_file_though_it_has_not_changed(self):
        # Nothing says it is the commit's while git does not look.
        self.git("update-index", "--skip-worktree", "cairn.env")
        self.assert_stops_with_a_list(NOT_LOOKED_AT, "cairn.env")

    def test_names_such_files_before_it_lists_changes(self):
        self.git("update-index", "--assume-unchanged", "cairn.env")
        (self.checkout / "disk_config" / "iso.toml").write_text("# changed\n")
        self.assert_stops_with_a_list(NOT_LOOKED_AT, "cairn.env")

    def test_a_changed_file_mode_counts_when_git_is_set_not_to_compare_modes(self):
        self.git("config", "core.fileMode", "false")
        (self.checkout / "cairn.env").chmod(0o755)
        self.assertEqual(self.git("status", "--porcelain"), "")
        self.assert_stops_for_changes(" M cairn.env")

    def test_stops_for_a_change_inside_the_submodule(self):
        inner = self.add_footpath()
        (inner / "new.txt").write_text("not tracked\n")
        self.assert_stops_for_changes(" M external/footpath")
        (inner / "new.txt").unlink()
        (inner / "a.txt").write_text("two\n")
        self.assert_stops_for_changes(" M external/footpath")
        # Its own commit, which this checkout's commit does not name.
        self.git("commit", "--quiet", "--all", "--message=two", folder=inner)
        self.assert_stops_for_changes(" M external/footpath")

    def test_the_submodule_counts_when_git_is_set_to_pass_submodules_over(self):
        inner = self.add_footpath()
        (inner / "a.txt").write_text("two\n")
        self.person_sets("[diff]\n\tignoreSubmodules = all\n")
        self.assertEqual(self.git("status", "--porcelain"), "")
        self.assert_stops_for_changes(" M external/footpath")
        (self.home / ".gitconfig").unlink()
        self.git("config", "submodule.external/footpath.ignore", "all")
        self.assertEqual(self.git("status", "--porcelain"), "")
        self.assert_stops_for_changes(" M external/footpath")

    def test_a_new_file_in_the_submodule_counts_when_git_is_set_to_show_none(self):
        # The submodule's own git status reads the person's settings too.
        inner = self.add_footpath()
        (inner / "new.txt").write_text("not tracked\n")
        self.person_sets("[status]\n\tshowUntrackedFiles = no\n")
        self.assertEqual(self.git("status", "--porcelain"), "")
        self.assert_stops_for_changes(" M external/footpath")

    def test_a_file_in_the_submodule_the_persons_own_list_hides_still_counts(self):
        # There too the build's list stands in for the person's own.
        inner = self.add_footpath()
        ignore = self.home / ".config" / "git" / "ignore"
        ignore.parent.mkdir(parents=True)
        ignore.write_text("*.bak\n")
        (inner / "a.txt.bak").write_text("an older one\n")
        self.assertEqual(self.git("status", "--porcelain"), "")
        self.assert_stops_for_changes(" M external/footpath")

    def test_stops_for_a_file_in_the_submodule_git_was_told_not_to_look_at(self):
        inner = self.add_footpath()
        self.git("update-index", "--skip-worktree", "a.txt", folder=inner)
        (inner / "a.txt").write_text("two\n")
        self.assertEqual(self.git("status", "--porcelain"), "")
        self.assert_stops_with_a_list(NOT_LOOKED_AT, "external/footpath/a.txt")
        # The way back that the line gives for such a file: in the
        # submodule's folder, with its name there. From the top, git
        # cannot find the file to take its mark back.
        with self.assertRaises(subprocess.CalledProcessError):
            self.git("update-index", "--no-skip-worktree", "external/footpath/a.txt")
        self.git("update-index", "--no-skip-worktree", "a.txt", folder=inner)
        self.git("update-index", "--no-assume-unchanged", "a.txt", folder=inner)
        self.assert_stops_for_changes(" M external/footpath")
        self.git("checkout", "--", "a.txt", folder=inner)
        self.assert_named()

    def test_such_a_file_counts_when_git_takes_the_submodule_as_not_active(self):
        # Its files stay, and the image's build reads them, but plain
        # ls-files looks only inside a submodule git takes as active. The
        # script names Footpath as Cairn's .gitmodules does.
        self.assertIn('[submodule "external/footpath"]', (REPO / ".gitmodules").read_text())
        inner = self.add_footpath()
        self.git("update-index", "--assume-unchanged", "a.txt", folder=inner)
        (inner / "a.txt").write_text("two\n")
        # Set so, or with no address for it, as when it was cloned by hand.
        for setting in (("submodule.external/footpath.active", "false"),
                        ("--unset", "submodule.external/footpath.url")):
            self.git("config", "--unset-all", "submodule.external/footpath.active")
            self.git("config", *setting)
            self.assertEqual(self.git("ls-files", "-v", "--recurse-submodules").splitlines()[-1],
                             "H external/footpath")
            self.assert_stops_with_a_list(NOT_LOOKED_AT, "external/footpath/a.txt")


class GitCannotAnswerTest(Steps):
    """A failure of git is never taken for a checkout with no changes.
    The script asks git four things. Each case breaks the checkout so
    that another of the four is the first git cannot answer, and each
    ends in git's own words and then the one line."""

    def assert_git_fails(self, words):
        code, stdout, stderr = self.run_steps("test_iso=no\nname_the_iso\necho not reached")
        self.assertEqual(code, 1, stderr)
        self.assertEqual(stdout, "")
        self.assertEqual(stderr.splitlines()[-2:], ["", NO_ANSWER])
        self.assertEqual([line for line in said(stderr) if line.startswith("fatal: ")], [words])

    def test_git_cannot_name_a_commit(self):
        (self.checkout / ".git").rename(self.checkout / "was.git")
        self.git("init", "--quiet", "--initial-branch=main")
        self.assert_git_fails("fatal: ambiguous argument 'HEAD': unknown revision or path not in "
                              "the working tree.")

    def test_git_cannot_read_its_index(self):
        (self.checkout / ".git" / "index").write_bytes(b"not an index\n")
        self.assert_git_fails("fatal: .git/index: index file smaller than expected")

    def test_git_cannot_look_into_the_submodule(self):
        inner = self.add_footpath()
        (inner / ".git").write_text("gitdir: /nowhere\n")
        self.assert_git_fails("fatal: gitfile does not point to a valid repository: "
                              "external/footpath/.git")

    def test_the_builds_list_is_gone(self):
        (self.checkout / ".containerignore").unlink()
        self.assert_git_fails(f"fatal: cannot use {self.checkout}/.containerignore as an exclude "
                              "file")

    def test_there_is_no_git_to_ask(self):
        # A checkout, and no git: only the tools the steps use besides
        # it. The folder is not called something it is not.
        tools = pathlib.Path(self.folder.name) / "tools-without-git"
        tools.mkdir()
        for tool in ("bash", "cat", "sed"):
            (tools / tool).symlink_to(shutil.which(tool, path="/usr/bin:/bin"))
        self.env["PATH"] = f"{self.bin}:{tools}"
        self.assertEqual(self.assert_stops("Git could not look at this checkout"), NO_ANSWER)


class KnownMissesTest(Steps):
    """What the look at the checkout passes over although the image's
    build would read it. docs/DEVELOPMENT.md, "Building the installer",
    names each one; a case that fails here means that list has changed."""

    def test_a_claude_folder_below_the_top_is_passed_over(self):
        # podman reads `.claude/` in .containerignore as the top folder
        # only, and git as one at any depth. If that line changes, this
        # case and the docs' sentence go.
        self.assertIn(".claude/", (REPO / ".containerignore").read_text().splitlines())
        self.new_file("disk_config/.claude/new.conf")
        self.assert_named()

    def test_a_new_file_the_submodules_own_lists_hide_is_passed_over(self):
        # Inside the submodule git status asks, and it reads the
        # submodule's own .gitignore and info/exclude.
        inner = self.add_footpath()
        (inner / "run.log").write_text("not tracked\n")
        self.assert_named()
        exclude = self.checkout / ".git" / "modules" / "external" / "footpath" / "info" / "exclude"
        exclude.parent.mkdir(exist_ok=True)
        exclude.write_text("*.conf\n")
        (inner / "new.conf").write_text("not tracked\n")
        self.assert_named()

    def test_an_empty_new_folder_is_passed_over(self):
        # The image's build would make the folder in the image, also one
        # that holds only what the build leaves out. Nothing is in it.
        (self.checkout / "disk_config" / "empty.d").mkdir()
        self.new_file("scratch/only.pyc")
        self.assert_named()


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

    def test_reads_only_the_id_and_the_two_labels(self):
        self.name_the_iso("yes")
        self.assertEqual(self.calls(), [ID_READ, LABEL_READ % "version", LABEL_READ % "revision"])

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
                                     env=self.env, capture_output=True, text=True, check=False)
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
        self.raw = []

    def run_script(self, *arguments, script=None):
        """Returns (code, the lines it wrote), the trace left out. Every
        line, the trace too, is kept in self.raw."""
        result = subprocess.run(
            ["unshare", "--user", "--map-root-user", "bash",
             str(script or self.checkout / "tools" / "build-iso.sh"), *arguments],
            env=self.env | self.sudo, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT, text=True, check=False)
        self.raw = result.stdout.splitlines()
        return result.returncode, said(result.stdout)

    def held(self, folder):
        return sorted(path.name for path in folder.iterdir())

    def assert_built(self, out, name, lines):
        """The folder holds the ISO by its name with a checksum that
        sha256sum accepts, the plan and the log, and nothing else."""
        self.assertEqual(self.held(out), ["bootiso", "build-iso.log", "manifest-anaconda-iso.json"])
        self.assertEqual(self.held(out / "bootiso"), [name, f"{name}.sha256"])
        self.assertEqual((out / "bootiso" / name).read_bytes(), INSTALLER)
        checked = subprocess.run(["sha256sum", "--check", f"{name}.sha256"], cwd=out / "bootiso",
                                 env=self.env, capture_output=True, text=True, check=False)
        self.assertEqual(checked.stdout, f"{name}: OK\n", checked.stderr)
        # The log holds the same last lines as the screen.
        log = said((out / "build-iso.log").read_text())
        self.assertEqual(without_size(log[-len(lines):]), lines)
        me = self.sudo["SUDO_UID"] + ":" + self.sudo["SUDO_GID"]
        self.assertIn(f"chown -R {me} {out}/bootiso {out}/manifest-anaconda-iso.json", self.calls())

    def last_lines_to_give_away(self, version=VERSION):
        return [
            "",
            f"The installer is {self.out}/bootiso/cairn-{version}.iso, SIZE.",
            f"Built from {IMAGE} ({IMAGE_ID[:12]}) with {self.checkout}/disk_config/iso.toml.",
            f"Cairn version {version}, commit {self.head}.",
        ]

    def test_an_iso_to_give_away(self):
        code, lines = self.run_script()
        self.assertEqual(code, 0, lines)
        last = self.last_lines_to_give_away()
        self.assertEqual(without_size(lines[-4:]), last)
        self.assert_built(self.out, f"cairn-{VERSION}.iso", last)
        # The image and the checkout are asked about before anything is
        # made, and the builder is asked last.
        calls = self.calls()
        self.assertEqual([call.split(" ")[1] for call in calls],
                         ["image", "image", "image", "run", "image", "create", "cp", "rm", "run",
                          "-R"])
        self.assertEqual(calls[:5], [ID_READ, LABEL_READ % "version", LABEL_READ % "revision",
                                     OS_RELEASE_READ, ID_READ])
        self.assertRegex(calls[8], "^podman run --rm --privileged .* "
                         + re.escape(f"{BUILDER} build --type anaconda-iso") + ".* "
                         + re.escape(IMAGE) + "$")

    def test_each_step_is_asked_by_the_one_who_should(self):
        # Root's storage may still hold the last build's image, and what
        # root makes in the checkout the person cannot remove. So the
        # person reads the image and the checkout and names the ISO, and
        # root only copies, builds and hands over.
        for tool in ("git", "mkdir", "touch", "mktemp", "mv", "sha256sum", "tee"):
            self.stand_in(tool, WHO_ASKS % shlex.quote(shutil.which(tool, path="/usr/bin:/bin")))
        code, lines = self.run_script()
        self.assertEqual(code, 0, lines)
        asked = (self.state / "who").read_text().splitlines()
        name = f"cairn-{VERSION}.iso"

        def times(who, start):
            return len([line for line in asked if line.startswith(f"{who}: {start}")])

        only_the_person = {
            'podman image inspect --format {{index .Labels "': 2, OS_RELEASE_READ: 1,
            f"git -C {self.checkout} rev-parse HEAD": 1,
            f"git -C {self.checkout} -c submodule.external/footpath.active=true ls-files -v ": 1,
            f"git -C {self.checkout} ls-files --others ": 1,
            f"git -C {self.checkout} -c core.excludesFile=": 1,
            f"git -C {self.checkout} cat-file blob {self.head}:disk_config/iso.toml": 1,
            "git ": 5,
            f"mkdir -p {self.out}": 1, f"touch {self.out}/build-iso.log": 1,
            f"mktemp -d -p {self.out} ": 3, f"mv install.iso {name}": 1,
            f"sha256sum {name}": 1, f"tee {name}.sha256": 1,
        }
        for start, count in only_the_person.items():
            self.assertEqual((times("person", start), times("root", start)), (count, 0), start)
        # Each reads the image's id in their own storage, and the rest is
        # root's: the keys, the builder, and the log of the whole run.
        self.assertEqual((times("person", ID_READ), times("root", ID_READ)), (1, 1))
        only_root = (f"podman create {IMAGE} true", "podman cp container-1:",
                     "podman rm container-1", "podman run --rm --privileged ",
                     f"tee {self.out}/build-iso.log")
        for start in only_root:
            self.assertEqual((times("person", start), times("root", start)), (0, 1), start)

    def test_an_image_built_again_after_the_checks_is_not_built(self):
        # Another `podman build -t localhost/cairn:dev` ends just after the
        # checks, so the name now stands for an image nobody checked.
        (self.state / "another").write_text("f" * 64 + "\n")
        code, lines = self.run_script()
        self.assertEqual(code, 1, lines)
        self.assertEqual(self.raw[-2:], ["", ROOTS_COPY])
        self.assertIn("podman save localhost/cairn:dev", self.calls())
        self.assertEqual([call for call in self.calls() if " --privileged " in call], [])
        self.assertEqual(self.held(self.out), ["build-iso.log"])

    def test_a_change_to_the_config_after_the_checks_does_not_reach_the_iso(self):
        # The builder starts minutes after the checks, once the image is in
        # root's storage. A test Guardian saved over Cairn's own config in
        # the meantime must not reach an ISO to give away.
        own = self.checkout / "disk_config" / "iso.toml"
        (self.state / "meanwhile").write_text(
            f"echo '# a test Guardian' > {shlex.quote(str(own))}\n")
        code, lines = self.run_script()
        self.assertEqual(code, 0, lines)
        self.assertEqual(own.read_text(), "# a test Guardian\n")
        self.assertEqual((self.state / "config-given").read_text(), "# Cairn's own\n")
        self.assert_built(self.out, f"cairn-{VERSION}.iso", self.last_lines_to_give_away())

    def test_a_second_build_takes_the_place_of_the_first(self):
        # The first run leaves output/ in the checkout. The next must not
        # take that for a change, and each folder holds one ISO.
        pair = [f"cairn-{VERSION}.iso", f"cairn-{VERSION}.iso.sha256"]
        for _ in range(2):
            code, lines = self.run_script()
            self.assertEqual(code, 0, lines)
            self.assertEqual(self.held(self.out / "bootiso"), pair)
        # A test in between leaves the one to give away alone.
        code, lines = self.run_script("--test")
        self.assertEqual(code, 0, lines)
        self.assertEqual(self.held(self.out / "bootiso"), pair)
        self.assertEqual(self.held(self.out / "test" / "bootiso"),
                         [f"test-cairn-{VERSION}.iso", f"test-cairn-{VERSION}.iso.sha256"])
        code, lines = self.run_script()
        self.assertEqual(code, 0, lines)
        self.assertEqual(self.held(self.out / "bootiso"), pair)
        self.assertEqual(without_size(lines[-4:]), self.last_lines_to_give_away())

    def test_a_new_version_takes_the_place_of_the_old_iso(self):
        code, lines = self.run_script()
        self.assertEqual(code, 0, lines)
        newer = "dev.20261209-0000000"
        self.image(newer, self.head, newer)
        code, lines = self.run_script()
        self.assertEqual(code, 0, lines)
        last = self.last_lines_to_give_away(newer)
        self.assertEqual(without_size(lines[-4:]), last)
        self.assert_built(self.out, f"cairn-{newer}.iso", last)

    def test_the_checkout_reached_through_a_link_is_still_cairns_own(self):
        # /home is a link on some systems. Started by a path through a
        # link, the script must not take Cairn's own config for a private
        # one and quietly build a test.
        link = pathlib.Path(self.folder.name) / "link-to-checkout"
        link.symlink_to(self.checkout)
        code, lines = self.run_script(script=link / "tools" / "build-iso.sh")
        self.assertEqual(code, 0, lines)
        last = self.last_lines_to_give_away()
        self.assertEqual(without_size(lines[-4:]), last)
        self.assertNotIn("This is a test ISO. It is not one to give away.", lines)
        self.assert_built(self.out, f"cairn-{VERSION}.iso", last)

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
        # A test ISO is given the config it was asked for.
        self.assertEqual((self.state / "config-given").read_text(), "# a test Guardian\n")

    def test_a_test_iso_shows_ugly_labels_quoted(self):
        # A test is built whatever the labels hold. Nothing in them
        # reaches the last lines or the log raw, or adds a line. The log
        # holds the trace of every step after the labels were read.
        self.image("dev\x1b[31m1\nsecond line", "abc\x1b]0;title\x07\nmore", "")
        code, lines = self.run_script("--test")
        self.assertEqual(code, 0, lines)
        last = lines[-5:]
        self.assertEqual(without_size(last[:4]), [
            "",
            "This is a test ISO. It is not one to give away.",
            f"The installer is {self.out}/test/bootiso/test-cairn.iso, SIZE.",
            f"Built from {IMAGE} ({IMAGE_ID[:12]}) with {self.checkout}/disk_config/iso.toml.",
        ])
        self.assertTrue(last[4].startswith("Cairn version $'dev"), last[4])
        self.assertIn("second line', commit $'abc", last[4])
        for line in last + (self.out / "test" / "build-iso.log").read_text().splitlines():
            self.assertNotRegex(line, r"[\x00-\x1f\x7f]")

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
            # Only the id and the two labels were read.
            self.assertEqual(self.calls(),
                             [ID_READ, LABEL_READ % "version", LABEL_READ % "revision"])
            if with_an_earlier_build:
                found = {str(path.relative_to(self.out)): path.read_text()
                         for path in self.out.rglob("*") if path.is_file()}
                self.assertEqual(found, earlier)
            else:
                self.assertFalse(self.out.exists())

    def test_a_build_whose_builder_fails_leaves_the_last_iso(self):
        code, lines = self.run_script()
        self.assertEqual(code, 0, lines)
        bootiso = self.out / "bootiso"
        last_build = {path.name: path.read_bytes() for path in bootiso.iterdir()}
        newer = "dev.20261209-0000000"
        self.image(newer, self.head, newer)
        (self.state / "builder-fails").touch()
        code, lines = self.run_script()
        self.assertEqual(code, 1, lines)
        self.assertEqual(lines[-1], "error running osbuild: exit status 1")
        # The builder's folders are gone, and the last ISO is as it was.
        self.assertEqual(self.held(self.out),
                         ["bootiso", "build-iso.log", "manifest-anaconda-iso.json"])
        self.assertEqual({path.name: path.read_bytes() for path in bootiso.iterdir()}, last_build)

    def test_a_checkout_with_a_change_stops_before_anything_is_made(self):
        (self.checkout / "disk_config" / "iso.toml").write_text("# changed\n")
        code, lines = self.run_script()
        self.assertEqual(code, 1, lines)
        # The list and the line are the last things on the screen, with
        # nothing of the trace among them.
        self.assertEqual(self.raw[-4:], ["", " M disk_config/iso.toml", "", CHANGES])
        self.assertFalse(self.out.exists())
        self.assertEqual(self.calls(), [ID_READ, LABEL_READ % "version", LABEL_READ % "revision",
                                        OS_RELEASE_READ])

    def test_no_image_stops_with_one_line_before_anything_is_made(self):
        (self.state / "version").unlink()
        for arguments in ((), ("--test",)):
            code, lines = self.run_script(*arguments)
            self.assertEqual(code, 1, lines)
            self.assertEqual(lines[-3:], [f"Error: {IMAGE}: image not known", "", NO_IMAGE])
            self.assertEqual(self.raw[-2:], ["", NO_IMAGE])
            self.assertFalse(self.out.exists())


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

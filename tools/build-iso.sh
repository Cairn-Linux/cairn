#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
#
# Builds Cairn's installer ISO from the image in your own podman storage
# (ADR-0038, slice 6). Run it from your own account with sudo:
#
#   sudo tools/build-iso.sh                    # disk_config/iso.toml
#   sudo tools/build-iso.sh /path/to/test.toml # a private test config
#   sudo tools/build-iso.sh --test             # a test, from any image
#
# bootc-image-builder needs rootful podman, so this asks for root once and
# does every step itself. It stands in for image-template's
# `just build-iso` until P1-3 adopts that Justfile, and runs
# bootc-image-builder with the same flags. docs/DEVELOPMENT.md,
# "Building the installer", says what it prints and how long it takes.
#
# The ISO is named for the Cairn it holds, cairn-<version>.iso, so two
# sticks can be told apart by their file (#327). An ISO to give away is
# built only when the image and this checkout can stand behind that
# name: check_image and check_checkout below say how. A test ISO is
# built from anything, and its name starts with test.

set -ouex pipefail

usage="sudo tools/build-iso.sh [--test] [config.toml]"

# Whether a version may go into a file name: what os-release(5) allows in
# IMAGE_VERSION, as build_files/image-version.sh checks it, and a letter
# or a digit first. The image's label is whatever `podman build --label`
# was given, so this keeps a slash, a space, a dash at the start and a
# name made of dots out of the ISO's name.
fits_a_file_name() {
    # [a-z] means the 26 letters only in the C locale.
    local LC_ALL=C
    [[ $1 =~ ^[a-z0-9][a-z0-9._-]{0,63}$ ]]
}

# A label as the last lines show it. A test ISO is built whatever the
# image's labels hold, so one that is more than letters, digits, '.',
# '_' and '-' is shown quoted, on one line, as the stops show it. No
# newline or escape in a label reaches those lines or the log. The
# trace of the steps that read the labels shows a label as it is, on
# the screen only, before the log starts.
shown() {
    local LC_ALL=C
    if [[ -z $1 ]]; then
        echo "(none)"
    elif [[ $1 =~ ^[A-Za-z0-9._-]+$ ]]; then
        printf '%s\n' "$1"
    else
        printf '%s\n' "${1@Q}"
    fi
}

# Reads the command line into test_iso, config and out, and stops on
# anything it does not know.
read_arguments() {
    test_iso=no
    if [[ ${1:-} == --test ]]; then
        test_iso=yes
        shift
    fi
    # An empty word where the config goes is a mistake, not a way to ask
    # for Cairn's own.
    if [[ $# -gt 1 || ${1:-} == -* || ($# -eq 1 && -z ${1-}) ]]; then
        echo "Usage: ${usage}" >&2
        exit 1
    fi

    config=$(realpath "${1:-disk_config/iso.toml}")
    if [[ ! -f ${config} || ! -r ${config} ]]; then
        echo "There is no config at ${config}." >&2
        exit 1
    fi

    # Only Cairn's own config makes an ISO to give away. Any other can
    # hold a password and a key, so its ISO is a test whether or not
    # --test was given. A test ISO goes in a folder of its own, so it is
    # never taken for one to give away and never takes its place.
    if [[ ${config} != "${checkout}/disk_config/iso.toml" ]]; then
        test_iso=yes
    fi
    if [[ ${test_iso} == yes ]]; then
        out="${checkout}/output/test"
    else
        out="${checkout}/output"
    fi
}

# Stops the run with one line that says why, and what to do. The trace
# goes off first, so that line is the last thing on the screen.
stop() {
    set +x
    echo >&2
    echo "$*" >&2
    exit 1
}

# Stops the run with one line that says why this ISO is not one to give
# away, and what to do.
refuse() {
    stop "$* For an ISO that is only a test, run this again with --test."
}

# As refuse, with a list above the line. The trace goes off before the
# list, so nothing stands between the two.
refuse_for() {
    set +x
    echo >&2
    printf '%s\n' "$1" >&2
    refuse "$2"
}

# Stops the run unless the image says which Cairn it is. Whoever gets the
# ISO finds its version in the file's name and on Family's About page,
# and the maintainer looks up its commit, so each has to be there and the
# two versions have to agree. The label is the version `bootc status`
# shows; the About page reads IMAGE_VERSION in the image's own
# os-release, which image-version.sh writes bare.
check_image() {
    local again="Build the image again with the command in docs/DEVELOPMENT.md, \"Building the image\"."
    [[ -n ${version} ]] ||
        refuse "${image} does not say which version of Cairn it is. ${again}"
    fits_a_file_name "${version}" ||
        refuse "${image} says its version is ${version@Q}, which the ISO's name cannot hold: a version starts with a lower-case letter or a digit and goes on with lower-case letters, digits, '.', '_' and '-', at most 64 characters in all. ${again}"
    [[ -n ${revision} ]] ||
        refuse "${image} does not say which commit it was built from. ${again}"

    # Every IMAGE_VERSION line is kept whole, an indented one too, since
    # Family reads them all and the last one wins. A second line, even an
    # empty one, then stays in os_version, which is not the label's.
    local os_lines os_version
    os_lines=$(as_user podman run --rm --network=none "${image_id}" cat /usr/lib/os-release | sed -n '/^[[:space:]]*IMAGE_VERSION=/p') ||
        refuse "podman could not read os-release in ${image}, so nothing says which version Family's About page would show. What podman said is above."
    os_version=${os_lines#IMAGE_VERSION=}
    [[ -n ${os_version} ]] ||
        refuse "${image} is labelled version ${version}, but its os-release names no version, so Family's About page would show none. ${again}"
    [[ ${os_version} == "${version}" ]] ||
        refuse "${image} is labelled version ${version}, but its os-release says ${os_version@Q}, which is what Family's About page would show. ${again} If they still differ, add --no-cache to that command."
}

# Stops the run unless this checkout is at the image's commit and, as far
# as git can say, holds nothing more: no file git was told not to look
# at, no change to a file git tracks, and no new file that the image's
# build would be given. Its disk_config/iso.toml and cairn.env go into
# the ISO, so they must be that commit's.
#
# The image cannot say whether its checkout had changes when it was
# built, so this looks at the checkout as it is now. It cannot see a
# change that was there at the build and is gone since, or an image
# built from another checkout. docs/DEVELOPMENT.md, "Building the
# installer", lists what else it misses.
check_checkout() {
    local head unseen tracked new changes
    local no_answer="Git could not look at this checkout, so nothing says it holds the image's commit and no more. What git said is above. See that 'git status' works here from your own account, and run this again."
    [[ -e ${checkout}/.git ]] ||
        refuse "This folder is not a git checkout, so nothing says its disk_config/iso.toml and cairn.env are those of the image's commit. Run this from a checkout of ${revision@Q}."
    head=$(as_user git -C "${checkout}" rev-parse HEAD) ||
        refuse "${no_answer}"
    [[ ${head} == "${revision}" ]] ||
        refuse "This checkout is at commit ${head}, but ${image} was built from ${revision@Q}. Check out that commit, or build the image again from this checkout."

    # A file marked skip-worktree or assume-unchanged can differ from the
    # commit without git status saying so. ls-files -v tags the first
    # with S and the second with a lower-case letter, also inside the
    # submodule. It looks inside only a submodule git takes as active,
    # and a setting, or no address for it, can take Footpath as not
    # active while its files stay, so -c sets that back too.
    unseen=$(as_user git -C "${checkout}" -c submodule.external/footpath.active=true ls-files -v --recurse-submodules | sed -n 's/^[[:lower:]S] //p') ||
        refuse "${no_answer}"
    if [[ -n ${unseen} ]]; then
        refuse_for "${unseen}" "Git was told not to look at the files listed above, so nothing says they are those of the image's commit. To let git look again, run 'git update-index --no-skip-worktree' and then 'git update-index --no-assume-unchanged', each with the file's name, and run this again. For a file in external/footpath, run the two in that folder, with the name that follows external/footpath/."
    fi

    # Changes to what git tracks, and to the submodule. git status answers
    # by the person's own settings, and three of them make it pass a
    # change over: new files not shown, which hides a new file inside the
    # submodule, submodules not looked into, and file modes not compared.
    # Each is set back. The settings given with -c reach the submodule's
    # own git status, where a flag would not; .containerignore goes with
    # them, so that there too the list of the image's build stands in for
    # the person's own.
    #
    # The next read finds this checkout's new files better, so the lines
    # for them are dropped here. sed does it and not grep: grep fails
    # when it lets no line through, and excusing that would excuse a
    # failure of git too.
    tracked=$(as_user git -C "${checkout}" -c core.excludesFile="${checkout}/.containerignore" -c status.showUntrackedFiles=normal -c core.fileMode=true status --porcelain --ignore-submodules=none | sed '/^?? /d') ||
        refuse "${no_answer}"

    # New files, by .containerignore and by no other list. That is what
    # the image's build leaves out, so .claude/ and build folders do not
    # count. The build knows nothing of .gitignore or of the person's own
    # lists, so a file that only those hide still counts. A new folder
    # is named whole, and one that holds no file that counts is passed
    # over.
    new=$(as_user git -C "${checkout}" ls-files --others --directory --no-empty-directory --exclude-from="${checkout}/.containerignore" | sed 's/^/?? /') ||
        refuse "${no_answer}"

    changes=$(printf '%s\n' "${tracked}" "${new}" | sed '/^$/d')
    if [[ -n ${changes} ]]; then
        refuse_for "${changes}" "This checkout has changes that are not committed, listed above, so the ISO would hold more than its commit says. If the image was built without them, set them aside. If it was built with them, commit them and build the image again."
    fi
}

# Decides the ISO's file name, in iso. An ISO to give away is named
# cairn-<version>.iso, once the image and the checkout have passed their
# checks. A test's name starts with test, which the name of one to give
# away never does, whatever its version; it carries the version only
# when one fits.
name_the_iso() {
    # Which Cairn the installer holds: the version and commit the image
    # was built with (docs/DEVELOPMENT.md, "Building the image"). A plain
    # podman build leaves both empty. With no image there is nothing to
    # build from, test or not.
    #
    # Another build can give the name to another image while this runs.
    # So the name is read once, for the image's id, and the labels and
    # os-release are read by that id. Root's copy must be that image too.
    local no_image="podman could not look at ${image}. What it said is above. If there is no such image, build it with the command in docs/DEVELOPMENT.md, \"Building the image\"."
    image_id=$(as_user podman image inspect --format '{{.Id}}' "${image}") ||
        stop "${no_image}"
    version=$(as_user podman image inspect --format '{{index .Labels "org.opencontainers.image.version"}}' "${image_id}") ||
        stop "${no_image}"
    revision=$(as_user podman image inspect --format '{{index .Labels "org.opencontainers.image.revision"}}' "${image_id}") ||
        stop "${no_image}"

    if [[ ${test_iso} == yes ]]; then
        if fits_a_file_name "${version}"; then
            iso="test-cairn-${version}.iso"
        else
            iso="test-cairn.iso"
        fi
        return
    fi

    check_image
    check_checkout
    iso="cairn-${version}.iso"
}

# The builder always calls its ISO install.iso. This gives the file its
# own name and writes its checksum beside it, as the person who ran sudo.
# It runs in the ISO's folder, so the checksum names the file without a
# path and `sha256sum -c` checks a copy wherever it is.
name_and_sum() {
    as_user mv install.iso "${iso}"
    as_user sha256sum "${iso}" | as_user tee "${iso}.sha256"
}

# A test loads the steps above and runs nothing below
# (cmake/tests/test_build_iso.py).
if [[ ${BASH_SOURCE[0]} != "$0" ]]; then
    return 0
fi

if [[ ${EUID} -ne 0 || -z ${SUDO_USER:-} || ${SUDO_USER} == root ]]; then
    echo "Run this with sudo from your own account: ${usage}" >&2
    exit 1
fi

# The folder as it really is, not as a link names it: read_arguments
# compares it with realpath's answer, to know Cairn's own config.
checkout=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
cd "${checkout}"

# IMAGE_NAME and BIB_IMAGE, the names image-template's Justfile reads.
# shellcheck source=cairn.env
source ./cairn.env
image="localhost/${IMAGE_NAME}:dev"

read_arguments "$@"

user_uid=${SUDO_UID}
user_gid=${SUDO_GID}
user_home=$(getent passwd "${SUDO_USER}" | cut -d: -f6)
if [[ ! -d /run/user/${user_uid} ]]; then
    echo "${SUDO_USER} has no login session, so their podman storage cannot be read. Log in as ${SUDO_USER} and run this again." >&2
    exit 1
fi

# Runs a command as the person who ran sudo, with the environment their
# own rootless podman needs and nothing else.
as_user() {
    runuser -u "${SUDO_USER}" -- env -i PATH=/usr/bin:/bin \
        HOME="${user_home}" XDG_RUNTIME_DIR="/run/user/${user_uid}" "$@"
}

# Before anything is made or copied, so a run that stops here leaves the
# last build's ISO and log as they were.
name_the_iso

as_user mkdir -p "${out}"
as_user touch "${out}/build-iso.log"
exec > >(tee "${out}/build-iso.log") 2>&1

# Copy the image into root's storage, where bootc-image-builder reads it.
# An image is named by the digest of its configuration, which save and
# load keep, so equal names mean root already has this exact image. The
# copy is asked for by ${image}, which root's copy must carry for the
# builder, and is then held to the id read first.
root_id=$(podman image inspect --format '{{.Id}}' "${image}" 2>/dev/null || true)
if [[ ${root_id} != "${image_id}" ]]; then
    as_user podman save "${image}" | podman load
    root_id=$(podman image inspect --format '{{.Id}}' "${image}")
fi
if [[ ${root_id} != "${image_id}" ]]; then
    stop "Root's copy of ${image} is not the image this run started from, so nothing was built. If the image was built again while this ran, run this again."
fi

work=$(as_user mktemp -d -p "${out}" .bib.XXXXXXXXXX)
keys=$(as_user mktemp -d -p "${out}" .keys.XXXXXXXXXX)
committed=$(as_user mktemp -d -p "${out}" .config.XXXXXXXXXX)
trap 'rm -rf "${work}" "${keys}" "${committed}"' EXIT

# The builder reads its config when it starts, minutes after the checks
# above. An ISO to give away is given disk_config/iso.toml as the
# image's commit holds it, so a change saved since the checks never
# reaches it. A test ISO is given the config it was asked for.
bib_config=${config}
if [[ ${test_iso} == no ]]; then
    bib_config=${committed}/iso.toml
    as_user git -C "${checkout}" cat-file blob "${revision}:disk_config/iso.toml" >"${bib_config}"
fi

# bootc-image-builder reads the image's own repositories to pick the
# installer's packages. It looks for a repository's signing key in its own
# container, not in the image, when the repository checks signed metadata,
# as Bazzite's terra-mesa does. So the image's keys are lent to it.
cid=$(podman create "${image}" true)
podman cp "${cid}:/etc/pki/rpm-gpg/." "${keys}/"
podman rm "${cid}"

# The same flags as image-template's _build-bib recipe, without -it, so it
# also runs where there is no terminal. anaconda-iso is the type its
# build-disk workflow names; the Justfile's "iso" is the same type.
# --config is named, because without a config bootc-image-builder quietly
# makes an installer that wipes every disk without asking.
podman run --rm --privileged --pull=missing --net=host \
    --security-opt label=type:unconfined_t \
    -v "${bib_config}:/config.toml:ro" \
    -v "${work}:/output" \
    -v "${keys}:/etc/pki/rpm-gpg:ro" \
    -v /var/lib/containers/storage:/var/lib/containers/storage \
    "${BIB_IMAGE}" \
    build --type anaconda-iso --use-librepo=True --rootfs=btrfs \
    --config /config.toml \
    "${image}"

rm -rf "${out}/bootiso" "${out}/manifest-anaconda-iso.json"
mv "${work}"/* "${out}/"
chown -R "${user_uid}:${user_gid}" "${out}/bootiso" "${out}/manifest-anaconda-iso.json"

cd "${out}/bootiso"
name_and_sum
set +x
echo
if [[ ${test_iso} == yes ]]; then
    echo "This is a test ISO. It is not one to give away."
fi
echo "The installer is ${out}/bootiso/${iso}, $(du -h "${iso}" | cut -f1)."
echo "Built from ${image} (${image_id:0:12}) with ${config}."
echo "Cairn version $(shown "${version}"), commit $(shown "${revision}")."

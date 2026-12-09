#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Checks that the image is built on the Bazzite its base's tag names
# (#320). The Containerfile names the base as name:tag@digest. podman
# reads only the digest, so a tag that names another build than the
# digest would go unseen, and the Containerfile and the image's base
# label would name a Bazzite the image is not built on. Runs in its own
# step of the Containerfile, with BASE_IMAGE as its one argument.
# docs/DEVELOPMENT.md, "Moving the base", says how to change the two
# together. Usage: check-base.sh BASE_IMAGE [FILE], /usr/lib/os-release
# by default; the test gives a file of its own.

set -ouex pipefail

# [0-9] means the ten digits only in the C locale.
export LC_ALL=C

base=${1:-}
os_release=${2:-/usr/lib/os-release}
if [[ -z "${base}" ]]; then
    echo "The base's name is empty, so the image's base label would be empty too. The Containerfile passes BASE_IMAGE to this script." >&2
    exit 1
fi

# The Bazzite the image is built on, in the base's own words.
# name-and-logos.sh keeps the base's OSTREE_VERSION in os-release, where
# a computer that runs the image can read it too.
built_on=$(sed -n 's/^OSTREE_VERSION=//p' "${os_release}" | tr -d "\"'")
if [[ -z "${built_on}" ]]; then
    echo "os-release has no OSTREE_VERSION, so the image cannot say which Bazzite it is built on." >&2
    exit 1
fi

# The tag is what follows the last ":" in the last part of the name. The
# digest is cut off first, and a registry's port is not a tag.
name=${base%%@*}
last=${name##*/}
tag=
if [[ "${last}" == *:* ]]; then
    tag=${last##*:}
fi

# Only beside a digest can a tag name another build unseen. With no
# digest podman reads the tag, so the tag is the image, and a private
# name like my-base:1.2 is nobody's mistake. A tag with no dotted number
# in it, like "stable" or "stable-45", names no build. In both cases
# there is nothing to compare.
# The tags Bazzite gives one build for good are its version and, for a
# stable build, "stable-" before it; its other tags move (build.py in
# ublue-os/bazzite, read on 2026-12-09). So beside a digest the tag must
# be one of those two. Any other prefix names another build:
# testing-45.20261117.1 was not the image stable-45.20261117.1 names.
if [[ "${base}" == *@* && "${tag}" == *[0-9].[0-9]* ]]; then
    if [[ "${tag}" != "${built_on}" && "${tag}" != "stable-${built_on}" ]]; then
        echo "The base's tag is ${tag}, but the image at its digest says it is Bazzite ${built_on}. podman reads only the digest, so beside a digest the tag must be ${built_on} or stable-${built_on}. Change the tag and the digest together (docs/DEVELOPMENT.md, \"Moving the base\"), or name the base by its digest alone." >&2
        exit 1
    fi
fi

echo "The image is built on Bazzite ${built_on}."

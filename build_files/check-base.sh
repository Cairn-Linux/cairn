#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Checks that the image is built on the Bazzite its base's tag names
# (#320). The Containerfile names the base as name:tag@digest. podman
# reads only the digest, so a tag and a digest that name different
# builds would go unseen, and the Containerfile and the image's base
# label would name a Bazzite the image is not built on. Runs in its own
# step of the Containerfile, with BASE_IMAGE as its one argument.
# docs/DEVELOPMENT.md, "Moving the base", says how to change the two
# together.

set -ouex pipefail

# [0-9] means the ten digits only in the C locale.
export LC_ALL=C

base=$1
if [[ -z "${base}" ]]; then
    echo "The base's name is empty, so the image's base label would be empty too. The Containerfile passes BASE_IMAGE to this script." >&2
    exit 1
fi

# The Bazzite the image is built on, in the base's own words.
# name-and-logos.sh keeps the base's OSTREE_VERSION in os-release, where
# a computer that runs the image can read it too.
built_on=$(sed -n 's/^OSTREE_VERSION=//p' /usr/lib/os-release | tr -d "\"'")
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

# A tag for one Bazzite build ends with that build's version, as
# stable-45.20261117.1 and 45.20261117.1 do. A tag with no dotted number
# in it, like "stable", names no build, and neither does a name with no
# tag. Then there is nothing to compare.
if [[ "${tag}" == *[0-9].[0-9]* ]]; then
    if [[ "${tag}" != "${built_on}" && "${tag}" != *[!0-9.]"${built_on}" ]]; then
        echo "The base's tag is ${tag}, but the base says it is Bazzite ${built_on}. podman reads only the digest. Change the tag and the digest together: docs/DEVELOPMENT.md, \"Moving the base\"." >&2
        exit 1
    fi
fi

echo "The image is built on Bazzite ${built_on}."

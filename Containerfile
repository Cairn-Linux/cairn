# SPDX-License-Identifier: Apache-2.0
# Cairn Linux — bootc image (ADR-0038).
# Layout follows ublue-os/image-template so its Justfile and workflows can be
# adopted unchanged later in P1-3. Built on the dev PC for now; see
# docs/DEVELOPMENT.md, "Building the image".

# Base image: Bazzite, KDE variant (ADR-0006). A Universal Blue image derived
# from Fedora; ships Plasma, the Steam client and Proton plumbing that Phase 1
# needs (ADR-0004). One Intel/AMD image in v1; no Nvidia variants.
# Compliance work before any image is published is P1-14
# (docs/research/base-image-policy.md). Fallback: kinoite-main.
# The build stage and the image both start from this one name, so Cairn is
# always compiled against the Qt the image ships.
#
# The name is a pin (#320): one build of Bazzite, by its digest, with
# Bazzite's own dated tag beside it, which names its version. So every
# build of one commit starts from the same base, whatever Bazzite's
# "stable" is that day. podman reads only the digest. The tag is for
# people, and build_files/check-base.sh stops the build unless the tag
# is the version the base at that digest gives for itself, alone or
# after "stable-". Move the pin on purpose, after a build, the checks
# and a look in the VM: docs/DEVELOPMENT.md, "Moving the base". Who
# renews it once CI exists is P1-3's to decide (ADR-0006).
ARG BASE_IMAGE=ghcr.io/ublue-os/bazzite:stable-45.20261117.1@sha256:492f83c738838861464685aed341783c2ea2266c82a9f19f0c867fd301783fd4

# Build context: the scripts the image's stage runs, system_files/ to lay
# over the image, the brand files brand/build.py makes for it, and the
# licence texts that go with Cairn's files.
FROM scratch AS ctx
COPY build_files /
COPY system_files /system_files
COPY brand/image /brand
COPY LICENSE LICENSE-CC-BY-SA-4.0 NOTICE TRADEMARKS.md /licenses/

# packages.sh alone, so editing build.sh or system_files/ keeps the cached
# packages layer.
FROM scratch AS packages
COPY build_files/packages.sh /

# Compile Cairn. This stage is thrown away: its compiler, the -devel packages
# and the systemd update they pull in never reach the image. Only the folder
# `cmake --install` fills is kept.
FROM ${BASE_IMAGE} AS build

# Each step copies only the files it reads, so editing a doc or another
# script keeps the cached build tools and the compiled tree.
COPY build_files/build-deps.sh /cairn-build/
RUN --mount=type=cache,dst=/var/cache \
    --mount=type=tmpfs,dst=/tmp \
    /cairn-build/build-deps.sh

COPY CMakeLists.txt CMakePresets.json /src/
COPY cmake /src/cmake
COPY brand /src/brand
COPY external /src/external
COPY accounts /src/accounts
COPY launcher /src/launcher
COPY volumebar /src/volumebar
COPY greeter /src/greeter
COPY guardian /src/guardian
COPY session /src/session
COPY provision /src/provision
COPY tools/kidscan /src/tools/kidscan
# Files from system_files/ that the provisioning tests read.
COPY system_files/usr/lib/tmpfiles.d/cairn.conf /src/system_files/usr/lib/tmpfiles.d/
COPY system_files/usr/libexec/cairn/cairn-reconcile-faillock /src/system_files/usr/libexec/cairn/
COPY system_files/usr/lib/systemd/system/cairn-reconcile-faillock.service /src/system_files/usr/lib/systemd/system/
COPY system_files/usr/lib/systemd/system/sddm.service.d/10-cairn-faillock.conf /src/system_files/usr/lib/systemd/system/sddm.service.d/

COPY build_files/build-cairn.sh /cairn-build/
RUN --mount=type=tmpfs,dst=/tmp \
    /cairn-build/build-cairn.sh

# The image.
FROM ${BASE_IMAGE}

# The base's labels name Bazzite. Whoever builds the image names the
# commit it was built from and Cairn's version, which `bootc status`
# shows, with `podman build --label`, as image-template's Justfile does
# (docs/DEVELOPMENT.md, "Building the image"). Not with build arguments:
# podman reuses a cached LABEL step when only an argument's value has
# changed, so the image would keep an older build's commit. The version
# goes into os-release too, from a build argument, in a RUN step further
# down. A plain build leaves both labels empty, so they never give
# Bazzite's commit or version as Cairn's. containers.bootc and the ostree
# labels stay as they are, because bootc reads them.
LABEL org.opencontainers.image.title="Cairn Linux" \
      org.opencontainers.image.description="A computer that grows with your child." \
      org.opencontainers.image.url="https://github.com/Cairn-Linux/cairn" \
      org.opencontainers.image.source="https://github.com/Cairn-Linux/cairn" \
      org.opencontainers.image.vendor="Cairn Linux" \
      org.opencontainers.image.licenses="Apache-2.0 AND CC-BY-SA-4.0" \
      org.opencontainers.image.revision="" \
      org.opencontainers.image.version="" \
      org.opencontainers.image.created="" \
      io.artifacthub.package.readme-url="" \
      io.artifacthub.package.logo-url=""

# Packages first, so that no RPM puts its own file over one of Cairn's.
RUN --mount=type=bind,from=packages,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/packages.sh

COPY --from=build /cairn-root/ /

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/build.sh

# Cairn's version in os-release as IMAGE_VERSION, which Family's About
# page (#308) and `hostnamectl` show, when whoever builds the image gives
# one with `--build-arg CAIRN_VERSION=...`, the same value as the version
# label (docs/DEVELOPMENT.md). With none, os-release names no version.
# Its own step, as late as it can be, so the packages and the compiled
# tree stay cached when only the version changes. Unlike the LABEL step
# above, this step ran again when only the argument's value changed
# (podman 5.8.9, 2026-11-15). If podman ever kept an older version's
# step instead, the check step below would not catch it: it has the same
# inputs, so it would come from the cache too. Only a look after the
# build can (docs/DEVELOPMENT.md). The initramfs build.sh made keeps its
# copy of os-release as it was, with no version.
ARG CAIRN_VERSION
RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/image-version.sh "${CAIRN_VERSION}"

# Which Bazzite the image is built on (#320). The base's own version
# stays in os-release as OSTREE_VERSION, where a computer that runs the
# image can read it. The check stops the build if the tag beside the
# base's digest names another version than that. A name with no digest
# is not compared, because podman read its tag. The label says the base
# as this build was given it, under the standard name for an image's
# base: its name, tag and digest. It names the base, not Cairn. Unlike
# the labels above it comes from the build argument, so that a base
# given with --build-arg BASE_IMAGE=... is named too. It follows a step
# that takes the argument: that step ran again whenever the argument's
# value changed, so the label never kept an older build's base (podman
# 5.8.9, 2026-12-09).
ARG BASE_IMAGE
RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/check-base.sh "${BASE_IMAGE}"
LABEL org.opencontainers.image.base.name="${BASE_IMAGE}"

# A child must not be able to start or stop the system updater (#265).
# The image must say Cairn, not Bazzite or Fedora (slice 5), from the
# boot screen on (#165) to the Guardian's start-menu button (#166), and
# the Bazzite extras the build takes out must stay out (#261). os-release
# must name the version the build was given, once, or none. The lock
# screen's fingerprint check must not count a missing reader as a wrong
# try (#283), a child with su must not be able to write another
# account's count of wrong passwords (#289), and a child must not be able
# to change their own name, picture or language (#292). rpm-ostree's
# "count me" report and the other reports the image would send without
# anyone asking must stay off (#36), and Family must not show in a
# child's System Settings (DESIGN §3.2).
RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/check-name-and-logos.sh && \
    /ctx/check-image-version.sh "${CAIRN_VERSION}" && \
    /ctx/check-boot-screen.sh && \
    /ctx/check-guardian-desktop.sh && \
    /ctx/check-bazzite-extras.sh && \
    /ctx/check-updater-rule.sh && \
    /ctx/check-no-countme.sh && \
    python3 -I /ctx/check-lock-screen-pam.py && \
    python3 -I /ctx/check-faillock-owner.py && \
    /ctx/check-own-account-data.sh && \
    /ctx/check-reports-off.sh

# Any lint warning stops the build.
RUN bootc container lint --fatal-warnings

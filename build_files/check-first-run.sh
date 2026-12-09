#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
# Checks the pieces that let KDE Plasma Setup start only on a computer
# with no account, and only through Cairn's first-run step (ADR-0062).
# Runs in its own step of the Containerfile after build.sh, so a base
# update that moves one of the pieces below stops the build until it is
# dealt with.

set -ouex pipefail

fail() {
    echo "First run: $*" >&2
    exit 1
}

# Plasma Setup is in the image, from Fedora's package, and its own account
# is one nobody can log in to with a password.
rpm -q plasma-setup
setup_user=$(getent passwd plasma-setup) || fail "no plasma-setup account."
[[ "$(cut -d: -f6 <<<"${setup_user}")" == /run/plasma-setup ]] ||
    fail "the plasma-setup account's home is not /run/plasma-setup."
setup_password=$(getent shadow plasma-setup | cut -d: -f2)
[[ "${setup_password}" == '!'* || "${setup_password}" == '*' ]] ||
    fail "the plasma-setup account's password is not locked."

# Its own unit is off. On, it would write an automatic login of its own
# at every start of a computer that has no "done" file, the kids' laptop
# included.
state=$(systemctl --root=/ is-enabled plasma-setup.service || true)
[[ "${state}" == disabled ]] ||
    fail "systemctl is-enabled plasma-setup.service says '${state}', not 'disabled'."
grep -qx 'disable plasma-setup.service' \
    /usr/lib/systemd/system-preset/40-cairn.preset
# Nothing it would have written is in the image.
for left in /etc/sddm.conf.d/99-plasma-setup.conf /etc/plasma-setup-done; do
    if [[ -e "${left}" || -L "${left}" ]]; then
        fail "${left} is there."
    fi
done

# Cairn's step is root's program, and its two units are in place: the
# login screen's unit asks for it before each start, and the path unit
# starts it when Plasma Setup says it is done.
step=/usr/libexec/cairn/cairn-first-run
[[ "$(stat -c '%a %U:%G' "${step}")" == '755 root:root' ]] ||
    fail "${step} is not root's, mode 755."
grep -qx "ExecStart=${step}" /usr/lib/systemd/system/cairn-first-run.service
state=$(systemctl --root=/ is-enabled cairn-first-run.path || true)
[[ "${state}" == enabled ]] ||
    fail "systemctl is-enabled cairn-first-run.path says '${state}', not 'enabled'."
grep -qx 'PathChanged=/etc/plasma-setup-done' \
    /usr/lib/systemd/system/cairn-first-run.path
dropin=/usr/lib/systemd/system/sddm.service.d/20-cairn-first-run.conf
grep -qx 'Wants=cairn-first-run.service' "${dropin}"
grep -qx 'After=cairn-first-run.service' "${dropin}"
# What is left of an earlier set-up is ended before the login screen
# starts, by a program that is there.
grep -qx 'ExecStartPre=-/usr/bin/loginctl terminate-user plasma-setup' "${dropin}"
[[ -x /usr/bin/loginctl ]] || fail "/usr/bin/loginctl is missing."
# The login screen's unit is the one the drop-in is for, and systemd still
# starts it again whenever it stops, which is why the step runs before
# every start.
[[ "$(systemctl --root=/ is-enabled sddm.service || true)" == enabled ]] ||
    fail "sddm.service is not enabled."
grep -qx 'Restart=always' /usr/lib/systemd/system/sddm.service

# The temporary login file: a link in the image that points into /run,
# at nothing, in the folder the step writes. /run is emptied at every
# start of the computer.
door=/run/cairn/first-run-autologin.conf
link=/etc/sddm.conf.d/zzz-cairn-first-run.conf
[[ "$(readlink "${link}" || true)" == "${door}" ]] ||
    fail "${link} is not a link to ${door}."
if [[ -e "${door}" || -L "${door}" ]]; then
    fail "${door} is in the image."
fi
# The step writes the file the link points at. Qt keeps a program's own
# words as UTF-16, which grep cannot be handed.
python3 -I -c '
import sys
program = open(sys.argv[1], "rb").read()
for word in sys.argv[2:]:
    if (word + "\0").encode("utf-16-le") not in program:
        sys.exit(f"First run: {sys.argv[1]} does not name {word}.")
' "${step}" "${door%/*}" "${door##*/}"

# SDDM reads /etc/sddm.conf.d in name order and the later file wins. The
# link must be the last file there, after Cairn's own file that empties
# automatic login, and that file must still empty it.
last=$(find /etc/sddm.conf.d -maxdepth 1 -name '*.conf' -printf '%f\n' |
    LC_ALL=C sort | tail -n 1)
[[ "${last}" == "${link##*/}" ]] ||
    fail "${last} sorts after ${link##*/} in /etc/sddm.conf.d."
empties=/etc/sddm.conf.d/zz-cairn-no-autologin.conf
grep -qx 'User=' "${empties}"
grep -qx 'Session=' "${empties}"
# /etc/sddm.conf is read after the folder. The package's copy sets
# nothing: every line is a comment or a group's name.
if grep -vE '^\s*(#.*|\[[A-Za-z0-9]+\])?\s*$' /etc/sddm.conf; then
    fail "/etc/sddm.conf sets something."
fi

# SELinux lets the login screen read the file only with the label etc_t,
# which the image gives everything in /run/cairn (build.sh).
label=$(matchpathcon -n "${door}")
[[ "${label}" == *:etc_t:* ]] ||
    fail "${door} would be labelled '${label}', not etc_t."

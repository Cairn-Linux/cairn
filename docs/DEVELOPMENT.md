# Development setup

How to set up a machine to work on Cairn. Written for the Phase 0 dev PC.
Package names and versions below were checked against the Fedora 44 repos and
against an actual Fedora 44 KDE laptop on 2026-09-04.

## Two machines, two jobs

| Machine | Job | What it needs |
|---|---|---|
| **Dev PC** | Write and build the C++/QML code, run VMs, run `kidscan` against a real Steam library | x86_64, KVM, a mutable Fedora with the toolchain below, Steam with a few Humongous titles, ScummVM |
| **Test laptop** | The thing a child uses in a child test (P1-17), and where P1-1 measures the 4 GB floor | A **Minimum**-tier machine (ADR-0003): about 2013 or newer, 4 GB RAM, Intel HD 4000-class graphics, UEFI, 64 GB. Test at the floor, not the comfortable case. Phase 0's test ran on a 14 GB laptop instead (ADR-0031). **Stock Bazzite KDE** (ADR-0006), then `provision/` |

Nothing in this project runs on ARM (DESIGN §7), so an ARM laptop is for
editing documents only.

## Dev PC operating system

**Fedora KDE Plasma Desktop** (the mutable spin, not Kinoite). Reasons: `dnf
install` of development packages works directly, and the L3/L4 target desktop
is Plasma, so daily use is daily exposure to the thing being locked down. If
you would rather run an immutable base, develop inside a `toolbox` container;
everything below applies inside it.

Fedora 44 KDE logs in through **Plasma Login Manager**
(`plasmalogin.service`), not SDDM, and the `sddm` package is not installed by
default. Leave that alone. Installing `sddm` to read its example themes and
run `sddm-greeter-qt6 --test-mode` is fine, but never enable it on the dev
PC. Prototype the greeter (P0-3) in the VM, and make the first step there
recording which display manager stock Bazzite ships.

## Toolchain

```sh
sudo dnf install \
  gcc-c++ clang clang-tools-extra git-clang-format cmake ninja-build \
  libasan libubsan gdb \
  qt6-qtbase-devel qt6-qtdeclarative-devel qt6-qtsvg-devel qt6-qttools-devel \
  qt6-qtwayland-devel wlr-protocols-devel layer-shell-qt qt6-linguist qt6-doc \
  qt-creator ShellCheck just
```

| Package | Version seen | Why |
|---|---|---|
| `gcc-c++` | 16.2 | The compiler. C++20 is fully supported. |
| `libasan`, `libubsan` | 16.2 | The AddressSanitizer and UndefinedBehaviorSanitizer runtimes for gcc. Without them the Debug preset fails to link. clang carries its own runtime in `compiler-rt`, which the `clang` package pulls in. |
| `clang`, `clang-tools-extra`, `git-clang-format` | 22.1 | `clang-format` and `clang-tidy`, which CLAUDE.md requires, and `git clang-format`, which formats only the staged hunks. Also a second compiler that gives different, often clearer, error messages. |
| `cmake`, `ninja-build` | 4.3, 1.13 | The build system (ADR-0002). CMake 4 refuses projects that ask for compatibility older than 3.5; start at 3.28. |
| `gdb` | 17.2 | The debugger behind Qt Creator's debug view. |
| `qt6-qtbase-devel` | 6.11 | Qt core, GUI, `QProcess`, Qt Test. |
| `qt6-qtdeclarative-devel` | 6.11 | QML and Qt Quick, including Quick Controls, plus `qmllint`, `qmlformat`, `qmlls`, `qmltestrunner` and the `qml` runner. They live in `/usr/lib64/qt6/bin/` and as `/usr/bin/*-qt6`. |
| `qt6-qtsvg-devel` | 6.11 | Renders the mark and tile icons from SVG. |
| `qt6-qttools-devel` | 6.11 | Designer, `qdbus`, `pixeltool` and friends. Not the QML tools and not the translation tools. |
| `qt6-linguist` | 6.11 | `lupdate` and `lrelease`. Needed from the first commit because every string is translatable (ADR-0007). |
| `qt6-qtwayland-devel`, `wlr-protocols-devel` | 6.11, 2025-08-16 snapshot | Generate the Wayland client binding the launcher needs to hear about foreign windows, whether they are hidden, and which window they belong to (`wlr-foreign-toplevel-management-unstable-v1`, ADR-0026). The scanner is `/usr/lib64/qt6/libexec/qtwaylandscanner`; CMake finds it. |
| `layer-shell-qt` | 6.8 | KDE's LayerShellQt, which puts the kiosk's volume bar on the wlr-layer-shell overlay layer (ADR-0064). Plasma brings it, so a Fedora KDE dev PC and the Bazzite base already have it. Only its QML module, `org.kde.layershell`, is used, when the bar runs, so there is no -devel to install; the build stops if the module is missing. |
| `qt6-doc` | 6.9 | Offline Qt documentation, browsable in Qt Creator's Help mode. It trails the libraries by two minor versions. |
| `qt-creator` | 20.0 | Optional but recommended for a learner: jump-to-definition, a debugger with a GUI, a live QML preview. The binary is `qtcreator`. |
| `ShellCheck`, `just` | — | CLAUDE.md's shell-script rule; the upstream image `Justfile` in Phase 1. |

## Phase 0 targets and apps

```sh
sudo dnf install cage labwc sddm scummvm tuxpaint gcompris-qt \
  malcontent malcontent-control malcontent-tools malcontent-pam \
  xdotool xterm xeyes foot wlr-randr wtype grim podman
```

| Package | Version seen | Role |
|---|---|---|
| `cage`, `labwc` | 0.3, 0.9 | Kiosk compositor candidates (D3). labwc is the primary candidate, cage the measurement baseline. Both run nested inside the Plasma session for behaviour checks; VT switching and logind rows need the VM console or the test laptop. |
| `sddm` | 0.21 | Display manager candidate (D6). Install for its themes and test mode only; never enable it on the dev PC (see above). |
| `scummvm` | 2.9 | Native engine for the Humongous titles; `kidscan` runs `scummvm --detect` and needs it on `PATH`. |
| `tuxpaint`, `gcompris-qt` | 0.9, 26.1 | Phase 0 app set. |
| `malcontent`, `malcontent-control`, `malcontent-tools`, `malcontent-pam` | 0.14 | Parental controls. Fedora splits malcontent into daemons, the control app, the CLI and the PAM module; P0-7 needs all four. |
| `xdotool`, `xterm`, `xeyes`, `foot`, `wlr-randr` | — | X11 and Wayland test clients for P0-4's focus-stealing and placeholder rows. |
| `wtype`, `grim` | — | Keys and screenshots for a headless nested labwc: `wtype` sends Super+Q for the leave-key rows (ADR-0019) and Ctrl+F5 for ScummVM's menu row (#215), `grim` takes the screenshots the checklists read. |
| `podman` | — | Builds the image locally in Phase 1; runs `bootc-image-builder`. |

Steam: install the RPM (`sudo dnf install steam`, from `rpmfusion-nonfree`).
Bazzite ships the client as a native RPM and `tools/kidscan` emits
`steam -applaunch`, so the RPM on the dev PC matches the target; the Flatpak
client needs a different launch command (issue #24). Then, by hand: sign in
and install two or three Humongous Entertainment titles so `kidscan` can be
run against a real library. P0-10 also needs a Steam Family, which means a
second account held by someone 13 or older (issue #34).

Fonts: `atkinson-hyperlegible-next-fonts` and `atkinson-hyperlegible-mono-fonts`
(see the note at the end of this file).

## Flathub

Fedora ships only its own Flatpak remote. `provision/` names Flathub IDs,
so add Flathub and install the Phase 0 set once. The image ships no
Flatpaks, because they are the family's choice: on a computer that runs
it, `provision/cairn-family-setup.sh` installs them (ADR-0038).

```sh
flatpak remote-add --if-not-exists flathub \
  https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install flathub org.kde.gcompris org.tuxpaint.Tuxpaint \
  org.scummvm.ScummVM
```

## Virtual machines

P0-2 is done when the provisioning script runs clean twice on a fresh VM,
P0-3 changes the display manager, and P0-7 restricts a user under Plasma.
All three happen in a VM of stock Bazzite KDE, not on the dev PC.

```sh
sudo dnf group install virtualization
sudo dnf install edk2-ovmf virtiofsd guestfs-tools
sudo systemctl enable --now libvirtd
sudo usermod -aG libvirt "$USER"      # then log out and back in
```

Download the Bazzite KDE desktop ISO for Intel/AMD graphics (not the Nvidia
build; ADR-0006) into `/var/lib/libvirt/images/`. Do not build a disk image
with `bootc-image-builder` for this: the VM starts from stock Bazzite, so
provisioning can be tested on it. Create
the VM at the Minimum tier (ADR-0003), UEFI only:

```sh
sudo virt-install --name cairn-min --memory 4096 --vcpus 2 \
  --cpu host-passthrough --disk pool=default,size=64,format=qcow2 \
  --boot uefi --graphics spice --video virtio \
  --osinfo detect=on,require=off \
  --cdrom /var/lib/libvirt/images/<bazzite-kde>.iso
```

Snapshot after the first login (`virsh snapshot-create-as cairn-min fresh`)
and revert before each provisioning run. The VM can exercise provisioning,
groups, PAM, the display manager, VT switching through virt-viewer's
send-key menu, and hold the 4 GB floor. It cannot stand in for Intel HD 4000
graphics: the guest renders with llvmpipe, so RSS and latency there are an
upper bound. Published numbers come from the test laptop.

## Building

```sh
git submodule update --init   # Footpath, the terminal, pinned to a tag (ADR-0014)
cmake --preset debug          # -Wall -Wextra -Werror, ASan + UBSan
cmake --build --preset debug
ctest --preset debug
```

Footpath's own tests are off in this tree; run them in `external/footpath`
or its repository. To move the pin, check out the new tag inside
`external/footpath` and commit the changed submodule entry.

Presets live in `CMakePresets.json` at the repo root. A Debug build is the
default for development: a crash prints a stack trace with file and line
instead of "Segmentation fault". Release builds are for the image only. The
presets do not pin a compiler; `CC=clang CXX=clang++ cmake --preset debug`
picks clang for the clearer messages.

## Building the image

The image compiles Cairn in a stage of the `Containerfile` it then throws
away, runs every test there, and copies the tree `cmake --install` makes
over the Bazzite base (ADR-0038). Build it from the checkout, with the
submodule present, since the build reads the checkout and not git:

```sh
git submodule update --init
version="dev.$(date +%Y%m%d)-$(git rev-parse --short HEAD)"
podman build -t localhost/cairn:dev \
  --label org.opencontainers.image.revision="$(git rev-parse HEAD)" \
  --label org.opencontainers.image.version="${version}" \
  --build-arg CAIRN_VERSION="${version}" \
  .
```

The two labels say which Cairn the image is.
`org.opencontainers.image.revision` is the commit it was built from.
`org.opencontainers.image.version` is what `bootc status` shows on a
computer that runs the image.
`dev.20261102-e005b7a` says a development build, the day it was built and
its commit, in image-template's own form with `dev` as the tag (P1-3).
A label given with `--label` changes only the finished image, so every
step of the build stays cached.
Build an image you will give away from a checkout with no changes;
otherwise the labels name a commit the image does not quite match.
`git status --short` is not the test for that.
It lists a `.claude/` folder at the top of the checkout, which the
build leaves out.
It passes over a new file that `.gitignore` or an ignore list of your
own hides, and the build may still be given that file.
These three commands look at the checkout as `tools/build-iso.sh` does
before it builds an ISO to give away.
Run them from the top of the checkout; each must print nothing:

```sh
git -c submodule.external/footpath.active=true \
  ls-files -v --recurse-submodules | grep '^[[:lower:]S] '
git -c core.excludesFile="$PWD/.containerignore" \
  -c status.showUntrackedFiles=normal -c core.fileMode=true \
  status --porcelain --ignore-submodules=none | grep -v '^?? '
git ls-files --others --directory --no-empty-directory \
  --exclude-from="$PWD/.containerignore"
```

The first names files git was told not to look at.
The second lists changes to files git tracks, and to the Footpath
submodule.
The third lists new files that the build would be given.
"Building the installer", below, says what the three still miss.
A plain `podman build -t localhost/cairn:dev .` still works and leaves
both labels empty.
Such an image can become a test ISO, and never one to give away
("Building the installer", below).
To read the labels back:

```sh
podman image inspect --format '{{index .Labels "org.opencontainers.image.version"}} {{index .Labels "org.opencontainers.image.revision"}}' localhost/cairn:dev
```

`CAIRN_VERSION` puts the same version in `/usr/lib/os-release` as
`IMAGE_VERSION` (since 2026-11-15).
Family's About page (#308) shows it, and `hostnamectl` shows it as "OS
Image Version".
The command above works the version out once, so the label and the file
always agree.
With no `CAIRN_VERSION`, `os-release` has no `IMAGE_VERSION` line.
The value may hold only lower-case letters, digits, `.`, `_` and `-`, as
`os-release(5)` asks, and at most 64 of them, the most the About page
shows.
Anything else stops the build with a line that says so.
A new version runs only the last steps again: the one that writes it, the
checks and the lint.
The packages and the compiled tree stay cached, and such a build took
about 20 seconds on the dev PC on 2026-11-15.
`build_files/check-image-version.sh` stops the build if `os-release` does
not hold exactly the version given, once, or holds one when none was
given.
It cannot catch an older version that podman kept from its cache,
because then the check comes from the cache too.
So look after the build:

```sh
podman run --rm localhost/cairn:dev grep IMAGE_VERSION /usr/lib/os-release
```

It must print the same version as the label above.
If it prints an older one, build again with `--no-cache`.
`tools/build-iso.sh` compares the two itself before it builds an ISO to
give away.

The image also says which Bazzite it is built on (#320).
The label `org.opencontainers.image.base.name` is the base as the build
was given it: its name, its dated tag and its digest.
`os-release` keeps the base's own version as `OSTREE_VERSION`.
`build_files/check-base.sh` stops the build if the tag beside the digest
names another version than that.
To read both back:

```sh
podman image inspect --format '{{index .Labels "org.opencontainers.image.base.name"}}' localhost/cairn:dev
podman run --rm localhost/cairn:dev grep OSTREE_VERSION /usr/lib/os-release
```

A computer that runs the image has the same `/usr/lib/os-release`, so
the same `grep` there names the Bazzite under it.
That was read in a container on 2026-12-09, not yet on a computer.

Rootless podman is enough. A build from an already pulled Bazzite
base takes 3 to 4 minutes on the dev PC, most of it compiling and the
tests. Later builds reuse the layer with the build tools, and an edit to the
docs reuses the compiled tree too.
Podman does not look inside the folder the build mounts at `/ctx` when it
decides whether a step can be reused.
So after a change to `build_files/`, `system_files/` or `brand/image`,
build with `--no-cache`, or the image may keep an older `build.sh` step
and older checks.
That happened on the dev PC on 2026-11-12.
The `Containerfile` names one build of Bazzite as the base, by its digest
with its dated tag beside it, so every build of one commit starts from
the same base (#320).
The `BASE_IMAGE` line near the top of the `Containerfile` says which.
A PC that does not have it downloads it at the first build, about 4.5 GB
that take 11 GB on disk.
A PC that has it uses its own copy and does not ask the registry, as
long as that copy has a name that stays.
There is nothing to pull first.
`podman pull ghcr.io/ublue-os/bazzite:stable` no longer changes what
the build starts from.
But a copy that came in by that pull has `stable` as its only tag, and
loses its name when a later pull moves `stable` to a newer Bazzite.
podman then no longer finds the copy, and the next build asks the
registry for the base again.
The dev PC held the pinned base that way on 2026-12-09.
"Moving the base" below has the command that gives such a copy a name
that stays.
It also says how to change the base, and how to build on another one
once.
With a base older than 45.20261112 the build stops at the first `rm` in
`build_files/bazzite-extras.sh`.
The build stops if a test fails, if Fedora's Qt headers are not exactly
the Qt the base ships, or if `bootc container lint` warns about anything.

The final stage layers the packages Cairn needs (`build_files/packages.sh`),
copies Cairn's tree in, then sets the image up to boot into Cairn
(`build_files/build.sh`): SDDM as the login screen, the groups, the
folders in `/var`, faillock and the SELinux labels (ADR-0038). To check
the result without booting it:

```sh
podman run --rm localhost/cairn:dev systemctl is-enabled sddm plasmalogin
podman run --rm localhost/cairn:dev systemd-sysusers --dry-run
podman run --rm localhost/cairn:dev semanage fcontext -l -C
podman run --rm localhost/cairn:dev rpm -V sddm
```

The first prints `enabled` then `disabled`. `rpm -V sddm` lists
`/etc/pam.d/sddm` as changed, which is Cairn's file, and `/run/sddm` as
missing, which systemd makes at boot.

The image is the base's 11.6 GB plus about 679 MB, as measured on
2026-11-03 (#262). The packages `packages.sh` adds are a layer of
394 MB, most of it ScummVM. Cairn's own programs are a layer of 5.5 MB.
The layer `build.sh` makes is 279 MB, 254 MB of it the initramfs built
again for the boot screen (ADR-0044, "The image's size"). A layer that
changes a file stores the whole new file, and the old one stays in the
layer below. So the image carries the base's initramfs as well as
Cairn's, and the base's rpm database as well as the one `packages.sh`
leaves. P1-3 brings image-template's rechunk step, and the image and one
update's download are measured again then.

The image calls itself Cairn Linux and carries the Cairn mark (slice 5).
`build_files/check-name-and-logos.sh` runs as its own step before the
lint and stops the build if a Bazzite logo, welcome file or support link
it does not know about appears, or if a plain `fastfetch` draws a logo.
To look yourself:

```sh
podman run --rm localhost/cairn:dev cat /etc/os-release
podman run --rm localhost/cairn:dev rpm -q generic-logos fedora-logos
podman run --rm localhost/cairn:dev rpm -V --nomtime kde-settings steamdeck-kde-presets-desktop
```

The second prints generic-logos' version, then says `fedora-logos` is not
installed. The third lists `kcm-about-distrorc` and the two splash
`bazzite_logo.svgz` files, which are Cairn's, and
`kicker-extra-favoritesrc`, which Bazzite changed. It also lists the
Steam Deck look's three folders of pictures in `/usr/share/plasma/avatars`
and the 23 pictures in them as missing, because the build removes them
(below). Leave out `--nomtime` and `rpm -V` lists hundreds of files whose
times the base changed.

A child cannot start or stop the system updater (#265). Universal Blue's
`uupd.rules` lets any account start and stop the updater's two services
with no password, and Cairn's polkit rule, which polkit reads first,
refuses a child for them and for the updater's timer.
One limit stays: a program in a child's session that a grown-up has
just typed their password into, for some other unit, can start or stop
the updater while polkit keeps that password
(`docs/research/kiosk-containment.md`).
`build_files/check-updater-rule.sh` stops the build if another rule file
would be read before Cairn's, if the image no longer has a unit the rule
names, or if another rule file answers for one of systemd's units that
the rule does not name. To look yourself:

```sh
podman run --rm localhost/cairn:dev find /etc/polkit-1/rules.d /usr/share/polkit-1/rules.d -name '*.rules' -printf '%f\n' | LC_ALL=C sort | head -n 3
podman run --rm localhost/cairn:dev cat /usr/share/polkit-1/rules.d/uupd.rules
```

The first prints the three rule files polkit reads first, with
`10-cairn-levels.rules` at the top. The second names `uupd.service` and
`uupd-manual.service` and no other unit.

Bazzite's first-login step is out of the image (#261). Every account's
own systemd started it at login, and it ran a root step that polkit let
any account run without a password. `build_files/bazzite-extras.sh`
removes the link, the unit, both scripts, the polkit action and Bazzite's
rule for it, and `build_files/check-bazzite-extras.sh` stops the build if
any of them comes back. To look yourself:

```sh
podman run --rm localhost/cairn:dev ls /etc/systemd/user/default.target.wants \
    /etc/systemd/user/graphical-session-pre.target.wants
podman run --rm localhost/cairn:dev systemctl --global is-enabled bazzite-user-setup.service
```

The first command lists `mpris-proxy.service` in `default.target.wants`.
In `graphical-session-pre.target.wants` it lists
`bazzite-dynamic-fixes.service`, Bazzite's fix for GTK programs on Intel
graphics, which runs as the account and stays, then
`dmemcg-booster-user.service` and `xdg-user-dirs.service`.
By its build of 2026-11-12 (45.20261112), Bazzite had moved the
first-login step's link to that folder from `default.target.wants`.
The second command says `not-found`.

rpm-ostree's "count me" report is off (#36).
Fedora's presets turn on `rpm-ostree-countme.timer`.
Its service ran every few days, and once a week it sent a request
naming the system and its release to each repository whose file says
`countme=1`, today Fedora's and Terra's.
`build_files/no-countme.sh` removes the timer's link and masks the timer
and its service, the opt-out rpm-ostree's own page gives.
It also sets `countme=0` in every repository file, so neither
`rpm-ostree countme` run by hand nor dnf5's metadata downloads ask for
the count.
rpm-ostree's own downloads never ask for it: its code turns the count
off.
`build_files/check-no-countme.sh` stops the build unless both units are
masked in `/etc/systemd/system`, the timer's link is gone, and no
repository file asks for the count.
To look yourself:

```sh
podman run --rm localhost/cairn:dev systemctl is-enabled \
    rpm-ostree-countme.timer rpm-ostree-countme.service
podman run --rm localhost/cairn:dev grep -r countme /usr/share/dnf5/repos.d
```

The first prints `masked` twice.
The second prints only `countme=0` lines.
An update brings the image's `/etc` wherever a computer did not change
it, so a computer that already runs the image should get the masks.
They take effect at the first start after the update; until then the
timer keeps running.
The repository files with the count are in `/usr`, which an update
replaces whole.
That has not yet been seen on a computer.

A child cannot change their own name, nor their picture or language
through AccountsService (ADR-0056). Cairn's polkit rule refuses
AccountsService's `change-own-user-data` to every child, and
util-linux's `chfn` refuses every account but root while `login.defs`
sets no `CHFN_RESTRICT`. The rule does not reach files in the child's
own home. `~/.face.icon` can still set a picture at L3 and L4. A
child's own `~/.config/plasma-localerc` sets the language there only
until a Guardian picks one in Family; after that Family's locked file
wins, though a start-up script in the child's home can drop it
(ADR-0058, Known limits).
`build_files/check-own-account-data.sh` stops the build if either could
stop holding. For AccountsService it checks only that the action is still
there and named in its program. It cannot tell which action each change
asks. If an update gave the name its own new action and kept the old one
for the rest, the build would still pass. To look yourself:

```sh
podman run --rm localhost/cairn:dev grep -n change-own-user-data /usr/share/polkit-1/rules.d/10-cairn-levels.rules
podman run --rm localhost/cairn:dev grep -n CHFN_RESTRICT /etc/login.defs
```

The first prints the rule's lines for the action, the second only a line
that starts with `#`.

Reports the image would send without anyone asking are off (#36,
`docs/research/network-activity.md`).
Each is a default, not a lock, so a later switch can turn it back on.
`system_files/etc/homebrew/brew.env` turns Homebrew's usage reports off,
also in the nightly updater's runs.
`cairn-flatpak-os-report-off.service` sets Flatpak's `report-os-info` to
false once, at the first start, so app downloads stop naming the system.
A drop-in keeps Tailscale's logs on the computer if anyone starts it.
In an L3 or L4 child's login, `session/child-xdg/` turns KDE's usage
reports off and hides System Settings' User Feedback page.
`build_files/check-reports-off.sh` stops the build if any of these goes,
or if a base update moves a piece they rely on.
It also keeps the base's firmware reports and the location service's
upload off.
Not a report, but checked by the same script:
`session/child-xdg/kdeglobals` also hides Family's entry in a child's
System Settings, since a Guardian's tools are invisible to children
(DESIGN §3.2).
To look yourself:

```sh
podman run --rm localhost/cairn:dev cat /etc/homebrew/brew.env
podman run --rm localhost/cairn:dev systemctl is-enabled cairn-flatpak-os-report-off.service
podman run --rm localhost/cairn:dev systemctl cat tailscaled.service
```

The first ends with `HOMEBREW_NO_ANALYTICS=1` and
`HOMEBREW_SYSTEM_ENV_TAKES_PRIORITY=1`, the second prints `enabled`, and
the third ends with `Environment=TS_NO_LOGS_NO_SUPPORT=true`.
After the first start, `flatpak config --system` says
`report-os-info: false`.
That was seen in a container of the image that ran systemd, not yet on a
computer.

The grown-up's start-menu button shows the Cairn mark (#166, first
step). Valve's look names `distributor-logo-steamdeck`, which slice 5
leads to the mark. `build_files/guardian-desktop.sh` adds the mark under
`start-here` in `/usr/share/cairn/guardian-desktop`, which every
Plasma login reads before the system's icons, and
`build_files/check-guardian-desktop.sh` asks KDE's own icon loader which
file each name finds. To ask it yourself:

```sh
podman run --rm -e QT_QPA_PLATFORM=offscreen \
    -e XDG_DATA_DIRS=/usr/share/cairn/guardian-desktop:/usr/share \
    localhost/cairn:dev sh -c 'for i in distributor-logo-steamdeck start-here; do readlink -f "$(kiconfinder6 $i)"; done'
```

Both lines print `/usr/share/icons/hicolor/scalable/places/cairn-logo-on-ink.svg`.

A grown-up chooses their picture from KDE's own (ADR-0043, "Only KDE's
pictures"). `build_files/kde-pictures.sh` removes the game art Bazzite
adds to Plasma's picture folder, and Bazzite's copies of it in
`/usr/share/pixmaps/faces`. `build_files/check-guardian-desktop.sh` stops
the build unless the folder holds exactly what `plasma-workspace` ships
there. To look yourself:

```sh
podman run --rm localhost/cairn:dev sh -c 'rpm -qf --qf "%{NAME}\n" /usr/share/plasma/avatars/* | uniq -c; ls /usr/share/pixmaps/faces'
```

It prints `18 plasma-workspace`, for KDE's 17 drawings and its `photos`
folder, then says there is no `/usr/share/pixmaps/faces`. On a computer
that still has the art, `kde-pictures.sh --dry-run` prints each path the
step would remove and removes nothing.

The boot screen is Cairn's stones building (ADR-0044, #165).
`brand/build.py` draws the Plymouth theme into `brand/image/plymouth/`,
and `build_files/boot-screen.sh` installs it, makes it the default and
builds the initramfs again, so the theme, its font and Cairn's
`initrd-release` are in it. That takes about a minute.
`build_files/check-boot-screen.sh` stops the build if any of it is
missing. To look yourself:

```sh
podman run --rm localhost/cairn:dev plymouth-set-default-theme
podman run --rm localhost/cairn:dev sh -c 'lsinitrd -f usr/lib/initrd-release /usr/lib/modules/*/initramfs.img'
```

The first prints `cairn`, the second Cairn Linux's `os-release` with
`(Initramfs)` after its name. To see the screen without restarting a VM
that runs the image, stop the login screen and show it by hand, then
take a screenshot from the host:

```sh
ssh cairn-min 'sudo systemctl stop sddm && sudo plymouthd --mode=boot --attach-to-session=no && sudo plymouth show-splash'
virsh -c qemu:///system screenshot cairn-min boot.ppm
ssh -f cairn-min 'sudo plymouth ask-for-password --prompt=test >/dev/null'
virsh -c qemu:///system send-key cairn-min KEY_A KEY_ENTER
ssh cairn-min 'sudo plymouth quit && sudo systemctl start sddm'
```

The password box takes what `send-key` types, and Enter ends it. Asked
twice with the same prompt, the second time says the password did not
work. That checks the screen as Plymouth draws it after the real root is
mounted, with Pango. The prompt for an encrypted disk comes from the
initramfs, where Plymouth draws with FreeType; to see it, give the VM a
small LUKS disk and add `rd.luks.uuid=` with its UUID to the kernel
arguments (`rpm-ostree kargs --append`), then restart.

To see a change to the theme before any image is built, show it in a
container on a virtual screen. Fedora's `plymouth-devel` carries
Plymouth's x11 renderer, Xvfb gives it a screen of any size, and nothing
needs `sudo`. From the checkout, with `OUT` a folder for the picture:

```sh
podman run --rm --security-opt label=disable \
    -v "$PWD/brand/image/plymouth:/theme:ro" -v "$OUT:/out" \
    registry.fedoraproject.org/fedora:44 bash -c '
  dnf -yq install plymouth plymouth-plugin-script plymouth-plugin-label \
      plymouth-devel xorg-x11-server-Xvfb xwd netpbm-progs \
      atkinson-hyperlegible-next-fonts
  install -Dm0644 -t /usr/share/plymouth/themes/cairn /theme/*
  plymouth-set-default-theme cairn
  Xvfb :1 -screen 0 800x600x24 & sleep 2
  export DISPLAY=:1
  plymouthd --kernel-command-line="quiet splash" --graphical-boot
  plymouth show-splash
  plymouth ask-for-password --prompt=test & sleep 2
  xwd -root -silent | xwdtopnm | pnmtopng > /out/boot.png'
```

`boot.png` shows the password prompt at 800 by 600, drawn with Pango, as
after the real root is mounted. Started with
`--debug --debug-file=/out/plymouthd.log`, Plymouth also logs the size
of every line of text it draws, which is how to tell whether a sentence
fits. It writes that file only when it quits, so run `plymouth quit`
after the picture, before the container ends. To draw as the initramfs
does, with FreeType, first move `label-pango.so` out of
`/usr/lib64/plymouth/` and `/usr/bin/fc-match` out of the way, and link
`/usr/share/fonts/Plymouth.ttf` to the brand's
`AtkinsonHyperlegibleNext-Regular.otf`. Caps Lock does not show this way.

To boot the image, switch a VM that runs stock Bazzite to it. The VM
should never have been provisioned, because provisioning's changes to
`/etc` would override the image's. Copy the image in as an archive and
switch to it:

```sh
podman save --format oci-archive localhost/cairn:dev \
  | ssh cairn-min 'cat > /var/tmp/cairn-dev.oci.tar'
ssh cairn-min sudo bootc switch --transport oci-archive /var/tmp/cairn-dev.oci.tar
ssh cairn-min sudo systemctl reboot
```

The image has no accounts of its own. The family's setup makes them, with
the menu entries, the game tiles and the Flatpaks (ADR-0038, slice 4). Copy
the checkout in and run it there; nothing needs building, but the checkout
must be the commit the image was built from:

```sh
rsync -a --exclude build --exclude .git --exclude .claude ./ cairn-min:cairn/
ssh -t cairn-min 'cd cairn && sudo ./provision/cairn-family-setup.sh --guardian bazzite --child ada --child ben:2'
ssh cairn-min sudo systemctl restart sddm
```

A VM that was provisioned by hand needs the whole move the kids' laptop
needs, from renumbering `cairn-guardian` before the switch to a last
restart: `provision/README.md`, "What the kids' laptop's move will need".
The test VM rehearsed it on 2026-11-02.

To try the Guardian tool (ADR-0040), log in at the VM's own screen as the
Guardian and open "Family" from the menu. Each change asks for the
Guardian's password; `journalctl -t cairn-guardian -t cairn-family` shows
what happened. Run it from the Plasma session, not over ssh: polkit asks
only an active session at the computer.

Some tests need what a container build does not have, so they skip
themselves there: two give-up tests need user namespaces or a systemd user
manager, the `copy_games`, `share_tools` and `share_games` tests that
copy by reflink need a folder that can reflink (btrfs or XFS), one
`provision` test reads `sysusers.d` and
`build_files/`, which the build stage does not copy, the
`hideuserspage`, `kdepictures` and `check_base` tests run scripts from
`build_files/`,
and the `polkit_rules` tests that run the
levels rule with `node`, which the build stage does not install.
The `build_iso` test checks `tools/build-iso.sh`, which the build stage
does not copy, so every one of its cases skips there.
The build log lists every skip under
"Tests skipped in the build stage". Run `ctest` on the host before
building an image; it is the only place those tests run.

The build stage copies only what CMake and the tests read. From
`system_files/` that is one file, `usr/lib/tmpfiles.d/cairn.conf`, which a
`family_setup` test reads; copying only that file means editing the rest of
`system_files/` does not force a full recompile. `.containerignore` keeps
build folders, keys, tool caches and `.git` out of the build context at
any depth, and `.claude/` at the top of the checkout only, so a build
folder or a key anywhere in the checkout
does not reach podman's storage.

## Moving the base

The `Containerfile` names one build of Bazzite as the image's base
(#320):

```
ARG BASE_IMAGE=ghcr.io/ublue-os/bazzite:stable-<version>@<digest>
```

The digest decides which image podman uses.
It starts with `sha256:`.
The tag beside it is Bazzite's own name for that build, and it tells
people the version.
podman does not read the tag.
`build_files/check-base.sh` does: beside a digest, the tag must be the
version the base gives for itself in `os-release`, alone or after
`stable-`, or the build stops.
A tag with no dotted number in it, such as `stable`, names no build and
is not compared.
Neither is a name with no digest, such as `localhost/my-base:1.2`:
podman read that tag, so the tag is the image.
So a copy on the PC under a wrong dated tag, named with no digest, goes
unseen.
The image's `OSTREE_VERSION` still says which Bazzite it is.
Nothing moves the pin by itself.
A person moves it on purpose, in the steps below, until P1-3 decides who
renews it (ADR-0006, #37).

1. Find the version and the digest of the Bazzite to move to.
   For the one `stable` names today:

   ```sh
   skopeo inspect --no-tags docker://ghcr.io/ublue-os/bazzite:stable \
     | jq -r '.Labels["org.opencontainers.image.version"], .Digest'
   ```

   It prints the version, then the digest with `sha256:` in front; use
   the digest whole.
   The command needs the packages `skopeo` and `jq`, which the Toolchain
   list above does not name.
   skopeo takes a name with a tag or with a digest, not with both.
   podman takes both.

2. Build main on it, with nothing from the cache and under a tag of its
   own:

   ```sh
   base='ghcr.io/ublue-os/bazzite:stable-<version>@<digest>'
   version="dev.$(date +%Y%m%d)-$(git rev-parse --short HEAD)"
   podman build --no-cache -t localhost/cairn:new-base \
     --build-arg BASE_IMAGE="${base}" \
     --label org.opencontainers.image.revision="$(git rev-parse HEAD)" \
     --label org.opencontainers.image.version="${version}" \
     --build-arg CAIRN_VERSION="${version}" \
     .
   ```

   podman downloads the base by its digest.
   The build runs every test, every check and the lint, and stops at the
   first one that fails.
   Mend what stops, and keep main building on the base it has until the
   pin moves.
   Then read the image's base label and its `OSTREE_VERSION` back, as
   "Building the image" shows: both must name the new base.

3. Run `ctest` on the host, and on the new image run each "To look
   yourself" under "Building the image".

4. Start the new image in the VM and look at it: the boot screen, the
   login screen, a child's tiles and one game, a Guardian's desktop and
   Family.
   "Building the image" says how to switch a VM to an image.
   A container shows none of these, and trouble from a new kernel, Mesa
   or Plasma is first seen there.

5. Only then change `BASE_IMAGE` in the `Containerfile`, the tag and the
   digest together.
   Bring the dated lines up to date in the same change: the paragraphs
   below that name the base the pin is on, the day it was made and the
   first Sunday Bazzite's rule can delete it, and the date in the
   ROADMAP's row for this risk (§7).
   Say in the pull request what was looked at on the new base and what
   was not.

On 2026-12-09 the pin went in at Bazzite 45.20261117.1, the base of the
images the VM ran on 2026-12-07 (#332).
That day's `stable` was 45.20261207.
Main built on it too, and every test, every check and the lint passed.
That image was not started in a VM, so the pin did not move to it.

Bazzite does not keep a dated image for ever.
Its clean-up job (`.github/workflows/clean.yml` in `ublue-os/bazzite`,
as read on 2026-12-09) runs every Sunday, and it can be started by hand
on any day.
It deletes images older than 90 days, all but the seven newest of
those.
The registry's list of tags agreed that day: the oldest dated `stable`
tag was 93 days old.
The job counts the 90 days from the day GitHub last changed the image's
entry, which is the day the image was made or a later one.
For the pin of 2026-12-09, Bazzite 45.20261117.1, made on 2026-11-17,
the ninetieth day is 2027-02-15 at the earliest.
The first Sunday run after that day is the one of 2027-02-21, and a run
started by hand could come sooner.
The seven images the job keeps should not include the pinned one: by
the dates in that day's list of tags, 25 builds of Bazzite's testing and
unstable streams are newer than it and will be past 90 days by
2027-02-21 too.
Bazzite can change the rule at any time.
So move the pin before its base is twelve weeks old.

A build on the pinned base can stop sooner than that.
The build stage takes Qt's headers from Fedora's repositories as they
are on the day, and stops if they are not exactly the Qt the base ships
(`build_files/build-deps.sh`).
Once Fedora publishes a newer Qt, the pin has to move to a Bazzite that
ships it.

The pin fixes the base, not every package in the image.
`build_files/packages.sh` adds its packages from the same repositories,
as they are on the day.
On the pinned base, an image built on 2026-11-17 and one built on
2026-12-09 differed in four packages that came that way: `sddm-breeze`
and `sddm-wayland-plasma`, 6.8.3 then 6.8.4 over the base's Plasma
6.8.3, and `fluidsynth-libs` and `xdg-desktop-portal-wlr`.

podman finds the pinned base on a PC only while the copy there has a
name in Bazzite's repository.
A copy the build itself downloaded has one that stays, its digest.
A copy that came from `podman pull ghcr.io/ublue-os/bazzite:stable` has
`stable` as its only tag, and the next pull of `stable` takes its name
away.
The copy stays on the disk, but the pinned name no longer finds it.
The next build asks the registry for the base again, and stops there
once the registry no longer has it.
Give such a copy Bazzite's dated tag, which no pull moves:

```sh
pin="$(sed -n 's/^ARG BASE_IMAGE=//p' Containerfile)"
podman image exists "${pin}" && podman tag "${pin}" "${pin%%@*}"
```

It needs no network, and it does nothing where podman finds no copy.
For a copy that has already lost its name, find its id by the digest and
tag that:

```sh
podman images --all --digests | grep "${pin##*@}"
podman tag <id> "${pin%%@*}"
```

Both were tried on 2026-12-09 with a small image in a store of its own,
not with Bazzite on the dev PC.

When the pinned base is gone from the registry:

- A PC still builds while podman finds its own copy of the base, because
  it then does not ask the registry.
  `podman image exists "$(sed -n 's/^ARG BASE_IMAGE=//p' Containerfile)"`
  succeeds when it does.
  Give the dev PC's copy a name that stays, as above, and do not remove
  that image.
  A copy the build downloaded shows in `podman images` with no tag, as
  `<none>`.
- A PC that does not have it stops at the first `FROM`, with an error
  that ends in `manifest unknown`.
  That is what a digest the registry never had gave on 2026-12-09.
  Nobody can download a deleted base again.
  Move the pin to a base the registry still has, with the steps above.
  An older commit can then be built only on another base, given with
  `--build-arg BASE_IMAGE=...`.
- A computer that already runs an image is not affected, because an
  image holds its base.

## Building the installer

ADR-0050 (proposed) replaces what this section describes with an
installer image Cairn builds, made into the ISO by image-builder's
generic ISO type.
lorax's `mkksiso` then adds a kickstart that queues Universal Blue's
Secure Boot key.
Until its third slice lands, the ISO is made as below.

The installer ISO is made from `localhost/cairn:dev` by
bootc-image-builder, with the settings in `disk_config/iso.toml`
(ADR-0038, slice 6). The builder needs root, so build the image first
without it, then run the one script with `sudo` from your own account:

```sh
systemd-inhibit --what=idle:sleep --why="Building Cairn ISO" \
  sudo tools/build-iso.sh
```

`systemd-inhibit` keeps the PC from sleeping while it runs.
It copies the image into root's storage, unless root already has that
exact image, runs the builder pinned in `cairn.env`, and gives the result
back to you. It writes `output/bootiso/cairn-<version>.iso`, its checksum
beside it as `cairn-<version>.iso.sha256`, the builder's plan as
`output/manifest-anaconda-iso.json`, and its own log as
`output/build-iso.log`. The last lines name the ISO and its size,
and the Cairn version and commit from the image's labels.
It needs the internet, since the builder downloads Anaconda's packages
from the image's own repositories. Allow about 60 GB free while it runs:
root's copy of the image is 12 GB and stays, and the builder's working
store is about as large again and goes. The ISO is about 6 GB.
`sudo podman rmi localhost/cairn:dev` frees root's copy.

**The ISO is named for the Cairn it holds** (#327), such as
`cairn-dev.20261102-e005b7a.iso`, so two USB sticks can be told apart by
their file.
The version is the image's `org.opencontainers.image.version` label, and
the script makes sure it is the one Family's About page will show on the
installed computer.
The checksum file names the ISO without a folder, so
`sha256sum -c cairn-<version>.iso.sha256` checks a copy from whichever
folder holds the two files.
Once the builder has finished, the script empties `output/bootiso` and
puts the new ISO in, so the folder holds one ISO.
A run that stops before that, also when the builder fails, leaves the
last ISO where it was.
The builder's own name for it, `install.iso`, is no longer kept: until
2026-12-09 every ISO had that name, whatever it held.

The script builds an ISO to give away only when the image and the
checkout can stand behind that name.
ADR-0050 calls an ISO to give away the family's ISO.
These checks say which Cairn an ISO holds.
They do not say it may leave the family: that waits for P1-14, the
Guardian audit (#86) and child test 2 (P1-17), as ADR-0031 says.
Before it makes or copies anything, it stops with one line that says
what to do when:

- podman cannot look at `localhost/cairn:dev`, as when no image of that
  name was built; this one stops a test ISO too;
- the image has no version label or no commit label, as after a plain
  `podman build`;
- the version does not fit a file name.
  One that fits starts with a lower-case letter or a digit and goes on
  with lower-case letters, digits, `.`, `_` and `-`, at most 64
  characters in all;
- `IMAGE_VERSION` in the image's `os-release` is missing, or is not the
  label's version, because that is the one the About page shows;
- the checkout is not at the image's commit;
- git was told not to look at a file, with
  `git update-index --skip-worktree` or `--assume-unchanged`.
  It lists such files, changed or not;
- the checkout has changes that are not committed.
  It lists them: a changed file as `git status --short` does, and a new
  file or folder after `??`.

When podman or git cannot answer at all, what it said stands above the
line.

The script reads the image's id first, and the labels and `os-release`
by that id.
Root's copy must be that image too, or the script stops before the
builder starts, so an image built again under the same name while it
runs is not built in its place.
Only a second run as root, such as another `sudo tools/build-iso.sh`,
could change root's copy after the script has checked it, so run one
build at a time.

The image does not record whether its checkout had changes when it was
built, so the last three look at the checkout as it is when the ISO is
made.
For the last two the script runs the three commands under "Building the
image", as you and not as root.
The three stops catch a checkout that has moved on since the image was
built.
They catch a changed `disk_config/iso.toml` or `cairn.env`, which go
into the ISO itself, also when git was told not to look at the file.
The builder is then given `disk_config/iso.toml` as the image's commit
holds it, so a change saved while the script runs never reaches an ISO
to give away.
They catch a new file nobody has added to git yet.
Only `.containerignore` says which new files do not count, so
`.claude/`, `build/` and `output/` do not, and a new file anywhere else
does, also one that `.gitignore`, `.git/info/exclude` or an ignore list
of your own hides.
They catch a change inside the Footpath submodule.
Four git settings of your own would hide a change from `git status`:
new files not shown, submodules passed over, file modes not compared,
and your own ignore list.
A fifth, Footpath taken as not active, would hide a file in it that git
was told not to look at.
The script gives git its own answer for each.

They cannot catch:

- a change that was there when the image was built and is gone since;
- an image built from another checkout at the same commit;
- a new file in a `.claude` folder below the top of the checkout.
  podman reads the line `.claude/` in `.containerignore` as the top
  folder only, so the build is given such a file; git reads the same
  line as a folder at any depth, and passes the file over;
- a new file inside the Footpath submodule that the submodule's own
  `.gitignore` or `info/exclude` hides;
- a new folder that holds nothing, or nothing but what the build leaves
  out;
- anything else that git itself does not see.
  The script sets back the five settings above and no others.

So the rule in "Building the image" stands: build the image from a
checkout where those three commands print nothing, and make the ISO
from that checkout.

**A test ISO** is built from any image, whatever the checks above would
say:

```sh
sudo tools/build-iso.sh --test
```

It goes in `output/test/bootiso/`, so it never takes the place of the
one to give away.
Its name starts with `test`: `test-cairn-<version>.iso`, or
`test-cairn.iso` when the image has no version that fits.
The name of an ISO to give away always starts with `cairn-`, whatever
its version says, so neither is taken for the other.
The script's last lines say that it is a test.

How long it takes, measured on the dev PC on 2026-10-21 and 22:

- Copying the image into root's storage takes about 5 minutes, once.
  The next build of the same image skips it.
- The builder downloads about 950 packages from Fedora.
  On a fast connection the whole installer step takes about 6 minutes.
  The first build's download was slow: the build ran about six hours and
  then failed (next item).
- A slow download can fail when Fedora replaces a package while the
  build runs.
  The build then stops with "error running osbuild: exit status 1", after
  downloads that failed with 404.
  Run it again: root's copy is reused, and the builder plans with the new
  packages.

The installer asks before it touches a disk.
It is set up to make no account, so a computer installed from it should
boot to the login screen with nobody to log in, until the first-boot
wizard exists (P1-6).
That install has not been tested yet; only the test ISO has.

**A test ISO for the VM** carries a test Guardian. Its config is private:
keep it outside the checkout, and never commit it.
Keep it out of `/tmp` too, because `/tmp` is cleared on restart;
`~/.local/share/` is one place. Start from
`disk_config/iso.toml`, take `org.fedoraproject.Anaconda.Modules.Users`
out of `disable` and put it in `enable`, and add to the kickstart:

```
group --name=cairn-l1 --gid=461
group --name=cairn-l2 --gid=462
group --name=cairn-l3 --gid=463
group --name=cairn-l4 --gid=464
group --name=cairn-guardian --gid=465
user --name=guardian --groups=wheel,cairn-guardian --iscrypted --password=<openssl passwd -6 output>
sshkey --username=guardian "<the dev PC's public key>"
rootpw --lock
services --enabled=sshd
```

The groups come first, with their fixed numbers, because the image only
makes them at first boot (ADR-0038, "A first account"). Pass the config
to the script:

```sh
sudo tools/build-iso.sh /path/to/test-config.toml
```

An ISO from any config but Cairn's own is a test ISO, with or without
`--test`, because it holds a password and a key.
It goes in `output/test/bootiso/`, apart from the one to give away.
Its name is `test-cairn-<version>.iso`, or `test-cairn.iso` when the
image has no version that fits.

**Installing it in a VM** needs no `sudo`. qemu cannot read your home
folder, so upload the ISO into libvirt's own pool, which libvirt writes as
root. Then make a new VM, UEFI with Secure Boot off as on `cairn-min`,
since the base's kernel is signed with Universal Blue's key:

```sh
iso=$(echo output/test/bootiso/test-cairn*.iso)
virsh -c qemu:///system vol-create-as default cairn-install.iso \
  "$(stat -c %s "$iso")" --format raw
virsh -c qemu:///system vol-upload --pool default cairn-install.iso "$iso"
virt-install --connect qemu:///system --name cairn-iso \
  --memory 4096 --vcpus 2 --cpu host-passthrough \
  --disk pool=default,size=64,format=qcow2 \
  --boot uefi,firmware.feature0.name=secure-boot,firmware.feature0.enabled=no,firmware.feature1.name=enrolled-keys,firmware.feature1.enabled=no \
  --graphics spice --video virtio --osinfo fedora-unknown \
  --cdrom /var/lib/libvirt/images/cairn-install.iso --noautoconsole
virt-viewer --connect qemu:///system cairn-iso
```

The installer first asks for a language; press Continue.
On the summary, open Installation Destination, Keyboard and Time & Date,
and press Done in each; Installation Destination says "Kickstart
insufficient" until you do.
When it finishes, do not press Reboot System: a reboot from inside the VM
starts the installer again.
Power the VM off fully instead, then start it, and it boots its own disk:

```sh
virsh -c qemu:///system shutdown cairn-iso
virsh -c qemu:///system start cairn-iso
```

To upload a new ISO, first `virsh -c qemu:///system vol-delete --pool
default cairn-install.iso`. After the install, find the VM's address with
`virsh -c qemu:///system domifaddr cairn-iso` and log in with
`ssh -i ~/.ssh/<key> guardian@<address>`. Then check what slice 6 lists:
`efibootmgr`, the boot menu titles, `hostnamectl`, and
`getent group cairn-guardian`, which should say 465.

## Quality gates

Run these before every commit that touches code. Each one is a single
command with no options to remember, and each exits non-zero on failure.

```sh
cmake --preset debug && cmake --build --preset debug   # warnings are errors
ctest --preset debug                                    # Qt Test, sanitizers on
git clang-format --diff --staged                        # empty output = clean
clang-tidy -p build/debug $(git ls-files '*.cpp')       # .clang-tidy, errors on any warning
cmake --build --preset debug --target all_qmllint     # qmllint over every QML module
for f in $(git ls-files '*.qml'); do
  /usr/lib64/qt6/bin/qmlformat "$f" | diff -q - "$f" || exit 1
done
python3 brand/build.py --check                          # tokens.json -> outputs, byte-identical
python3 tools/kidscan/tests/test_kidscan.py
```

Translations: `lupdate` collects every `tr()` and `qsTr()` string into the
`.ts` file that lives beside the component (ADR-0007). The first CMake
project (P0-5) wires it in as a target and creates `launcher/i18n/`; the
command it runs is

```sh
/usr/lib64/qt6/bin/lupdate launcher -ts launcher/i18n/launcher_en.ts
```

Formatting in place, when a gate fails: `git clang-format` for the staged
C++ hunks, `/usr/lib64/qt6/bin/qmlformat -i file.qml` for QML,
`python3 brand/build.py` to regenerate the brand outputs.

## Git identity and sign-off

Set your own name and email once (`git config --global user.name` and
`user.email`) and use the same identity on every commit; a consistent
pseudonym and a GitHub noreply address are fine. `git commit -s` adds the
DCO trailer (ADR-0005). Git has no setting that adds it on every commit
(`format.signOff` only affects `format-patch`), so keep `-s` a habit or
enable the sign-off lines in the sample `prepare-commit-msg` hook git ships.
Work an AI agent committed has no sign-off; squash-merge its pull request
and add yours to the squash commit's message (ADR-0022, `GOVERNANCE.md`).
Pushes go over HTTPS through `gh auth git-credential`, so no SSH key is
needed, and GPG or SSH signatures are not required.

## Reading the code as a learner

- Every C++ or Qt concept is explained once, in the commit or PR that
  introduced it (CLAUDE.md, "Explain the new thing once"). `git log -p` on a
  file is the textbook for that file.
- Qt Creator's "Follow Symbol Under Cursor" (F2) answers "where is this
  defined" faster than any search.
- The Qt 6 documentation is installed by `qt6-doc` and browsable in Qt
  Creator's Help mode, offline.

## What the dev PC cannot measure

Nothing measured on a laptop with 30 GB of RAM and a discrete GPU is a floor
number. Nested compositor runs are for behaviour only; wlroots reads
`WLR_RENDER_DRM_DEVICE` if you want them on the integrated GPU. The 4 GB
floor is the VM; the graphics floor is the test laptop.

## Fonts

Both are in the plain Fedora repos, so the image build can `dnf5 install` them
without any third-party repo:

| Package | Version | Repo | Licence |
|---|---|---|---|
| `atkinson-hyperlegible-next-fonts` | 2.100 | Fedora 44 | OFL-1.1 |
| `atkinson-hyperlegible-mono-fonts` | 2.100 | Fedora 44 | OFL-1.1 |

```sh
sudo dnf install atkinson-hyperlegible-next-fonts atkinson-hyperlegible-mono-fonts
```

Note the family names. The package ships **Atkinson Hyperlegible Next**, the
Braille Institute's second-generation family, not the original "Atkinson
Hyperlegible" the brand guide names and Google Fonts serves. fontconfig has no
alias from the old name, so `fc-match "Atkinson Hyperlegible"` silently
returns Noto Sans. The QML and CSS tokens use the family name the installed
font actually reports (`fc-list | grep -i atkinson`), and the brand guide
should say "Next" (issue #20). Both faces are published under the SIL Open
Font License, which permits redistribution in the image (ROADMAP §7).

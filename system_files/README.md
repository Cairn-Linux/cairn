# system_files

Files copied verbatim over `/` in the image by `build_files/build.sh`,
all but this README.
Mirror the target filesystem:
`system_files/usr/lib/example.conf` lands at `/usr/lib/example.conf`.

Every file Cairn builds or ships from `session/`, `greeter/` and the other
folders is installed by `cmake --install` in the Containerfile's build
stage, at the place `cmake/CairnInstall.cmake` names (ADR-0038).
Provisioning installs those same files on a machine set up by hand.
Only a file the image needs and provisioning does not belongs here:

- `usr/lib/sysusers.d/cairn.conf`: the level groups and
  `cairn-guardian`, with fixed numbers. Provisioning reads the numbers
  from here too, and a computer with this file runs the image.
- `usr/lib/tmpfiles.d/cairn.conf`: `/var/lib/cairn`, its folders,
  among them the tools folder a Save copies Steam's tools into
  (ADR-0046), `/var/lib/faillock`, setgid so every count stays in group
  root (ADR-0053), the folder for the family's menu entries, and the
  folder for the first-run step's two notes (ADR-0062).
- `usr/lib/systemd/system-preset/40-cairn.preset`: SDDM, not Plasma Login
  Manager, after a first boot's presets, the Flatpak unit below
  enabled, Plasma Setup's own unit off and Cairn's first-run path unit
  on (ADR-0062).
- `usr/lib/systemd/system/cairn-first-run.service`,
  `cairn-first-run.path` and `sddm.service.d/20-cairn-first-run.conf`:
  run `cairn-first-run` before every start of the login screen, and
  when Plasma Setup writes `/etc/plasma-setup-done` (ADR-0062,
  proposed).
  On a computer with no account the step lets KDE Plasma Setup start in
  place of the login screen, and it makes the one account Plasma Setup
  made the Guardian.
  `build_files/build.sh` enables the path unit, turns Plasma Setup's own
  unit off and makes the link in `/etc/sddm.conf.d`;
  `build_files/check-first-run.sh` stops the build if a piece is
  missing.
- `etc/homebrew/brew.env`: Homebrew's usage reports off, also in the
  nightly updater's runs, and this file read after the owner's own, so
  it wins (#36).
  A Guardian's switch can change it later.
- `usr/lib/systemd/system/cairn-flatpak-os-report-off.service`: sets
  Flatpak's `report-os-info` to false once, at the first start, so app
  downloads stop naming the system (#36).
  The setting is in `/var/lib/flatpak`, which an image cannot ship.
  A file in `/var/lib/cairn` keeps it from running again, so a later
  change is never undone.
  `build_files/build.sh` enables it.
- `usr/lib/systemd/system/tailscaled.service.d/cairn-no-logs.conf`:
  Tailscale's logs stay on the computer if anyone starts it (#36).
  `TS_NO_LOGS_NO_SUPPORT=false` in `/etc/default/tailscaled` wins over
  it.
- `etc/xdg/kcm-about-distrorc`: empty, so System Settings' About page
  takes the name, logo and website from `os-release` instead of
  Bazzite's copy of this file.
- `etc/xdg/plasma-workspace/env/cairn-icon-cache.sh`: clears a
  Guardian's Plasma icon cache at login after an update changed the
  image's icons, which Plasma cannot tell on its own.
- `etc/xdg/plasma-workspace/env/cairn-guardian-icons.sh`: puts
  `/usr/share/cairn/guardian-desktop`, Cairn's own icons for the
  Guardian's desktop, first in `XDG_DATA_DIRS` at every Plasma login
  (the Guardian's and an L3 or L4 child's), so its `start-here` is the
  Cairn mark (#166). `build_files/guardian-desktop.sh`
  fills the folder.

`build_files/check-reports-off.sh` stops the build if the Homebrew,
Flatpak or Tailscale file above is missing or loses its line, or the
unit is no longer enabled.
A computer set up by hand with `provision/` gets none of those three, so
its Homebrew reports, Flatpak's line and Tailscale's logs stay on, as in
Bazzite, until it moves to the image.

Packages, fonts among them, are installed by dnf in
`build_files/packages.sh`, not copied here.

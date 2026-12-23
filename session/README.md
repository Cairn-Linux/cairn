# session

Login-to-session plumbing. Makes "level is a property of the account"
(DESIGN §3, §4.3) true on a real Linux system.

What is here:

- `labwc/`: the kiosk compositor's configuration. `rc.xml`: no titlebars on
  any window, Wayland or X11; no default key or mouse bindings, only
  Super+Q, the child's way out of an app (ADR-0019), Ctrl-Alt-Home,
  the grown-up's way out of a stuck one (ADR-0018), and a laptop's volume
  keys, which run `bin/cairn-volume` (#43, #171), Mute only when the key
  comes up, so a held Mute toggles once; Ctrl+F5
  kept from every app by a binding that does nothing, so it no longer
  opens ScummVM's own menu, whose Return to Launcher leads to ScummVM's
  game manager (#215), though by ScummVM 2.0.0's source plain F5 still
  does in SCUMM games, as does F5 held down before Ctrl in any game; no
  window gets focus by asking for it; a window rule that makes the launcher
  fullscreen on sight; one that maximizes any ScummVM window, so a game
  whose Steam entry loses its config still fills the screen; and rules
  that iconify Steam's own windows on
  sight while leaving the launcher able to hear about them
  (`docs/research/steam-containment.md`). `environment`: the XKB option
  that takes the Ctrl-Alt-Fn VT-switch keysyms out of the keymap, because
  labwc switches VTs in code and offers no other way to stop it; and the
  kiosk's `PATH`, the system's folders only, which labwc sets before it
  starts anything. So the commands its keys run, the launcher and what
  the launcher runs by name are never looked up in the child's own home,
  where the login's `PATH` begins (#244). Steam, which the launcher
  starts as a service, gets the user manager's `PATH` instead. labwc
  would also read an `environment.d` folder here, so there is none.
  `autostart`: one line, `cairn-volume-bar &`, which labwc runs with `sh`
  just after it starts the launcher, so the kiosk's volume bar
  (`../volumebar/`, ADR-0064) waits out of sight for the whole
  session. There is no `shutdown` file, which labwc would run as it ends.
  Fullscreen is the compositor's decision, made per session, never a
  launcher option.
- `bin/cairn-session`: the dispatcher (ADR-0012). Reads the account's
  groups and execs labwc with the launcher for `cairn-l1` and `cairn-l2`,
  or `startplasma-wayland` for everyone else. An administrator
  (`cairn-guardian` or `wheel`) gets Plasma whatever else they are in
  (ADR-0023); an account in two level groups gets the more restricted
  session. Before the kiosk it starts the
  child's sound (`pipewire-pulse.service`, which brings PipeWire and
  WirePlumber), because the first app of a session hung while PipeWire
  started on demand (#87); Plasma starts its own. The kiosk's output goes
  to the journal as `cairn-kiosk`, so it outlasts the next login (#122);
  without a journal the session starts all the same. It leaves `PATH` as
  the login gave it, so Plasma keeps the login's; the kiosk's own comes
  from labwc's `environment` file (#244). A child's language is the one
  a Guardian chose in Family (ADR-0058, #299): for an L3 or L4 child it
  adds `child-xdg/`, then the child's own folder in
  `/var/lib/cairn/locale`, to the end of `XDG_CONFIG_DIRS`, after
  `/etc/xdg`, so Plasma starts in that language and hides its Region &
  Language page; for the kiosk it exports the language from the same
  file. A grown-up and an account Cairn did not make are left alone.
- `child-xdg/kdeglobals`: KDE Kiosk entries for an L3 or L4 child's
  Plasma only, installed in `/usr/share/cairn/child-xdg`. Each is locked
  on its own with `[$i]`, so the base image's locked group in
  `/etc/xdg/kdeglobals` still applies: no Region & Language page, and no
  Configure Language in the menus of KDE's apps. It also hides System
  Settings' User Feedback page (#36), and Family's entry there, since a
  Guardian's tools are invisible to children (DESIGN §3.2). It is a
  hide, not a wall (ADR-0058, Known limits).
- `child-xdg/KDE/UserFeedback.conf`: KDE's usage reports off in the same
  logins, for Plasma, Dolphin, Kate and every other KDE program (#36).
  Qt takes the first file with the switch: the child's own file of that
  name, then `/etc/xdg`, then KDE's profile folder, then this one. So a
  child's own file can turn the reports back on, and
  `build_files/check-reports-off.sh` stops the build if either system
  folder gets a file that sets it.
- `bin/cairn-give-up`: the grown-up's way out of a stuck program
  (ADR-0018, #41). Ctrl-Alt-Home in the kiosk runs it; it SIGCONTs, then
  SIGTERMs, then SIGKILLs the launcher's app scopes (`cairn-app-*.scope`,
  ADR-0025, #98), which hold a native program such as ScummVM and whatever
  it started, and the roots a Flatpak app or a Steam game moves into: a
  process called exactly `bwrap` for a Flatpak app, and for a Steam game
  Steam's reaper (a process called exactly `reaper`, started with
  `SteamLaunch`) with the container it started. Steam's own
  interface runs in a sandbox called `srt-bwrap` under no reaper, so it is
  never matched (#117). All of it is in the child's own session, so a frozen
  app ends and the frame and the Steam client stay up. Then it writes
  `$XDG_RUNTIME_DIR/cairn/give-up`, which the launcher watches, so the tiles
  come back even if a window it was waiting on never closes (ADR-0026).
  It looks for these when the keys are pressed and again just before
  the SIGKILL, takes only what began before the press, and writes the
  time of the press into the file, so a tile the child taps before the
  SIGKILL two seconds later starts and stays, and an app that was still
  starting at the press is still ended (ADR-0055, #287).
  It also ends the `app-flatpak-*.scope` a Flatpak app moves into before
  its `bwrap` starts. The time is read from `/proc/uptime`, a clock the
  network cannot set back.
- `bin/cairn-log-out`: the child's Log out (ADR-0021, #44). The launcher
  runs it when the child confirms. It asks a running Steam client to shut
  down, then ends the child's own account with `loginctl terminate-user`,
  so no app or Steam client is left for the next person. Just before that
  it asks SDDM for a login screen, as Plasma's Switch User does. Otherwise
  SDDM goes back to the last session still open, which after a grown-up's
  Switch User is the grown-up's lock screen (#213).
- `bin/cairn-volume`: a laptop's volume keys (ADR-0064, #171). labwc
  runs it with `up`, `down` or `mute` for each press, and again for each
  repeat while Up or Down is held, 25 times a second. Up turns a muted
  speaker back on, then steps up 5%, never past 100%: a child whose sound
  is off presses up first, and before this a muted speaker went up in
  silence. Down steps down 5% and leaves a muted speaker muted. Mute turns
  the sound off or on. It asks WirePlumber's `wpctl` to do each of these
  for the default speaker, in the C locale, and gives each run two seconds
  at most. Only one press runs at a time: it takes a lock,
  `$XDG_RUNTIME_DIR/cairn/volume.lock`. A press of Up or Down that comes
  while another is still at work is dropped, so a held key never piles up
  programs, and a slow computer steps more slowly and stops where the key
  was let go. A quick second tap is dropped the same way, and the bar
  shows the level, so the child can press again. Mute never repeats, so a
  Mute waits its turn, five seconds at most, and two quick taps turn the
  sound off and back on. Then it asks `wpctl get-volume` and writes the
  answer's first line, such as `Volume: 0.42 [MUTED]`, or an empty line
  when wpctl gave none, into `$XDG_RUNTIME_DIR/cairn/volume-bar`, which
  the volume bar watches, still under its lock, so the file always ends
  with the newest state. It writes only while the bar holds its lock on
  that file, so a bar that crashed is not written to in vain. No bar, no
  lock, a `flock` that fails and a `wpctl` that fails never stop the
  volume keys; what failed, and a press no bar was there to show, go to
  the journal as `cairn-kiosk`.
- `bin/cairn-steam-visit`: a grown-up's way into a child's own Steam from
  their own Plasma login (ADR-0032, proposed). The Guardian runs it through
  `pkexec`, which asks for their password each time (on a fresh install
  of the image its box offers no fingerprint yet, #264, ADR-0032); one
  root process then lasts for the whole visit. The helper checks that an
  administrator asked, from their active session, about a child who is
  logged out, lists the child in `/run/cairn/steam-visits` so PAM refuses
  their login, and starts cage as the child, in a session of the child's
  own, on the Guardian's Wayland socket, with Steam inside. It finds that
  socket itself: the one socket the Guardian made in their runtime
  directory named `wayland-` and a number, such as `wayland-1`, and never
  a link (ADR-0032). The cage is a
  copy the child may run but not read, so no other program of the child
  can take its connection to the Guardian's desktop. Done on stdin, the
  end of stdin, cage or Steam ending, a login of the child's and a signal
  all run the same close: Steam's own shutdown, then the child's session
  ended, then nothing of the child's left running. It says how the visit
  is going on stdout and writes a line to the journal as
  `cairn-steam-visit` when a visit opens and closes. The Guardian's
  window, "Steam for <child>" in their menu, runs it (`../guardian/`); a
  Guardian can also run it from a terminal in their own session:
  `pkexec /usr/local/libexec/cairn/cairn-steam-visit CHILD`, then type
  `done`. Its second mode, `--copy-games CHILD --all` or `--copy-games
  CHILD APPID...`, runs as root and never through `pkexec`: provisioning
  runs it from a terminal, and on the image `cairn-family save-games`
  runs it as a system job with `systemd-run` (ADR-0041). It takes the same list, runs
  `../provision/cairn-copy-games.py` as the child, and passes on only that
  program's fixed lines (ADR-0033), those about Steam's tools among them
  (ADR-0046). It notes each line but `have` and `tool-have`, and why a
  copy was refused or failed, in the journal. A visit tried meanwhile is
  refused with `copying`, and the Guardian's window says games are being
  copied. Its third mode, `--log-out CHILD`, also root's alone, only logs
  a child out for a grown-up who will choose their games next: under the
  same list it asks the child's Steam to save and quit, ends their
  sessions and kills what is left after 15 seconds, saying `logging-out`,
  `logged-out` and `finished`, or `refused stuck` when a program would not
  end. It marks the list as a logout's, so a visit, a copy or another
  logout meanwhile is refused with `logging-out`. On the image `cairn-family log-out` runs it as a system job
  (ADR-0041).
- `pam.d/`: `cairn-steam-visit`, the session a visit runs in, which no one
  logs in through; `login`, Fedora's console login with the line that
  refuses a child on a visit, as the greeter's file has; and
  `kde-fingerprint`, the lock screen's fingerprint service, which ends
  before faillock counts when there is no reader (#283, ADR-0051).
- `logind.conf.d/10-cairn-power.conf`: the power button (ADR-0018). A tap
  is ignored, a five-second hold powers off in order, and no program's
  shutdown lock stops the hold (`PowerKeyIgnoreInhibited=yes`, ADR-0049).
- `sessions/cairn.desktop`: the one session entry the greeter offers.
- `sddm/`: the display manager's configuration (ADR-0016). `SessionDir`
  names only Cairn's session directory; `pam.d/sddm` is Fedora's stock file
  plus the two lines that let `cairn-l1` and `cairn-l2` in without a
  password, never an account also in `cairn-guardian` or `wheel`
  (ADR-0023), and one that refuses a child whose Steam a grown-up has open
  (ADR-0032). Nobody is hidden (ADR-0020); the theme is `../greeter/`, and
  `GreeterEnvironment` puts Cairn's QML directory on its import path.
- `security/faillock.conf`: the lockout after wrong passwords (ADR-0020).
  Fedora's defaults, but the count kept in `/var/lib/faillock`, which a
  reboot does not clear. Provisioning turns on `authselect`'s
  `with-faillock` and labels the directory for SELinux.
- `polkit/rules.d/10-cairn-levels.rules`: what a child's session may ask
  the system to do (#35). Fedora lets any user at the console power off,
  mount a USB stick, change Wi-Fi and update Flatpaks. This rule answers
  first, keyed off the level groups: NO at every level for Wi-Fi and
  network changes, Flatpak, PackageKit and rpm-ostree, and malcontent's own
  parental-control settings, which DESIGN §3.2 gives the Guardian; NO at
  L1 and L2 for power-off, reboot, suspend, hibernate and udisks2, which
  nothing in the kiosk offers. Also NO at L1 and L2 for logind's `chvt`,
  which moves the screen to another session, and for logind's lock on the
  power key, which stops the power button's five-second hold (ADR-0049).
  L3 and L4 keep Fedora's defaults for power and removable media, since
  Plasma's menu offers them. Also NO at every level for systemd's
  `manage-units` when the unit is one of the system updater's,
  `uupd.service`, `uupd-manual.service` or `uupd.timer`, whatever is
  asked of the unit: Universal Blue's own `uupd.rules` says yes for the
  two services to any account, and updates are the Guardian's (#265).
  Every other unit keeps systemd's default, and the timer still starts
  the nightly update by itself. One limit is known: polkit keeps a
  password that a grown-up types in a child's session for another unit,
  for the program that asked and for a while, and that program can then
  manage these units too (`docs/research/kiosk-containment.md`). The
  image's build stops if another rule file would be read before this
  one, or answers for a unit of systemd's that this one does not name
  (`build_files/check-updater-rule.sh`). An administrator
  (`cairn-guardian` or `wheel`) is checked first and always falls through,
  even from a level group (ADR-0023). Cairn's own actions
  (`com.cairnlinux.`) are refused to every other account, before any
  password prompt (ADR-0032). The rule never says YES.
- `polkit/actions/com.cairnlinux.steam-visit.policy`: the action pkexec
  finds by the helper's path, which asks an administrator for a password
  every time, and only at the machine (ADR-0032).
- `polkit/actions/com.cairnlinux.family.policy`: the same for
  `cairn-family`, the command that makes children, sets their levels,
  names and languages and saves their games (`../guardian/`, ADR-0039,
  ADR-0041, ADR-0056, ADR-0058). It has one
  action for each subcommand, found by the command's path and its first
  argument, so a logout asks "to log a child out". A Save and the Games
  page's Look for new games are both `save-games`, so both ask "to look
  for new games, or to change which games a child has" (#220). It asks
  for every change.

`tests/` checks that the labwc and logind files, the greeter's PAM file,
the polkit rule and `cairn-give-up` say what this README promises, runs the dispatcher with
stand-ins for `id`, `labwc` and `startplasma-wayland`, and runs
`cairn-log-out` with stand-ins for `id`, `pgrep`, `steam`, `busctl` and `loginctl`,
`cairn-steam-visit` with stand-ins for `id`, `getent`, `loginctl`,
`pgrep`, `systemd-run` and the rest, and `cairn-volume` with a stand-in
`wpctl` and the system's own `flock` and `timeout`, so no test changes the
computer's sound, and with the test itself holding the bar's lock, so no
test starts a real bar; a stand-in `flock` that fails shows the keys go on
without it.
Where a systemd user manager is running, it also runs `cairn-give-up` for
real against a frozen stand-in in a scope of its own, with `pkill` stubbed
out so no real app is touched; CTest runs all ten.
What the configuration was tested against, and what is left for the VM, is in
`docs/research/kiosk-containment.md` (P0-4). Phase 0 task **P0-3** wires
this into the VM.

## Decided

- **Level = supplementary group (ADR-0011).** `cairn-l1`, `cairn-l2`,
  `cairn-l3`, `cairn-l4`, `cairn-guardian`; exactly one per account.
  Level change is a group change.
- **One session entry (ADR-0012).** `cairn.desktop` runs `cairn-session`,
  which reads the account's level group and execs either the kiosk
  compositor with the launcher (L1/L2) or `startplasma-wayland` (L3/L4,
  Guardian).
  The greeter offers only this session.

## Decided (continued)

- **SDDM with a Cairn theme (ADR-0016).** Fedora 44 KDE and stock Bazzite
  KDE `44.20260902` both ship Plasma Login Manager, whose configuration
  cannot hide users, limit sessions or take a theme, so provisioning swaps
  it for SDDM explicitly. The Cairn theme replaced Breeze on 2026-09-30
  (ADR-0020, P0-11): every family member has a tile, Guardians included.

- **labwc is the kiosk compositor (ADR-0017).** Window rules keep Steam's
  forced windows off the screen, and the compositor's window list tells the
  launcher when one appears and that it is hidden, so it never holds the
  tiles (`wlr-foreign-toplevel-management`, ADR-0026). cage was a measurement baseline, and
  is the window of a grown-up's Steam visit (ADR-0032, proposed), never
  the kiosk compositor. Both
  halves held in the VM with a signed-out and a signed-in client
  (`docs/research/steam-containment.md`).

## Files expected here

`pam.d/` for any further PAM service.

# Cairn Linux — Roadmap and working plan

**Status:** living document
**Last updated:** 2026-12-22
(D1–D8, D11–D14 closed; D15 deferred)

`DESIGN.md` is the specification. This document is the plan for building it:
what has to be decided, in what order things get built, how we know a phase is
done, and what could sink it. Decisions that change the design get an ADR in
`docs/decisions/` and an edit to `DESIGN.md` in the same change.

---

## 0. Where things stand

- Design document drafted 2026-09-03. Brand guidelines v0.1 (mark,
  palette, type, voice) as a design canvas in `docs/brand-guide/`.
- GitHub organisation `Cairn-Linux` created 2026-09-03. This repository is its
  first, and has been public since the same day (ADR-0005).
- The `kidscan` scanner prototype is imported at `tools/kidscan/` with tests
  (2026-09-03).
- Brand tokens and the mark are generated in `brand/` and validated with
  `python3 brand/build.py --check`.
- The C++ toolchain, CMake presets, clang-format, clang-tidy and qmlformat
  configurations are in place.
- Three launcher slices landed 2026-09-04. The first: six tiles in a Qt Quick
  window, keyboard navigation, translatable strings, accessible names and
  tests for the tile model, the compiled brand tokens and QML navigation.
  The second: tiles launch the program a `kidscan` manifest names, a launch
  that fails or errors within five seconds shows "Something needs a
  grown-up", and the manifest reader and launcher have their own tests.
  The third: the launcher listens to the compositor's window list
  (`ext-foreign-toplevel-list-v1`) and a window nobody launched shows the
  grown-up screen until it closes. KWin does not offer that protocol, so the
  Wayland path is checked under nested labwc, not in CTest.
  The fourth: a labwc kiosk configuration in `session/labwc/` whose window
  rule makes the launcher fullscreen, with no default key or mouse bindings.
  It runs on the dev PC as a normal window under Plasma and fullscreen under
  nested labwc.
- The restricted shell's first two slices landed 2026-09-04 and 2026-09-05:
  the interpreter in `shell/` over a world of doors and a read-only `home`
  (ADR-0013, TERMINAL-DESIGN §3), six words including `exit`, suggestions
  instead of errors, completion, and the surface inside the launcher
  window from the Terminal tile, with `open` going through the launcher's
  own launch path.
- ADR-0015 (2026-09-05): nothing is bundled beyond the frame; a Guardian
  adds apps from a curated list kept in this repository, and the L1 grid
  stays flat and scrolls when a child has more tiles than fit. Came out of
  the maintainer's own run of the launcher: GCompris behind Build and
  Practice read as a native part of Cairn. The launcher's grid scrolls the
  same day (slice 7); the curated list and the Guardian tool are Phase 1.
- The shell is **Footpath** (ADR-0014, closing D9). Since 2026-09-05 it
  lives in its own repository, `Cairn-Linux/footpath`, with its design
  document, and arrives here as the submodule `external/footpath` pinned
  to v0.1.0. The launcher hands it the tiles as doors and binds its look to
  the brand tokens; the terminal's own tests run in its repository.
- `docs/DEVELOPMENT.md` matches the real dev PC as checked on 2026-09-04.
- D5 (level groups, ADR-0011) and D7 (session dispatch, ADR-0012) are closed.
- P0-4 ran nested on the dev PC on 2026-09-06
  (`docs/research/kiosk-containment.md`). Two rows failed and were fixed in
  `session/labwc/`: X11 windows had titlebars, and a window that asked for
  focus was given it over the launcher. VT switching turns out to be code in
  labwc, not a binding, so the keymap drops the keysyms instead. Left for
  the VM: the shortcut rows by keypress, the VT row on a real console, and
  `pkcheck` as a child account. A hung app still has no way out (#41).
- The Bazzite KDE VM exists since 2026-09-06 (`cairn-min`, Minimum tier,
  snapshot `fresh`), and P0-2's `provision/cairn-provision.sh` ran clean
  twice on it. Stock Bazzite ships Plasma Login Manager, not SDDM (D6).
- P0-3 and P0-7 done in the VM the same day. D6 closed with ADR-0016
  (SDDM, swapped in by provisioning); a child lands in the kiosk with no
  password and a Guardian in Plasma with one. malcontent gates Flatpaks
  under Plasma and its control app runs there
  (`docs/research/malcontent-plasma.md`).
- P0-10 ran in the VM on 2026-09-08 with a signed-out client
  (`docs/research/steam-containment.md`). One labwc rule keeps Steam's
  windows off the screen from their first frame, and it has to match the
  WM_CLASS instance `steamwebhelper`, not the class; the launcher shows
  "Something needs a grown-up" naming the window, under a real seat. The
  client is about 800 MB proportional whether signed in or out. Settings ›
  Family offers Steam Families only: Family View and its PIN are gone from
  the client, so DESIGN §8.3 no longer names them. The three P0-4 rows
  that waited for the VM ran too: shortcuts and VT switching hold;
  `pkcheck` as the child said #35's polkit rule is needed. The signed-in
  rows wait for the maintainer's account.
- The polkit rule for the level groups landed the same day
  (`session/polkit/`, #35): NO at every child level for network, package
  and parental-control changes, NO at L1 and L2 for power and removable
  media, never YES. Checked from inside the child's session in the VM;
  logind now answers "no" to power-off, reboot and suspend there. The one
  surprise was logind's `set-reboot-*` actions implying `reboot`.
- The launcher's footprint is measured (`docs/research/launcher-footprint.md`,
  2026-09-08, in the VM): about 145 MB proportional idle and 235 MB for the
  whole L1 session, 2.9 GB of the 4 GB floor free at the tiles and 2.7 GB
  with an app up; first frame 0.2 s after exec, tiles 1.75 s after Enter
  at the greeter, an app back to the tiles in 0.2 s. Tux Paint takes six
  seconds from tile to a usable screen under llvmpipe, with nothing on
  screen meanwhile; a child-test question, not a launcher change yet.
- The signed-in P0-10 rows ran the same evening after the maintainer
  signed in as ada: a silent client maps no window in the kiosk, so the
  tiles show at login; a forced main window hides and the grown-up screen
  names it; a tile running `steam -applaunch` brings the game up and the
  tiles are back within two seconds of it quitting; the login survives a
  reboot. **D3 closed with ADR-0017: labwc.** The client idles at 1.4 GB
  proportional signed in, not 800 MB, which is P1-13's budget to carry.
  Left on P0-10: the child-role rows (no child in the family yet), Steam's
  own toast, the laptop run.
- The launcher tracks a launched app by its window, not its process (#42):
  `steam -applaunch` and `flatpak run` return within a second while the app
  runs, so a window-based lifecycle keeps the launcher Running until the
  app's window closes. Verified 2026-09-08 in the VM: a Steam-routed
  Putt-Putt tile brought the game up fullscreen with no grown-up screen and
  the tiles returned on quit.
- The hung-app row of P0-4 (#41) is answered by ADR-0018: Ctrl-Alt-Home
  runs `session/bin/cairn-give-up`, which ends whatever a child launched,
  however frozen, and leaves the frame and the Steam client standing. The
  power button is a tap to ignore and a five-second hold to power off
  (`session/logind.conf.d/`). Both verified in the VM 2026-09-08: a frozen
  Tux Paint, live GCompris and a Steam game all end within two seconds and
  the tiles return. No launcher change: for a sandboxed app the launcher is
  already behind the window.
- A first pilot with a child ran on 2026-09-25 (#8): a six-year-old, about
  twenty minutes, in the VM as `ada` with the maintainer present. It is not
  the exit test, which needs real hardware. VM lag was the biggest problem.
  The child could not leave an app without help (#77); the login screen
  looked unlike the launcher (#81); nothing said whose profile was whose
  (#82); the Terminal was too advanced for a child who cannot read yet
  (#83). The first-run guide ideas are #78 to #80. The retest is on real
  hardware.
- **ADR-0019 (2026-09-29, #77): a child's own way out of an app.** Super+Q
  asks the app in front to close, as a titlebar's close button would, once
  when the keys are let go however long they are held. In
  the launcher the same key is one step back (the Terminal to the tiles, a
  failed launch to where the child was) and never ends the session; the
  decision is `launcher/src/CloseRequest`. Tux Paint runs with `--autosave
  --saveovernew`, so leaving never loses a drawing. It amends ADR-0018,
  whose Ctrl-Alt-Home stays for a frozen app. Checked in the VM against
  Tux Paint, GCompris, a Steam game, the Terminal, the grown-up screen and
  a frozen app (`docs/research/kiosk-containment.md`).
- **ADR-0020 (2026-09-30, #81, #82): the whole family at the login
  screen.** The Cairn SDDM theme moves into Phase 0 (P1-16 is now P0-11)
  so the next child test sees it: "Who's playing today?" from the brand
  guide, a tile for every child and every Guardian, a password field only
  on tiles that need one. `HideUsers` goes. The Guardian account gets
  `authselect`'s lockout after wrong passwords, and a security key as an
  option. A child account is optional at first boot.
- **ADR-0021 (2026-09-30, #44): a child logs themselves out.** A Log out
  button above the tiles asks once, with the focus on Back, then runs
  `session/bin/cairn-log-out`: Steam gets a moment to shut down, then
  logind ends the child's account, so no app or Steam client is left for
  the next person. It leaves the Guardian's quick actions (P1-7). Checked
  in the VM: the login screen back in about a second, nothing of `ada`'s
  left running.
- The first app after a child logs in hung until PipeWire was up (#87):
  nothing in the kiosk session started it, so the child's first app did.
  `cairn-session` starts it before the kiosk since 2026-09-30, checked in
  the VM with Draw pressed as soon as the tiles showed.
- Provisioning layers the brand's typefaces since 2026-09-30:
  `atkinson-hyperlegible-next-fonts` and `-mono-fonts` are in Fedora but not
  in the Bazzite image, so every Cairn screen had been in a fallback font.
  Checked in the VM on the login screen, the tiles and the Terminal. The
  same run fixed two places where a second provisioning run was not
  quiet: a package still waiting for its reboot, and the SELinux rule for
  `/var/lib/faillock`.
- Provisioning no longer prints the Guardian's password (#103, 2026-09-30):
  the script traces every command, and the password step was traced too.
  At a terminal it now runs `passwd` for the new Guardian instead. It also
  refuses a child account that is a system, `wheel` or Guardian
  account, uses `mktemp` instead of a fixed path in `/tmp`, refuses a file
  from the checkout that links outside it, and checks the signature of
  the package it downloads. Tested with stand-ins
  (`provision/tests/test_provision.py`) and in the VM.
  Since 2026-10-31 the step puts the trace back as it found it, on only
  if it was on, so a caller that turned it off for a secret of its own
  keeps it off. A test runs the family's whole setup with a fake
  password, which shows only on `chpasswd`'s standard input. The rest of
  provisioning's path was checked for a secret in a trace, a log or a
  command line, and none was found (`provision/README.md`, "Secrets").
- **ADR-0023 (2026-09-30, #101, #100): one order for an account's role.**
  PAM, `cairn-session`, the polkit rule and the login screen now read the
  groups in the same order: an administrator (`cairn-guardian` or `wheel`)
  first, then L1 and L2, then L3 and L4, then accounts Cairn did not make.
  A Guardian in a level group had been let in by the greeter with no
  password; checked in the VM, before and after. Provisioning adds a new
  level before it drops the old one, so an interrupted change never leaves
  a child in no group, and refuses to make an existing child the Guardian.
  Accounts made in System Settings still get Plasma until the Guardian
  tool owns family accounts (#113); since ADR-0043 the image hides that
  page.
- **Ready for a first test on a laptop (2026-10-01).** Two cousins, 9 and
  10, are to try it on 2026-10-02 (P0-9, `docs/research/child-test-01.md`).
  The evening before: empty tiles say "coming soon" instead of asking for
  a grown-up, a laptop's volume keys work in the kiosk (#43), provisioning
  makes more than one child at L1 or L2, and a fresh install from stock
  Bazzite was rehearsed in the VM with all of it. The cousins left before
  the run could start; two children at home took its place on 2026-10-10
  and 2026-10-11 (ADR-0031).
- **The kiosk's notes reach the journal (2026-10-01, #122).** Everything
  the kiosk printed, the launcher's notes for a grown-up included, went to
  the child's own `~/.cache/wayland-errors`, which SDDM replaces at every
  login. `cairn-session` now starts labwc under `systemd-cat` as
  `cairn-kiosk` and the launcher's wrapper starts it as `cairn-launcher`,
  so a Guardian reads them with `journalctl -t cairn-launcher` after the
  child has logged in again. Checked in the VM.
- **ADR-0027 (2026-10-01, #119): Steam starts at login for a child with a
  Steam tile.** The launcher starts the client in the background as its own
  service when a tile runs `steam -applaunch`, so the first game starts in
  4.5 s instead of 14.9 s, Steam's own windows come before play, and the
  give-up key leaves the client alone. A child with no Steam tile never
  starts it: the idle client costs about a gigabyte of the 4 GB floor.
  Checked in the VM, with the memory in `launcher-footprint.md`.
- **ADR-0028 (2026-10-07, #129): motion says something true, and a
  starting tile builds the mark.** On the first laptop a Steam game took 7
  to 20 s from the press to its window, with nothing on the screen, and the
  press looked broken. The brand's token note had allowed only the rows to
  move. Now motion may show that something is happening, never decorate or
  hold a child's attention, and a pressed tile shows the Cairn mark building
  itself stone by stone over "… is starting." until the app's window is
  up. Tested in the QML suite. On 2026-10-08 the screen also waits until
  the game's window has stayed up for 3 s, so a game's splash does not
  take it away.
- **ADR-0029 (2026-10-08, #132): a Steam game is waited for while Steam
  works on it.** Pressed 3 s after login, a game on the laptop came up
  21.5 s after the tap, after the launcher's 15 s wait had ended, so its
  window counted as one that opened on its own. A Steam tile's launch now
  waits past the 15 s while the client started at login is younger than a
  minute or Steam's `reaper` for the game runs, up to two minutes. Other
  tiles keep the 15 s. Tested with a stand-in `/proc`.
- **ADR-0030 (2026-10-11, #139): a launch that shows nothing needs a
  grown-up.** On 2026-10-10, offline, Steam held twelve of thirteen game
  presses behind its "Cloud sync failed" dialog, which the kiosk hides. Each
  time the tiles came back after 15 s without a word, and the children
  pressed again. A launch that has put nothing on the screen when its wait
  ends now shows "Something needs a grown-up. … did not start." with Back,
  for every tile; a window that comes before Back still takes over. Tested
  in C++ and QML.
- **Phase 0 ends (2026-10-12, ADR-0031).** Two children at L1 used the
  kids' laptop on 2026-10-10, offline, and the younger one alone for about
  45 minutes on 2026-10-11, online. They logged in from their tiles and
  stayed in the kiosk, as far as the journal shows. Only the younger one
  got a Steam game to start and came back to the tiles: one offline, two
  online. No child has yet opened something from the Terminal or seen the
  grown-up screen, and the laptop is above the 4 GB floor: those rows move
  to P1-17 and P1-1. Image work starts with P1-1 to P1-3 on the dev PC.
- **ADR-0034 (2026-10-18, #43): the top bar shows the battery.** On the
  kids' laptop a child played from 99% to an empty battery with nothing
  on the screen saying so, and the laptop died asleep. The bar above the
  tiles now shows a drawn battery whose fill is the percentage, a plug
  while the charger is in, and one sentence when UPower's warning level
  says it is low: "The battery is low. Ask a grown-up for the charger."
  UPower decides what low is; the launcher changes nothing in it. Nothing
  shows over a running game, which needs a surface the compositor draws
  and is the maintainer's decision. Tested against a stand-in UPower, and
  read from the dev PC and the VM; not yet run down on the laptop.
- **ADR-0035 (2026-10-19, #138): a game's tile shows its picture from
  Steam.** On 2026-10-10 the younger child could not tell one Putt-Putt
  game from another, because every tile showed only a title, and she chose
  by guessing. Provisioning now writes the game tiles from the shared
  folder to `/var/lib/cairn/games.json`, which the launcher reads with
  `--games`, so a re-run keeps them (ADR-0033). It also copies each game's
  header picture from the Guardian's own Steam into
  `/var/lib/cairn/game-pictures/`; nothing is downloaded. A game's tile
  shows that picture inside its Paper card in place of the title, and a
  game with no picture shows its name. Tested in C++, QML and Python with
  stand-in pictures, and against a made-up machine. Installed by hand on
  the kids' laptop on 2026-10-20. There 9 of the 25 games had their
  picture only as `library_header.jpg`, which the step did not read, so
  their tiles showed names; it reads that name too now.
- **ADR-0036 (2026-10-20, accepted 2026-11-20): wait while Steam's log
  says it is getting a game ready.** On the kids' laptop a tap on Arthur's
  Birthday made two held-back Steam updates due; Steam downloaded them for
  40 s with no reaper, so the grown-up screen said the game did not start,
  and the game came 30 s later. The launcher now reads the lines Steam
  adds to its own log after the tap. While they say Steam is working on
  the game, the launch waits up to 10 minutes and the starting screen adds
  "Getting it ready. This can take a few minutes." A question on a hidden
  window or a refusal does not keep it waiting, and the journal says which
  it was. Tested in C++ and QML with lines from the laptop's logs. Seen on
  the kids' laptop on 2026-10-27: a child's tap waited about two minutes
  while Steam updated two of its tools, with the sentence on screen, and
  the game took over.
- **ADR-0037 (2026-10-20): wait while Steam updates itself, and tap again
  if it lost the tap.** On the kids' laptop a tap 18 s after login came
  while Steam installed an update of its own client. Steam restarted
  without it, so the grown-up screen came and no game followed. The
  laptop's logs held 5 such taps, all lost, while every tap made as Steam
  only started was kept. The launcher now reads Steam's update log: while
  Steam starts or updates itself the launch waits, saying the game is
  getting ready, and if the restarted client has not taken the tap 3 s
  after its own start command, the launcher sends it again, once. Tested
  in C++ with lines from the laptop's logs; not yet run there.
- **ADR-0038 (2026-10-21, #164): the first Cairn image.** The image
  compiles Cairn in a build stage it throws away and copies the tree
  `cmake --install` makes. On Bazzite `/usr/local` belongs to the machine,
  not the image, so every file moves to its standard place under `/usr`,
  and only PAM, faillock and one SDDM file stay in `/etc`. Nothing that
  names a person goes in the image. The first slice adds the install
  rules, the wrappers as templates, and a test that installs the tree and
  checks every file and its mode. Provisioning on the kids' laptop is
  unchanged. The second slice builds the image on the dev PC: a build
  stage compiles Cairn against the base's own Qt, stops on any failing
  test, and the image copies the installed tree. `bootc container lint`
  passes with no warnings. The third slice sets the image up to boot
  into Cairn: labwc, ScummVM, SDDM and the fonts layered with `dnf5`,
  SDDM as the login screen, the visit's cage, the groups with fixed
  numbers from `sysusers.d`, the folders in `/var` from `tmpfiles.d`,
  faillock and the SELinux labels. It booted in the VM the same day: the
  Cairn login screen, a child at the tiles, a Guardian in Plasma.
  The fourth slice leaves the family's own steps outside the image:
  `provision/cairn-family-setup.sh`, run from a checkout of the image's
  commit, makes the accounts, the "Steam for <child>" entries in
  `/usr/local/share/applications`, the game tiles, each child's copies
  and the Flatpaks, from provisioning's own steps.
  `provision/cairn-renumber-guardians.sh` gives a hand-provisioned
  computer's `cairn-guardian` the image's number before it moves. Built
  and tested on the dev PC 2026-10-21, and run in the VM the same day.
  The family's setup made a second child (ben, level 2), the "Steam for
  <child>" entries, `games.json` and the shared game folder. The entries
  appeared in the Guardian's menu without logging in again, the children
  reached their tiles, and SELinux denied nothing. The renumbering's
  first try refused the ssh login that ran it; fixed to count only a
  desktop session, it then ran over ssh with a console login open and
  moved every file and ACL entry from 945 to 465.
  The fifth slice gives the image Cairn's name and mark: `os-release`
  says Cairn Linux with `ID=cairn`, which bootc-image-builder resolves to
  Fedora 44 through `ID_LIKE` as it did Bazzite. `generic-logos` replaces
  `fedora-logos`, the Cairn mark fills Bazzite's logo places and the
  Guardian's splash, and Bazzite's terminal banner, announcements and
  documentation entry are gone. A check step stops the build if any of
  it comes back. Built on the dev PC 2026-10-21 and booted in the VM the
  same day: System Settings' About page, `hostnamectl` and the terminal
  name Cairn Linux, the Guardian's start button and splash show the mark,
  the shutdown screen lost Bazzite's watermark, `rpm -V` is clean, and
  updates, Flatpak, Steam and `ujust` still work. Two things stay
  Bazzite's until #165 rebuilds the initramfs: the hostname, which the
  initramfs's own `initrd-release` sets, and the boot menu titles, which
  libostree rewrites only when the kernel or initramfs changes. The ADR
  had claimed both changed; it now says what the VM showed. A fresh
  install's boot titles are a slice 6 check. #165 rebuilt the
  initramfs on 2026-10-29 (ADR-0044), and after one update the VM was
  called `cairn` with "Cairn Linux" titles.
  The sixth slice prepares the installer ISO: `disk_config/iso.toml` and
  `tools/build-iso.sh`, which the maintainer runs once with `sudo`. The
  installer asks before it touches a disk, offers no account, and names
  the computer `cairn`. Without root, the pinned builder planned it, and
  a test ISO with a test Guardian from a private config. Planning found
  that the builder cannot read Bazzite's `terra-mesa` signing key, so
  the script lends it the image's keys. A test ISO was built and
  installed in a new VM on 2026-10-22: the installer stopped for the language,
  disk, keyboard and time and finished, and the computer was called `cairn`,
  with "Cairn Linux" boot titles, the groups at their numbers and
  Cairn's login screen. A slow first build failed when Fedora replaced
  six packages mid-download; the next run took about six minutes. An
  install with no account is still untested.
  Since 2026-12-09 the script names the ISO for its version,
  `cairn-<version>.iso`, and builds one to give away only from an image
  that says its version and commit, in a checkout at that commit with
  nothing uncommitted (#327). `--test` builds a test ISO from anything,
  named `test-cairn-<version>.iso`, or `test-cairn.iso` when the image
  has no version that fits.
- **ADR-0039 (2026-10-22, #167): one root command changes the family's
  accounts.** `cairn-family create-child` and `cairn-family set-level`,
  in C++ with Qt Core only, make a child's account and change a child's
  level, and write the child's "Steam for <child>" entry. The Guardian
  tool's window runs it through pkexec (ADR-0040), behind
  `com.cairnlinux.family`, which asks for a password for every change;
  the family's setup runs it with sudo. It checks the caller again
  itself, gives levels 1 and 2 only, adds the new level group before
  dropping the old one, and refuses any account Cairn did not make
  rather than adopt it. It answers `done` or `refused` and a word. The
  rule for who an account is moves into `accounts/`, which the login
  screen shares. Accepted 2026-10-23 after the setup and the window
  ran it in the VM.
- **ADR-0040 (2026-10-23, #167): the Guardian tool is its own app.**
  `cairn-guardian`, "Family" in a Guardian's menu, is a window of its own beside the Steam window. Its one
  page so far, Children, lists each child with their level, adds a child
  at level 1 or 2 with a login name made from the name the parent types,
  and moves a child to another level with the same words up or down.
  Each change is one run of `cairn-family` through pkexec, one at a
  time, with a plain sentence after each answer. Accepted 2026-10-23,
  after a Guardian used it in the VM with the real password prompt.
  Since 2026-10-31 Add a child refuses a name a child on the list
  already has, whatever the case of its letters, before any password
  (#212, a section in ADR-0040). In the user test on the VM it had made
  a second "Cy", `cy2`, who looked the same as the first on every
  screen. Checked in the VM the same day.
  Since 2026-12-09 its About page has a button that copies the version,
  so a family can paste it into a message (#327; tested, not yet seen
  on the VM or on an image).
- **ADR-0041 (2026-10-27, #167, proposed): each child has their own
  list of games.** Children of different ages need different games, so
  on the image a child gets copies and tiles only for the games a
  Guardian picks for them, on the Guardian tool's Games page, with one
  password per Save. A new child starts with none. A game taken off the
  list loses its tile at the next login, and its copy and saves stay.
  The kids' laptop keeps every game for every child until it is
  reinstalled from the image. Before levels 3 and 4 ship (#107), a child
  must be kept from games off their list in the shared folder. Step 1 is
  in: `cairn-copy-games --only` and `cairn-steam-visit --copy-games
  CHILD [APPID...]` copy only the listed games, an empty list copies
  nothing, and provisioning asks for every game with `--all`.
  Step 2 is in: `cairn-family save-games`, the root side of Save.
  Step 3 is in: the Guardian tool has a switch between its Children and
  Games pages, and the Games page shows, for the child picked, every
  shared game with the games on their own list highlighted, and opens
  that child's own Steam.
  Step 4 is in (2026-10-28): a parent taps games on and off for one
  child or several, and Save gives each changed child their whole new
  list with one password, saying whose games are being copied and then
  what happened for each child. The image's launcher reads each child's
  own list, and the family's setup no longer copies every game, so a
  child has no games until a Guardian saves their list.
  Step 5 is in (2026-10-29), as Mason reshaped it that day: a logged-in
  child's games are greyed and blurred on the Games page, with **Log Ada
  out**, which warns first and then only logs the child out, with its
  own password (`cairn-family log-out`, `cairn-steam-visit --log-out`).
  The page follows logind and shows the games again once the child is
  out. Save opens a progress window that names each copied game and says
  not to log out or close the lid, and the copy holds a `systemd-inhibit`
  lock on sleep and the lid. The first version's "Later" (a waiting list
  copied at the child's logout by a systemd unit) and "Log them out now"
  (a Save that logs a child out) are gone. Next: the checks in the VM,
  among them whether Plasma's lid handling honours the lock.
- **ADR-0043 (2026-10-30, #113, proposed): the family's accounts stay
  behind Cairn's Family app.** A parent could add an account in System
  Settings' Users page that Cairn knew nothing of, a second child with a
  full desktop. The image now hides that page with KDE Kiosk, added to
  Bazzite's own `/etc/xdg/kdeglobals`, and System Settings lists
  "Family" under System in its place. The Guardian changes their own
  picture (AccountsService, no password) and password on the Family
  app's new Your account page; the password goes to `cairn-family
  set-own-password` on standard input, polkit asks for the one in use
  now, and chpasswd makes the hash, so there is no new dependency.
  Checked in the VM from a test copy: Family listed and opened, the page
  gone from System Settings, `systemsettings kcm_users`, `kcmshell6` and
  KRunner, the picture on the lock screen, and the password changed and
  back. Accepted once the same checks pass with the image's own paths.
  Since 2026-10-31 the page offers only KDE's own pictures, its drawings
  and then its photos: the image removes the game art Bazzite adds to
  Plasma's picture folder (#166). Checked in the VM that day, on its
  writable `/usr`: the removal, and the page offering KDE's 37 pictures
  and no game art.
  Also since 2026-10-31, as the maintainer answered #198 that day, a new
  password brings an offer to change KDE Wallet's password too, as
  Plasma's Users page did, when kwalletd says KWallet is on and has the
  wallet `pam_kwallet` opens at login. Family asks kwalletd over Qt
  D-Bus, with no new dependency, and kwalletd's own box asks for the
  passwords. Checked in the VM that night, on its writable `/usr`: the
  offer, kwalletd's box in front of Family, and the wallet opening by
  itself at the next login with the new password. The ADR also records
  his other answers: the login screen keeps a Guardian's first letter
  until #82, the password rule stays with no minimum length, and the
  page stays "Your account".
  Adopting an account Cairn did not make stays #113's next part.
- **ADR-0044 (2026-10-29, #165, proposed): the boot screen builds the
  stones.** From power-on to the login screen, and at shutdown, the
  screen is the launcher's starting screen on the login screen's ground:
  the mark's stones building in Sand on Ink, one every `motion.stone`.
  A Plymouth theme on Fedora's `script` module, with its images and
  numbers drawn by `brand/build.py` from the tokens and committed. A
  disk-password prompt shows the whole mark, still, over "A grown-up
  needs to type the password to start this computer." in the brand's
  typeface, a box with a dot per letter, and "Caps Lock is on." when it
  is, and says when a password did not work; the words are English only
  until Phase 3, because Plymouth's script cannot translate. The image
  builds its initramfs again with the theme, the brand's font and
  Cairn's `os-release`. Checked in the VM on 2026-10-29 on Sand, the
  disk prompt included. On 2026-10-31 the maintainer chose Ink, the
  grown-up in the first sentence and English until Phase 3, and the Ink
  screen was checked in a container and in the VM. Accepted once seen on a
  real computer; the prompt on a disk encrypted at install is a later check.
- **A child can no longer start or stop the system updater (2026-11-11,
  #265).** Universal Blue's own polkit rule, `uupd.rules`, says yes to
  any account that asks systemd to manage `uupd.service` or
  `uupd-manual.service`, so a child could start an update, or stop one
  half-way, with no password. DESIGN §3.2 gives updates to the Guardian.
  The levels rule (`session/polkit/rules.d/10-cairn-levels.rules`),
  which polkit reads first, now refuses a child at every level for
  those two units and for `uupd.timer`, whatever is asked of the unit.
  An administrator, an account Cairn did not make and every other unit
  are left as they were, and the timer still starts the nightly update
  by itself. Tested with the rule run through node, and checked that
  night with polkit and systemd running in a container made from a test
  image. Seen once from a child's login in the test VM, on 2026-11-12,
  on a test image built from main with this change and five others
  merged together. Typed at level 3, start and stop of the two
  services and stop of the timer were refused, and no password box was
  in the screenshot a few seconds after each. At levels 1 and 2 the
  Terminal runs no such command, so the same commands were started
  from a root shell into the child's session, and were refused there
  too. Parts of that check are still open
  (`docs/research/kiosk-containment.md`). The image's build stops if
  another rule file would be read before Cairn's, or answers for a unit
  of systemd's that Cairn's does not name
  (`build_files/check-updater-rule.sh`). One limit is written down
  there and waits on a decision: a program in a child's session that a
  grown-up types a password into, for another unit, can manage the
  updater's units while polkit keeps that password.
- **Bazzite's first-login step is out of the image (2026-11-03, #261).**
  Every account's own systemd started it at login, a child's included.
  Its root script, which polkit let any account run without a password,
  made the account Tailscale's operator. The image now removes the link,
  the unit, both scripts, the polkit action and its rule
  (`build_files/bazzite-extras.sh`), and a check stops the build if any
  of them comes back. A grown-up who wants Tailscale turns it on with
  `sudo systemctl enable --now tailscaled`, then sets the operator once
  with `sudo tailscale set --operator=<name>`. Built and checked in a
  container on 2026-11-03; not yet seen in a VM.
- **ADR-0063 (2026-12-11, part of #326, proposed): anyone can restart or
  power off from the login screen.** Restart and Power off sit at the
  bottom right and show only when SDDM offers them. Both are off during
  a login. Each asks once at the bottom left, with the focus on Back,
  and the question closes once the focus goes elsewhere. After the yes
  the screen says "Restarting." or "Powering off." with nothing left to
  press; if the computer has not gone after 30 seconds, the tiles come
  back and say so. There is no Sleep button. The VM checks ran on
  2026-12-15 and passed, but for one: with a Guardian's Plasma session
  left open behind the login screen, the power button's five-second hold
  does nothing. That is so without this change too. On 2026-12-22 the
  maintainer decided that it does not hold this change back: it is still
  to be fixed, in a change of its own. Until then `docs/TRY.md` says to
  keep holding until the computer turns off, and to log out rather than
  Switch User.
- **ADR-0060 (2026-11-20, proposed): a game's missing picture comes
  from Steam's store with a parent's yes.** A game the Guardian's own
  Steam has no picture for shows only its name on a child's tile, and
  Family says to open Steam and look again. On 2026-11-20 the
  maintainer asked for a way to fill that gap from Steam's store, never
  without the parent's permission. Family would ask once, at the first
  Save of a child's games, and say what is sent and to whom; the answer
  is the computer's and can be changed on the Games page. With a yes, a
  Save or a Look would also ask the store for each shared game with no
  picture, after every child has their list. A button on the Games page
  would ask at any time, after the same words unless the answer is yes.
  The Guardian's own Steam's picture still comes first. The download
  would run as a throwaway account in a systemd sandbox, and root would
  take each picture through the picture step's checks. The
  maintainer answered its two questions on 2026-12-07: Save and Look
  fetch after a yes, and the button is "Get pictures from Steam's
  store".
  DESIGN §6.1, §9.3, §3.2 and §14 Q3 and the network inventory (row
  5.24) now describe it. Nothing of it is built yet.
- **Family shows the Steam games that did not start (2026-12-27, ADR-0065;
  part of #274, #133 and #134).** The reason was only in the
  journal, which takes a terminal to read. The launcher now writes one
  short record of each Steam launch, under `cairn-steam-launch`, and the
  Notices page starts with the games that have not started since: which
  game, which child, when, what Steam said, and what to do where that was
  seen to work. At most three games show for each child. The records come
  from the child's own login, so each is believed only about that child,
  only about a game on their list, and only as a reason from a fixed list,
  and the page says a program there could write a false one. The "Steam
  for" window now says it never needs the computer password. Run in the
  VM on 2026-12-27; not yet on the kids' laptop. Next: a button on each
  notice that opens Steam for that child.
- **The journal says what Steam asks (2026-12-24, amends ADR-0036; part of
  #134).** When a Steam game did not start, the journal said only that
  Steam was waiting for an answer, or refused. It now adds what Steam asks,
  such as to accept the game's licence or to choose a launch option, and
  the number Steam gives when it refuses, with its meaning for four of
  them. The launcher also no longer takes Steam preparing a game's shaders
  for a question: it waits, with "Getting it ready", instead of giving up
  at its next look, and a wait that ends with Steam still at work says so.
  Tested in C++, and run in the VM on 2026-12-27 with ADR-0065's launcher,
  though not as a check of a question or of shaders; not yet on the laptop.
  The names for the licence and the launch option, read in Steam's client,
  are not yet seen in a log. The child's screens say nothing new. Family
  tells the Guardian the same (ADR-0065, above).
- **Volume up turns the sound back on (2026-12-11, #171, ADR-0064,
  proposed).** On the kids' laptop the speaker was found saved muted in
  two children's logins, with nothing on the screen to say so, and
  turning the sound back on fixed it. The volume keys ran `wpctl`
  directly, and up only raised the level of a muted speaker. They now
  run `session/bin/cairn-volume`: up turns a muted speaker back on, then
  steps up 5%, never past 100%; down steps down and leaves a muted
  speaker muted; Mute acts when the key comes up, so a held Mute toggles
  once. One press runs at a time: a press of Up or Down that comes
  while one is at work is dropped, so a held key never piles up programs,
  and a Mute waits its turn, five seconds at most, so two quick taps
  both count. After each key a small bar shows the volume for two
  seconds, over any app, a game that fills the screen included: the level
  as a fill, and "The sound is off." or "The sound is not working. Ask a
  grown-up." when it is.
  `cairn-volume-bar`, one for each kiosk session, started by labwc's
  `autostart`, draws it on the wlr-layer-shell overlay layer through
  KDE's LayerShellQt, which Plasma brings, and takes no key, click or
  tap. The maintainer decided that up turns the sound back on and that
  the bar shows over any app; the other rules are Claude's defaults,
  which the maintainer has yet to confirm. Tested with a stand-in
  `wpctl`, in C++ and offscreen in QML, and headless under labwc 0.20.2
  with Cairn's own `rc.xml` and `autostart`. On 2026-12-15 it ran on an
  image in the VM, with the real PipeWire, and passed what was tried
  there: the keys and the bar over the tiles (ADR-0064, Record). Not yet
  tried over a game on an image, or on the laptop.
- **ADR-0058 (2026-11-09, #299, accepted 2026-11-11): a child's language is the
  Guardian's to choose.** Plasma takes the language from
  `plasma-localerc`, not AccountsService, so ADR-0056 left a child free
  to change it in Region & Language or their own files, and a child who
  did so by accident might not read the screens that change it back.
  Family's Children page now has **Change language** for each child, at
  any level, with a short list kept in one table (English (US) and
  English (UK) to start), through a new `cairn-family set-language`
  behind the Guardian's password. It writes a root-owned, locked
  `plasma-localerc` in `/var/lib/cairn/locale/<login>/`, nothing in the
  child's home. `cairn-session` adds that folder and a Kiosk folder,
  `/usr/share/cairn/child-xdg`, that hides Region & Language and
  Configure Language, to the end of `XDG_CONFIG_DIRS` for an L3 or L4
  child only, after `/etc/xdg`, whose locked group would otherwise win;
  the kiosk exports the language from the same file. The design was
  read in upstream source and checked on cairn-min on 2026-11-09 by
  hand; the change itself is built and tested on the development PC.
  On an image built from it, in cairn-min on 2026-11-09, Family set
  the language for an L1 and an L3 child and their next logins had it.
  Of nine tries from the L3 child's own files, eight left Plasma's
  language and the hidden page alone. One did not: a start-up script
  in `~/.config/plasma-workspace/env/` that replaced
  `XDG_CONFIG_DIRS` gave a session in the child's language with
  Region & Language back. The maintainer accepted that limit on
  2026-11-10, since the lock is there for accidents. No logic changed
  for it: the ADR now calls the Kiosk lock a hide, not a wall (a risk
  in §7 below), Family tells the Guardian the way to change the
  language is hidden from children, and the ADR lists what was not
  tried, L4 among it. A child with a terminal can still set the
  variables for what they start, which is out of scope. On 2026-11-11
  an L2 child's login with a language file was checked on that image:
  labwc, the launcher and Tux Paint had the language. Seven background
  processes that start before `cairn-session` reads the file kept the
  computer's own, which the ADR lists as a known limit. The maintainer
  decided on 2026-11-11 that what is still untried does not hold the
  label.
- **ADR-0056 (2026-11-07, #292, accepted 2026-11-11): a child's name is the
  Guardian's to change.** Fedora lets any account change its own full
  name, picture and language over AccountsService with no password, and
  polkit has one action for all of them, so a child could become "Mum"
  on the login screen. Cairn's levels rule now refuses
  `change-own-user-data` to every child, at every level, and
  AccountsService's other two actions too, so no grown-up's password box
  opens in a child's session for them; Guardians are let through first.
  A picture or language from files in the child's own home, such as
  `~/.face.icon`, is not covered. util-linux's chfn already refuses every account but root
  while `login.defs` sets no `CHFN_RESTRICT`, and a build check
  (`build_files/check-own-account-data.sh`) keeps that and the rule's
  action in place. Family's Children page has **Change name** for each
  child, through a new `cairn-family set-name` behind the Guardian's
  password, refusing another child's or a grown-up's name before any
  password (#212). A
  name a child set before stays until a Guardian changes it. The rule was
  checked on cairn-min on 2026-11-07 in place of the image's. On images
  built from it that day and on 2026-11-09 it was checked for an L1 and
  an L3 child, and the Guardian renamed one child with Change name. On
  2026-11-11 it was checked for an L2 child on the second image, and a
  name was put back through Family. After that run one thing was still
  to be checked: the refusals tried by a child by hand, with a command
  that reaches polkit. The maintainer decided on 2026-11-11 that this
  does not hold the label. On 2026-11-12 it was tried once, at level 3
  only, on a test image built from main with this ADR's change and five
  others merged in. Calls to AccountsService, `chfn`, `usermod` and
  `cairn-family set-name` were typed in a terminal window in an L3
  child's session, with keys sent to the VM's keyboard. No child was at
  the computer. Each was refused, and no password box is in the
  screenshots taken after them. Still not tried by hand: level 4. At
  levels 1 and 2 the Terminal answered the typed lines itself (level 2
  on 2026-11-11; levels 1 and 2, updater lines only, on 2026-11-12).
- **ADR-0057 (2026-11-07, #276, proposed): Steam's log can end a launch
  while it is opening.** A child who quit a Steam game in its first
  seconds saw "… is starting." again until the launch grace ended: 15 s
  after the tap, or about 60 s just after login, when each grace is
  followed by another while Steam starts. Timed on cairn-min on
  2026-11-07, with nothing in the journal. Steam's `console_log.txt`
  says "Game process removed: AppID …" when the game's reaper exits,
  0.1 to 0.3 s after the window goes, or before it. `SteamLaunchLog` now
  reads that line and "Game process added", and `AppLauncher` ends a
  Steam launch whose window was seen and has gone while opening once
  Steam says the game ended and no reaper started since the tap still
  runs, reading the log every 250 ms while it waits. The line's process
  ids do not pair "added" with "removed" (laptop logs), so the reaper
  check is what keeps a game given up on just before the tap from ending
  the new one (ADR-0055). The tiles come back quietly, with a journal
  line; a splash with the game still running keeps waiting as before.
  Built and tested with `ctest --preset release` on 2026-11-07; the
  sanitizer build (`--preset debug`) does not link on the dev PC, so it
  has not run on this change. The VM check passed on cairn-min on
  2026-11-07 and again on 2026-11-09, with one child and one game; a
  Proton game is still to try (ADR-0057's Record has both runs). It is
  accepted once these have run on the kids' laptop (the maintainer,
  2026-11-20): a quick quit of Arthur's Birthday and of a Putt-Putt
  game, and Pep's Birthday Surprise quitting by itself.
  #133 (a grown-up screen for a game that closes itself) can use
  the same signal, but Steam's line is the same for Ctrl+Q and a crash.
  Left for later: a Steam game that ends before any window still waits
  out the grace, and within a minute of login the extra graces too,
  then shows the grown-up screen; `SteamGameWait::stillComing()` could
  stop the wait once Steam says the game ended (#133). `AppLauncher.cpp`
  is now about 535 lines against the ~200-line guide and wants splitting
  in a change of its own.
- **ADR-0055 (2026-11-06, part of #287, accepted 2026-11-20): a give-up
  ends only what was there when the keys were pressed.** On cairn-min, a
  tile tapped 1 to 2 s after Ctrl-Alt-Home was undone: the helper's
  SIGKILL at 2 s searched again and ended a Flatpak app just started, and
  its file made the launcher forget a Steam game just tapped, which then
  opened over the tiles. `cairn-give-up` now notes the time of the press
  on the clock behind `/proc/uptime`, and its search before the SIGKILL
  takes only processes and scopes that began before the press, so an app
  that was still starting at the press, in `app-flatpak-*.scope` or a
  `cairn-app` scope not yet registered, is still ended; it writes the
  time, and the launcher keeps a launch begun after it. Built and tested
  in the release build on 2026-11-06, and its five VM checks passed on
  cairn-min the same day, with Enter on the focused tile in place of a
  tap; an app not yet there at the helper's first look was not made to
  happen. The rest of #287 is open: on the laptop a Proton game started
  9 s after a give-up quit by itself, cause unknown, and the starting
  screen stayed until the grace ran out (#276).
- **ADR-0054 (2026-11-05, #285 slice 1, accepted): Family tells
  Guardians about wrong passwords.** Nothing told a Guardian, later, that
  wrong passwords were typed for their account or a child's, or that an
  account locked; the Guardian locked out on 2026-11-04 thought they had
  forgotten their password. Family has a fourth page, Notices: each time
  wrong passwords were typed in the last 30 days, for every account,
  where (login screen, own login, sudo, su, a password box, a text
  console, or another program by name), from whose login, and whether it
  locked the account, with tries refused during a lock never called
  wrong. It reads only the journal's audit records, which a child cannot
  write, and faillock's line from the lock screen under a uid rule, as the
  Guardian through systemd's own `wheel` ACL; no helper, no new
  permission, no copy kept. `FaillockSettings` moved to `accounts/`.
  The VM checks of 2026-11-05 found the lock screen's line comes from
  `kscreenlocker_worker` in Plasma 6.8, and that pam_faillock 1.7.2 locks
  without a record or a line when a lock starts within `fail_interval` of
  an ended one; the page now reads the worker and works each lock out
  from the tries with faillock's own rule (`FaillockTally`), and the
  keyboard scrolls it. The second VM run (2026-11-06, an image with the
  fix) passed check 4 and four places of check 5; it led to Page Up and
  Page Down landing on the notice that shows most, and to dropping lock
  screen locks and tries for level 1 and 2 children, whose kiosk has no
  lock screen, so such a lock locks nothing. kscreenlocker refusing the
  right password just after a lock ends is a known limitation in the
  ADR. Upstream reports for pam and kscreenlocker are drafted, not filed.
  Next: marking new notices (slice
  2), a notification at login.
- **ADR-0053 (2026-11-05, #289, proposed): every count of wrong
  passwords stays in group root.** From L3 a child has `su`. A child's
  wrong `su - <guardian>`, where the Guardian had no count yet, made the
  Guardian's count in the child's group, mode 0660, so the child could
  empty it between guesses or fill it to lock the Guardian out.
  pam_faillock sets each count's owner but keeps the group it was made
  with. `/var/lib/faillock` is now setgid, group root, so every count is
  `<login>:root 0660` from the first try. Since #301, one descriptor-safe
  helper shared by boot and provisioning also resolves each old tally's
  current account owner, sets mode 0660 and group root, and replaces its
  access ACL with only read-only `sddm` as a named user. SDDM cannot start
  if that fail-closed repair refuses an unsafe entry. The build check
  plants a wrong-owner tally with a child `rw` ACL, then drops to that
  distinct child identity and proves truncation is denied. Built and
  checked in a container on 2026-11-05, and on cairn-min the same day with
  the original tmpfiles fix laid over the image; the revised helper and
  denial check still need a built-image run, and the kids' laptop checks
  remain open.
- **ADR-0052 (2026-11-05, #284, proposed): the login screen says when an
  account is locked.** On the kids' laptop the Guardian, locked out by
  faillock, was told "That password did not work" for the right
  password, and thought they had forgotten it. The login screen now
  reads faillock's own count, read-only, through a default ACL for user
  `sddm` on `/var/lib/faillock`, and applies a copy of faillock's rule
  from linux-pam 1.7.2 (`greeter/src/LockRule`). It says "This account
  is locked after too many wrong passwords. Try again in N minutes.",
  counting down to "You can try again now.", and before the last try
  "One more wrong try locks this account for 10 minutes." When it cannot
  tell, it keeps the old words; PAM stays the gate and the password row
  stays open. Built and tested in the release build on 2026-11-05; the
  VM checks (the ACL, SELinux, `su` tries against `faillock --user`) are
  open.
- **ADR-0051 (2026-11-04, #283, proposed): the lock screen never counts a
  missing fingerprint reader.** On the kids' laptop, each wake of
  Plasma's lock screen spent one of the Guardian's three tries, because
  its fingerprint check counted "no reader" as a wrong try; two locks and
  one typo kept the Guardian out of every prompt for ten minutes. The
  cause was Bazzite's `with-fingerprint` with provisioning's
  `with-faillock`, kept in `/etc` across the move. The image now ships
  its own `/etc/pam.d/kde-fingerprint`, which ends the fingerprint check
  first when there is no reader and counts each wrong finger, and a
  build check runs the real stack. Provisioning installs it too. Built
  and checked in a container on 2026-11-04; the VM checks (cairn-min, a
  fresh install, the kids' laptop) are open.
- **ADR-0050 (2026-11-03, #260, proposed): Cairn builds its own installer
  image.** A friend given a Cairn stick today would see Fedora's logo,
  colours and boot splash all through the installer. With Secure Boot
  on, as most laptops have it, the computer it installs is expected to
  stop at "bad shim signature", because Bazzite's kernel is signed only
  with Universal Blue's key. On 2026-11-02 Mason decided that Cairn
  builds its own installer image, as Bazzite does, with no generic-art
  step first (PR #259's choice 7), and that the installer queues
  Universal Blue's key at install (#260). The plan builds it on Fedora's
  bootc image, with Anaconda, `generic-logos` and Cairn's art, and makes
  the ISO with image-builder's generic ISO type; lorax's `mkksiso` adds
  the kickstart. On a computer started with EFI the kickstart queues the
  key, which the build checks against a pinned fingerprint and the
  kernel's own signature, and a grown-up enrolls it once, on a blue
  screen at the first start, with a password from the install notes.
  Nothing is built yet. Next: Mason's answers to the ADR's thirteen
  choices, then slice 1, the art.
- **Draw's Print button is off (2026-10-31, #221, amends ADR-0019).** In
  the user test on the VM, the tester tapped Print in Draw as `ada`, and
  Tux Paint said "Sorry! Your picture could not be printed!". Its Flatpak
  prints with `lpr` from a sandbox that cannot reach a printer. Draw now
  starts Tux Paint with its own `--noprint` option, so the button is grey
  and does nothing. A launcher test pins Draw's command line in the
  manifest the image installs. Printing is looked at again when the
  Guardian tool links to Plasma's printer settings (ADR-0040).
  Checked in the VM on 2026-10-31, from the tile and from `open draw`.
- **Steam updating itself at login keeps the tiles (2026-10-30, #183,
  amends ADR-0037).** On 2026-10-27 the kids' laptop showed the grown-up
  screen for 13 minutes at a login, with Steam's updater box and its
  Cancel button on top, while Steam installed one update and downloaded
  another. While Steam's updater log says it is updating itself, or has
  just restarted after an update, its windows are now Steam's: they bring
  up no grown-up screen, and the launcher asks labwc to minimise them
  through the window protocol it already uses. Tested in C++ with the dev
  PC's log of the same two updates, and by hand under nested labwc with a
  made-up log; not yet seen on a real Steam update in the kiosk. A labwc
  window rule could hide them sooner once their X11 instance is known.
- **ADR-0042 (2026-10-29, #167, #130, proposed): a game moves to the
  family folder when a parent picks it.** A parent who installs a game
  the way Steam offers gets it in their own Steam folder, and the Games
  page never showed it. The page will list every game in the Guardian's
  own Steam, and Save moves a picked game into the family folder by
  reflink, as the Guardian, with their Steam closed (the window asks
  first), then copies it to each child as before. Cairn adds the family
  folder to the Guardian's Steam library list itself, once, in place of
  the Settings › Storage step. It replaces the interim note on the Games
  page that explains Steam's own Move. Three steps (the move step,
  `save-games` running it, the page) and twelve VM checks.
  The move step, `provision/cairn-share-games.py`, landed on 2026-11-01
  with its tests; nothing runs it until the second step.
  On 2026-10-31 the VM showed the first half of check 1: homes and
  `/var` are separate btrfs subvolumes of one filesystem, and a rename
  between them fails with `EXDEV`. Steam's own entry and marker for the
  family folder have the layout the move step writes, apart from two
  keys Steam adds when it next writes the list,
  `update_clean_bytes_tally` and `time_last_update_verified`.
  On 2026-11-01 the step ran by hand in the VM, on a real game put in the
  Guardian's own folder by hand: it moved in 0.09 s, and the Guardian's
  Steam loaded it from the family folder with no download and started
  it. Steam kept the entry Cairn wrote and filled in its map, and a move
  killed at fifteen points was settled by the next run each time
  (checks 1 and 12, and parts of 3, 4, 6 and 10). A moved game's files
  are group-writable, where those Steam's own Move put there are not.
- **Two level changes at once leave a child in one level (2026-11-03,
  #255).** An audit found that two grown-ups changing one child's level
  at the same moment could each drop the group the other had just added,
  leaving the child in no level group: gone from Family's list and from
  the login screen's way in without a password. `cairn-family` now takes
  a lock in `/run/lock` before it reads the account and keeps it until
  the change is made, so the second change waits and reads what the
  first left. After 15 minutes it answers `busy` and changes nothing,
  and Family says another change was still under way (ADR-0039 lists
  the word). Tested with stand-ins only, in one process; still to check
  on the VM: two `pkexec cairn-family set-level` runs started together
  on one child leave exactly one level group.
  `provision/cairn-provision.sh`, which refuses on the image, does not
  take the lock.
- **Steam Cloud's marker stays out of a child's copy (2026-11-03, #250,
  amends ADR-0033, ADR-0041 and ADR-0042).** In the VM on 2026-11-01 a
  game the Guardian played from the family folder gained Steam Cloud's
  `steam_autocloud.vdf`, which holds their Steam account id, and the copy
  step would copy it into every child's copy. What a child's Steam does
  with a marker that names another account is not known, and a question
  from Steam would hold the game where the child cannot answer it. Mason
  chose to leave the marker out, with a game's saves still copied. The
  copy step now leaves every file or link of exactly that name out of a
  new copy, at any depth, and the move step out of a moved game. A copy
  made earlier loses it only while it is byte for byte the family
  folder's file in the same place, so a marker a child's own Steam wrote
  for another account stays, and the family folder keeps its own. Tested
  in Python. On the test VM on 2026-11-03, with a child's Steam signed in
  to an account other than the Guardian's, a new copy of Freddi Fish 2
  left the marker out, and the child's Steam wrote its own at the first
  play, asking nothing. With the Guardian's marker put back in the
  child's copy by hand, the child's Steam replaced it with its own, again
  asking nothing, and its cloud log named no conflict. The game had no
  saves yet, so what happens with real saves is still to be seen.
- **A copy ended between its two renames is finished (2026-11-03, #256,
  a section in ADR-0033).** An audit found that a kill or a power cut
  after a child's copy took its full name, and before its manifest
  took its own, left the game out at every later run, as a folder
  without a manifest. The copy step now writes a record of which folder
  the copy is, by its inode, before the renames, and the next run
  gives the manifest its name only when the folder in place is that
  very folder. A folder of the child's own is never taken for a copy.
  Tested in Python with a run killed at each step; a power cut on the
  target's btrfs is still to be tried.
- **ADR-0046 (2026-10-30, #206, #181, proposed): Steam's tools come with
  a child's games.** A new child's Steam first met Steam's own tools, the
  Steam Linux Runtimes and Proton, at their first tap: it fetched scout
  and never soldier, so the native game never started (#206), and a
  Windows game waited for about 700 MB. Mason chose to have each child's
  Steam fetch its tools ahead of time, with the parent told it takes a
  while and shown how far it has got. In the VM
  none of the three documented links tried could ask a hidden Steam:
  each opened a dialog that waits for a click. Reflink copies of the
  Guardian's own tools took seconds and no disk, and the child's Steam
  downloaded nothing and started both games. So a Save and a Look now
  copy the tools in the saving Guardian's Steam into
  `/var/lib/cairn/steam-tools`, as that Guardian
  (`provision/cairn-share-tools.py`, a system job systemd stops after
  five minutes), and a child's copy takes each tool their Steam lacks
  from there, with their new games, never over one they have. The
  Save's window says while the tools are taken and copied, and afterwards
  whether each child got them. This changes Mason's first shape, and he
  confirmed it on 2026-10-30, with tools only with new games, every tool
  to every child, and no tool taken while his Steam updates it. Updating a child's Steam out of sight,
  with a warning and its progress, is #181's later piece. In the VM that
  night, with the test child's own tools set aside, a Save copied the four
  tools in about a second, and both games started within 5 s of the tap
  with nothing downloaded. Next: checks 1, 4 and 6 (a child whose Steam
  never had the tools, a Save during a Proton update, and a newer build
  from Valve).
- **ADR-0047 (2026-10-31, #205, accepted 2026-11-20): a game's picture
  reaches every child who has it.** On the test VM a tile could show only
  its game's name, and nothing told the parent: each child's list kept the
  picture as saved, the picture step removed the picture of any game the
  shared folder left out, and the Family app dropped the step's lines. The
  launcher and the Games page now find a game's picture by its app id in
  `/var/lib/cairn/game-pictures`, so a picture a later Save or Look copies
  reaches every child who has the game at their next login, and no games
  file names a picture. The picture step keeps the picture of a game still
  on any child's list, which it reads as root without following a link.
  After a Save or a Look the window names each game without a picture and
  says what helps: open Steam in your own login, then press Look for new
  games, or the journal when Cairn could not use the picture. A card
  without one says the same. A picture step that does not finish gets a
  sentence, and the journal gets its own word, as a games list that could
  not be made now does. Tested in Python, C++ and QML, and in the VM on
  2026-10-31 with this change laid over `/usr`: checks 1, 2 and 7
  (simulated), 4, 5, 6 and 8 passed, and the Family app named the four
  test games that have no picture. A Steam update or beta (check 3) was
  not seen, and the maintainer accepted it without that check. Next, at
  the maintainer's request: a missing picture fetched from Steam's store,
  only with the parent's yes, in an ADR of its own.
- **Look for new games says what it found (2026-10-31, #220, #227, amends
  ADR-0041).** In the user test on the test VM, the password box for a Look
  said it was needed "to change which games a child has", which a Look never
  does, so a careful parent might cancel. Afterwards the window did not say
  whether any game was new. pkexec tells Cairn's actions apart by the
  command's first argument alone, and a Look is `save-games` with no child
  named, so Mason chose one message true for both: "A grown-up's password is
  needed to look for new games, or to change which games a child has." The
  Look's result now names each game that was not on the page when it began,
  or says "No new games." A Look whose games list could not be made no
  longer opens by saying that every game in the shared folder shows on the
  page: it says first that the list could not be made. Tested in C++, QML
  and Python, and on the test VM on 2026-10-31 with this change laid over
  `/usr`: a Look and a Save asked with the new words, a Look named the game
  and then the two games put back in the shared folder, a Look that found
  nothing new said "No new games.", and a Look with a link for Steam's
  folder there said first that its list could not be made.
- **ADR-0048 (2026-11-01, #181, proposed): a grown-up updates a child's
  Steam out of sight.** On the kids' laptop a child's first game came
  about 15 minutes after login, while Steam updated itself and two of its
  tools, and every child's Steam downloads the same updates for itself.
  Mason decided on 2026-10-30 to fix it with a button, and on 2026-10-31
  answered the plan's seven questions as it recommended. **Update Ada's
  Steam** on the Games page, beside **Open Steam for Ada** and greyed
  while she is logged in, warns that it can take a while, then runs her
  own Steam as her, in a headless cage in a session of its own, from a
  new `--update` mode of the visit helper. A watcher reads Steam's logs
  as the child, and a card shows the stage and ends with one plain
  result, which says what Steam left for later. One child per press,
  only on mains power, Stop at any time, 90 minutes at most, and the
  parent's own Steam stays open; the child cannot log in meanwhile. Of
  the updates Steam puts off, Cairn may ask for a tool's, never a
  game's, and only if E12 shows Steam waiting and E13 shows that
  validating the tool works (answer 3). In the VM on 2026-10-31
  a hidden Steam signed in after 10 s and closed in 4 s (E10), an
  offline one said so only in its connection log (E16(a)), and the login
  screen refused the child meanwhile (E17(a)); killing the whole unit
  can leave the child refused until a restart (E17(b)). Nothing is built
  yet. Next: E12 to E14 and E16(c), once Valve ships a newer build of a
  tool; E15, with Steam's next update or a forced one; E16(b), with a new
  test child; a check on a 4 GB computer and one of sleep and the lid;
  and the pieces, with the checks on them.
- **ADR-0049 (2026-11-02, #88, accepted 2026-11-03): a grown-up steps in
  from their own login.** Mason decided on 2026-11-02 that child test 2
  includes Steam games, and first asked for #88's narrow version: a
  button on the grown-up screen that asks for a Guardian's password and
  shows the hidden window it names. The research on the image found that the
  child's own programs can read a password typed anywhere in the kiosk,
  and can copy anything drawn there. So for child test 2, as Mason chose
  the same day, a grown-up logs the child out and fixes Steam from their
  own login, in a visit (ADR-0032). When Steam's sign-in was turned down,
  the grown-up screen now adds "Log out, then a grown-up can fix it from
  their own login.", chosen in C++ by `GrownUpLine`, and the journal says
  to log the child out and open Steam for them from your own login.
  There is no line when Steam only cannot reach its servers. The levels rule
  now also refuses L1 and L2 logind's `chvt` and its lock on the power
  key, and the power button's hold ignores every program's shutdown lock
  (amending ADR-0018). `docs/TRY.md` has the steps and two habits.
  This answers #182's open question, and the change closes #182; the
  in-session step-in stays open in #88. Tested in C++, QML and Python.
  On 2026-11-02 the test VM ran checks 3 to 6, and the half of check 1
  that needs no sign-in. On main's image a child's program stopped the
  power button's hold with a lock on the power key or a shutdown lock;
  with this change neither does, and `chvt` is refused. Plasma's idle
  lock hides a waiting password box rather than closing it, and nothing
  opens. A Steam with no saved sign-in writes the same `No Connection` as
  one that is offline, so it gets no line. The change merged on 2026-11-03
  (#267), before checks 1, 2 and 8 ran. The same day checks 1, 2 and 8 passed
  on the test VM with real Steam sign-ins: a sign-in made in a visit
  reached the kiosk, and a game started; a spoiled saved sign-in brought
  the line 15 s after the tap; and from the Guardian's login to the game
  took 4 minutes 41 seconds. Offline there was no line, as planned, but
  the journal named a question on a hidden window, most likely Steam
  Cloud's question about playing offline (ADR-0030), rather than the
  "could not reach the internet" the notes expected (#274). Since then the
  journal names both the internet and the question; whether a child can
  play such a game offline is still open (#274).
  Steam's updater window showed for about a second at a child's login
  (#275). The same day Mason decided that none of three things holds
  acceptance back, and the ADR was accepted. That window is a bug of its
  own (#275), not a fault of stepping in from the grown-up's login. Exit
  in Steam's menu, not tried yet, can be tried on the kids' laptop, since
  Done works and closing Steam's window ended a visit by itself. Back
  worked on both grown-up screens. Check 8's screen reader was not heard, but a QML test checks
  that the screen's accessible description includes the line, and no
  screen reader runs in the kiosk yet. In December 2026 a part of check 7
  was seen on the kids' laptop: Steam's question about launch options came
  up in a visit, and the game started for the child once it was answered.
  Next: the rest of check 7; then, if Mason wants one, a 60-minute limit on
  a visit, its second slice.
- **A Steam that cannot sign in needs a grown-up soon (2026-10-29, #182,
  amends ADR-0036).** On the kids' laptop a tap came while the tester
  account's Steam had its saved sign-in turned down. The starting screen
  said "Getting it ready" for 10 minutes and no game came. The launcher
  now reads Steam's `LogonFailure` lines while Steam's log says nothing
  about the game: a refused sign-in ends the wait at the next grace, and no
  connection gets a minute. Both end on the grown-up screen, without
  "Getting it ready", and the journal says which it was. Tested in C++
  with lines from both laptops; not yet run on the kids' laptop. A line
  for the grown-up on the grown-up screen was left open; ADR-0049
  (2026-11-02, accepted 2026-11-03) adds one.
- **Steam stops part-way on a new child's first Linux game (2026-10-30,
  #206, amends ADR-0036 and ADR-0037).** On the test VM a new child's first
  tap on Pajama Sam 2 showed "Getting it ready" for 10 minutes and then the
  grown-up screen, 2 of 2: Steam fetched scout, took the game off its
  download schedule and never asked for soldier, which scout runs inside.
  Stopping the child's Steam and starting it again by hand, then tapping
  again, brought the game a minute later. The launcher now does that itself:
  when the launch still says it is downloading a minute after Steam took the
  game off its schedule, it starts the child's `cairn-steam` again once per
  tap and sends the tap again, with "Getting it ready" throughout. If that
  does not help, the wait ends soon, and the grown-up screen adds its first
  line saying what will help: "Log out and back in, then try it again."
  (ADR-0045, amends ADR-0030). Tested in C++ and QML with the VM's log
  lines, and on the test VM on 2026-10-30 with scout and soldier taken out
  of a child's Steam: the first tap started the game 2 minutes 42 seconds
  later, with one restart and no grown-up. The line was checked with a
  stall the launcher cannot mend, a child's Steam started under a unit name
  other than `cairn-steam`: the launch ended on the grown-up screen with
  the line 1 minute 46 seconds after the tap, and after logging out and
  back in the game started 41 seconds after the next tap (ADR-0045,
  "Checking it").
  Fetching each child's tools ahead of time, with the parent told it takes
  a while and shown progress, is #181.
- **ADR-0045 (2026-10-30, #206, accepted; amended 2026-10-31, #211): the
  grown-up screen says what will help, when the launcher knows.** ADR-0030
  kept that screen free of reasons. When the launcher knows the remedy, it
  now adds one line under "… did not start.", chosen in C++ and drawn in
  QML at the sentence's size, and read out with the screen. The only line
  so far is "Log out and back in, then try it again.", after a launch
  Steam stopped on part-way that starting Steam again did not mend; it
  gives way to any other reason Steam's logs give. The one exception,
  since 2026-10-31, is a later tap on a game Steam holds behind its cloud
  question, once Steam has signed in again (#211). A Steam whose sign-in
  was turned down gets a line of its own from ADR-0049 (2026-11-02,
  accepted 2026-11-03, #182).
- **A game held behind a hidden Steam question says so at every tap
  (2026-10-31, #211, amends ADR-0036 and ADR-0045).** On the test VM,
  offline, Steam asked about Pajama Sam 2's cloud saves on a window the
  kiosk hides and kept the question. Every later tap, even once Steam had
  signed in again, ended on the grown-up screen with only "Nothing of …
  came on the screen in time." in the journal, until the child logged out
  and back in. The launcher now remembers the question for its game, so
  each such tap names it in the journal, and `docs/TRY.md` says the game
  stays held until the child logs out and back in. Tested in C++, and on
  the test VM the same day: a later tap on the held game named the
  question, and other games still started. Mason chose a line for it too:
  once Steam has signed in again, those taps add "Log out and back in,
  then try it again." to the grown-up screen, and the journal line ends
  "Log the child out and back in, then try it again." There is no line at
  the tap that met the question, nor while Steam is offline or its
  sign-in is turned down, nor for any other question (ADR-0045, "The
  cloud question, once Steam has signed in again"). The line is tested in
  C++, and on the test VM on 2026-10-31 it came at a later tap once Steam
  had signed in again, but not at the tap that met the question nor at a
  later tap while Steam was offline. After the child logged out and back
  in, the game started.
- **The focus ring stands out on light grounds (2026-10-31, #216).** In
  the user test on the test VM the ring at a child's tiles was hard to
  find: Sky on Sand is 1.52:1, and WCAG 1.4.11 asks 3:1 of a focus ring.
  `focus` is now Fjord, 5.77:1 on Sand and 6.29:1 on Paper, for the
  launcher and the Family app. A new `focus-on-ink` keeps Sky, 7.45:1,
  for the login screen's Ink and for the boot screen's password box,
  which is on Ink too; Fjord would be 1.97:1 there. `brand/build.py
  --check` now refuses a focus ring below 3:1 against the grounds each
  ring is for: Sand and Paper for `focus`, Ink for `focus-on-ink`. Tested
  in Python and QML, and on the test VM the same day: a child's tiles and
  the Family app showed the Fjord ring, and the login screen kept Sky.
  The boot screen was not seen there.
- **Give-up spares Steam's interface again (2026-10-01, #117).** A Steam
  update moved Steam's own interface into a sandbox called `srt-bwrap`,
  which the give-up key's `bwrap` match caught. Flatpak's sandbox is now
  matched by its whole name, and a Steam game's container is found as the
  child of its `reaper`. Checked in the VM: a frozen Steam game and a
  frozen Tux Paint end, and Steam's interface stays up. A new test runs the
  real helper in a PID namespace of its own, so it can never touch a real
  app on the machine running it.
- **ADR-0026 (2026-10-01, #99): what counts as the app's window.** In the
  VM a hidden Steam window could stop the tiles working after a game, or
  hold a grown-up screen nothing could clear. The launcher now reads the
  compositor's other window list, which says whether a window is hidden
  and which window it belongs to: a hidden window never counts, the first
  window of a launch and its dialogs are the app, and any other window gets
  the grown-up screen. A program that has run and exits ends its launch,
  each launch has its own process, and Ctrl-Alt-Home always brings the
  tiles back. Checked in the VM. Builds now need `wlr-protocols-devel`.
- **ADR-0025 (2026-09-30, #98): every launch runs in a scope of its own.**
  The grown-up's Ctrl-Alt-Home matched only the roots of Flatpak apps and
  Steam games, so a frozen native ScummVM survived it. The launcher now
  starts each program in `cairn-app-*.scope` in the kiosk, and
  `cairn-give-up` ends those scopes as well. Checked in the VM: a frozen
  Putt-Putt and the speech-dispatcher it had started ended in 0.7 s, and
  Flatpak apps still end as before. A behavioural test freezes a stand-in
  in a scope and runs the real helper.
- **ADR-0024 (2026-09-30, #97, #76): games are a fourth kind.** kidscan's
  manifest now loads in the launcher as it stands: its titles are `games`
  tiles, drawn as the brand sketch draws a game (a Paper card with a
  hairline edge, no new colour), and Footpath 0.2.0 lists them under
  `games` in the Terminal with an outlined chip. kidscan no longer passes
  the Windows-only `--no-console` to ScummVM, and one bad manifest entry no
  longer refuses the rest. A round-trip test runs kidscan's output through
  the launcher's reader. Checked in the VM with Putt-Putt Joins the Parade
  in native ScummVM, from the tile and from `open`.
- **Phase 0 begins.** Its whole purpose is to put a launcher in front of a
  real child before any image tooling exists.

---

## 1. Decisions needed

Each has a recommendation. None is final until an ADR lands in
`docs/decisions/`. Ordered by when they bite.

| ID | Decision | Recommendation | Bites when |
|---|---|---|---|
| **D1** | Project licence (DESIGN §12.3) | **Closed 2026-09-03, ADR-0005.** Apache-2.0 for code; CC BY-SA 4.0 for docs and brand; name and mark are trademarks with a policy in `TRADEMARKS.md`; DCO sign-off; SPDX headers. Repository public from this date. | Closed |
| **D2** | First-party language and UI toolkit (DESIGN §14 Q1) | **Closed 2026-09-03, ADR-0002: C++20 + Qt 6 + QML** for every first-party surface, including the restricted shell. Chosen by the maintainer to learn C++; the technical recommendation had been Python + PySide6 with the same QML. Fallback if a component proves unworkable is exactly that, and the QML carries over. | Closed |
| **D3** | Kiosk compositor for L1/L2 (DESIGN §4.5) | **Closed 2026-09-08, ADR-0017: labwc** in kiosk configuration. ADR-0004 makes Steam at L1/L2 a v1 requirement, and a kiosk has no tray, so the compositor must hide Steam's forced windows with window rules and tell the launcher about them via a foreign-toplevel protocol. cage has neither and stays a measurement baseline. Both halves held in the VM with a signed-out and a signed-in client (`docs/research/steam-containment.md`, `kiosk-containment.md`). | Closed |
| **D4** | Base image (DESIGN §4.1 says Fedora/bootc, not which) | **Closed 2026-09-03, ADR-0006: Bazzite (KDE), `ghcr.io/ublue-os/bazzite:stable`.** One Intel/AMD image for v1; Nvidia unsupported until later. Policy review found no blocker (`docs/research/base-image-policy.md`); compliance is P1-14. Fallback `kinoite-main` + layered Steam. | Closed |
| **D5** | How "level" is stored and enforced (DESIGN §3, §4.3) | **Closed 2026-09-04, ADR-0011.** Supplementary groups: `cairn-l1` … `cairn-l4`, `cairn-guardian`; exactly one per account. Level change = group change. PAM, polkit, the session dispatcher and malcontent policy all key off groups, which is Unix-native, inspectable and legible (Principle 2). Per-child name/avatar/allowlists live in a small config the Guardian tool owns. | Closed |
| **D6** | Display manager and greeter (DESIGN §4.3 describes the login screen, not the component) | **Closed 2026-09-06, ADR-0016: SDDM with a Cairn QML theme.** Stock Bazzite KDE and Fedora 44 KDE ship Plasma Login Manager, whose configuration cannot hide users, limit sessions or take a theme, so provisioning and the Phase 1 image swap it for SDDM explicitly, as Bazzite's own Deck stage does. `SessionDir` offers only `cairn.desktop`, `HideUsers` lists the Guardians, and `/etc/pam.d/sddm` lets `cairn-l1`/`cairn-l2` in without a password. Breeze theme until the Cairn theme lands (P0-11); ADR-0020 un-hides the Guardians. | Closed |
| **D7** | Session dispatch | **Closed 2026-09-04, ADR-0012.** One Wayland session entry (`cairn.desktop` → `cairn-session`) that reads the account's level group and execs either the kiosk compositor + launcher (L1/L2) or `startplasma-wayland` (L3/L4, Guardian). The greeter offers only this session, so a child cannot pick another. | Closed |
| **D8** | Localisation and offline stance (DESIGN §14 Q4, Q5) | **Closed 2026-09-03, ADR-0007.** English-only v1 with all strings externalised from the first commit; offline-capable, not offline-first. | Closed |
| **D9** | Name and architecture of the restricted shell | **Closed 2026-09-05, ADR-0014: Footpath.** A Qt Core interpreter behind a QML surface hosted inside the launcher window, **not** a PTY program; its own repository `Cairn-Linux/footpath` with `docs/TERMINAL-DESIGN.md` as its design document, consumed by Cairn as a pinned submodule and packaged as the `footpath` RPM in P1-2. The tile stays "Terminal". | Closed |
| **D10** | Content filtering (DESIGN §9.2 "TBD") | Two options, both local-config-only to honour §9.3: a **filtered upstream DNS resolver** (simple, but sends every query to a third party) or a **local resolver with blocklists** (private, needs list updates via the OS image). Decide in Phase 2 when the browser first appears at L2. | Phase 2 |
| **D11** | Hardware floor (DESIGN §7 had a 2 GB minimum that contradicted its own 2013–2018 target) | **Closed 2026-09-03, ADR-0003.** Minimum: about 2013 or newer, 4 GB, Intel HD 4000+, UEFI, 64 GB. Recommended: 8 GB, discrete or modern integrated GPU, 128 GB. Published as a game-box Minimum/Recommended panel everywhere it appears. | Closed |
| **D12** | Is Steam at L1/L2 a v1 requirement? (DESIGN §3 table said L3+, §8.3 said all levels) | **Closed 2026-09-03, ADR-0004: yes, all levels.** The maintainer's own kid-friendly Steam library is the use case. Steam integration moves from Phase 3 to Phase 1; containment is proven in Phase 0 (P0-10). | Closed |
| **D13** | Accessibility scope for v1 (DESIGN §14 Q6) | **Closed 2026-09-03, ADR-0008.** High-contrast and large-text modes in v1 as token-set variants; screen reader, dwell click and specialist review in Phase 3. `Accessible.name` on every QML control from the start. | Closed |
| **D14** | Which first-party app carries the aesthetic (DESIGN §6.3) | **Closed 2026-09-03, ADR-0009: none in v1.** The frame, terminal and the launcher's creations gallery carry the identity; survey existing maintained kid software instead; revisit after Phase 2 (story maker leading, then music). | Closed |
| **D15** | ScratchJr on Linux: now, later, never (DESIGN §5.2) | **Deferred 2026-09-03, ADR-0010.** Desired feature; the implementation question (port, contribute upstream, adopt a package) is taken after Phase 0 with child-test evidence. Meanwhile "Build" uses existing software via the survey. | After Phase 0 |

---

## 2. Phase 0 — validate the experience (no ISO)

**Goal.** One child aged 5–8, on a Minimum-tier laptop (ADR-0003), uses the L1
session unsupervised for twenty minutes.

**Exit criterion.** The child: logs in from an avatar tile; launches and
returns from at least two apps, one of them a Steam-routed title; uses the
shell to open something; hits an error and recovers without help; never leaves
the kiosk. Observations are
written up in `docs/research/`. Then, and only then, Phase 1.

**Exit, 2026-10-12 (ADR-0031).** Phase 0 ends on the children's evenings of
2026-10-10 and 2026-10-11 on the kids' laptop, short of this criterion as
written. Seen, by children in the 5–8 band: logging in from a tile,
launching apps including Steam games, and twenty minutes alone. Seen as far
as the journal shows: coming back to the tiles, and staying in the kiosk,
though Steam's overlay was on (#74). Partly seen: an error. On 2026-10-10
twelve of thirteen Steam presses started nothing and the children went on to
other tiles, but the launcher said nothing then. Its grown-up screen for
this (ADR-0030) came after, and no child has seen it. Not seen: using the
Terminal, and a Minimum-tier laptop. Not met: #8's prerequisites for Steam
(#25, #74, #88). What was not seen moves to P1-17 (child test 2), P1-1 (the
4 GB floor) and P1-13 (Steam). Row by row: `docs/research/child-test-01.md`.

**What Phase 0 deliberately skips.** Guardian GUI (the provisioning script and
a CLI stand in), first-boot wizard, quick-actions overlay, ISO, CI, signing.

**P0-4 and P0-5:** nested labwc on the dev PC; the test laptop only for RSS
and the VT-switch row.

| ID | Task | Depends on | Done when |
|---|---|---|---|
| **P0-1** | Repository, planning, brand tokens and mark as code | — | This commit. |
| **P0-2** | **Provisioning script** `provision/` that turns a stock Bazzite KDE install (ADR-0006) into a Cairn machine: creates the level groups from ADR-0011, one Guardian, one L1 child; installs the kiosk compositor and the Phase 0 app set (Tux Paint, GCompris, ScummVM via Flatpak/dnf); installs the session entry and the display manager and greeter configuration (D6). Idempotent; safe to re-run. `cairn-provision.sh` ran clean twice on the fresh VM on 2026-09-06 (groups, accounts, labwc and ScummVM layered, Tux Paint and GCompris Flatpaks, kiosk config, launcher). The session entry and dispatcher (P0-3) and the level-group polkit rule (#35) were added as they landed. | — | Runs clean twice on a fresh VM. |
| **P0-3** | **Session dispatch and greeter** in `session/`: `cairn-session` dispatcher (ADR-0012), `cairn.desktop`, display manager and greeter configuration (D6), PAM rule for passwordless L1/L2. Resolves D6 only. **Done 2026-09-06 in the VM** (ADR-0016): stock Bazzite KDE ships Plasma Login Manager; provisioning swaps in SDDM, offers only `cairn.desktop`, hides Guardians, and lets `cairn-l1`/`cairn-l2` in without a password from the greeter only. `ada` landed in the kiosk with Enter on an empty field; a `cairn-l3` account and the hidden Guardian (through the Breeze "Other" button) landed in Plasma with a password; `su - ada` and `ssh ada@` fail. Left: the Cairn theme (P0-11, ADR-0020). The level-group polkit rule (#35) landed 2026-09-08. | P0-2 | Record which display manager stock Bazzite KDE ships (`rpm -q sddm plasma-login-manager` and `readlink -f /etc/systemd/system/display-manager.service` in the VM); child account lands in the kiosk with no password prompt; Guardian account lands in stock Plasma with one. |
| **P0-4** | **Kiosk containment test** with labwc running a placeholder client: a launched Tux Paint or ScummVM window appears on top and closing it returns to the launcher; Alt-Tab, Super, and Ctrl-Alt-Fn VT switching are unreachable; a focus-stealing X11 client cannot steal focus under XWayland. Steam-specific rows live in P0-10. Nested rows ran 2026-09-06: Tux Paint on top and back, focus requests refused and X11 titlebars removed by a new window rule, VT keysyms removed by `session/labwc/environment`. The VM rows ran 2026-09-08: shortcuts and VT switching hold at the real console; `pkcheck` as the child said polkit lets a child power off, mount and change Wi-Fi; the rule in `session/polkit/` (#35) landed the same day and the row passes from inside the child's session. The hung-app row (#41) is answered by ADR-0018: Ctrl-Alt-Home runs `cairn-give-up`, verified against a frozen app in the VM. The child's own way out (#77), found missing in the first pilot, is ADR-0019: Super+Q closes the app in front, verified in the VM 2026-09-29. A user test on 2026-10-31 found that Ctrl+F5 in a ScummVM game opens ScummVM's own menu, whose Return to Launcher leads to ScummVM's game manager (#215); the kiosk now keeps Ctrl+F5 from every app, checked headless and in the VM, with a try on a real computer still to do. Plain F5 in SCUMM games still opens that menu, seen in the VM in Pajama Sam 2, and by ScummVM 2.0.0's source so does F5 held down before Ctrl in any game; whether the kiosk takes F5 too is not decided. Checking #215 in the VM also found that labwc looked up the programs its keys run through a `PATH` that began in the child's own home (#244); the kiosk's `environment` file now gives it the system's folders only, checked headless, and on 2026-12-15 in a child's session in the VM, where Ctrl-Alt-Home, the volume keys, a Steam game and the Terminal all worked. | — | Written checklist in `docs/research/kiosk-containment.md`, all rows pass or have a named mitigation. |
| **P0-5** | **Launcher v0** in `launcher/`: a C++/QML app. Six tiles from `Cairn.Brand.Tokens`, colour by kind; keyboard and mouse navigation. Slices 1 to 3 landed 2026-09-04 (six tiles, navigation, `QProcess` launch from a `kidscan` manifest, the "Something needs a grown-up" screen on failure and on a window nobody launched, via `ext-foreign-toplevel-list-v1`, tests). Slice 4 added the labwc kiosk configuration in `session/labwc/`, whose window rule makes the launcher fullscreen; the launcher itself has no fullscreen option. The window listener and the fullscreen rule were checked by hand under nested labwc 0.9.6 on 2026-09-04. The grid scrolls since 2026-09-05 (slice 7, ADR-0015), and by two fingers on a touchpad since 2026-12-11, wherever the pointer is, a row for about each centimetre; that change also made a mouse wheel work under labwc, where Qt names every wheel event a touchpad's (#335, seen headless; the laptop's touchpad is still to try). Memory and latency recorded 2026-09-08 in the VM (`docs/research/launcher-footprint.md`): about 145 MB proportional idle, 235 MB for the whole session, first frame 0.2 s after exec, tiles 1.75 s after Enter at the greeter; the laptop run moves to P1-1 (ADR-0031). The launcher tracks a launched app by its window, not its process, so `steam -applaunch` returning at once no longer looks like a stray window (#42, verified in the VM with a Steam-routed title). A close request is one step back and never closes the launcher in the kiosk (ADR-0019, 2026-09-29). A child logs themselves out from a button above the tiles (ADR-0021, 2026-09-30). A pressed tile answers at once: the Cairn mark builds itself over "… is starting." until the app's window has stayed up for 3 s, so a game's splash does not take it away (ADR-0028, #129, 2026-10-07 and 2026-10-08). A launch that shows nothing before its wait ends says it did not start, on the grown-up screen, instead of going back to the tiles (ADR-0030, #139, 2026-10-11). A Steam game Steam is still getting ready keeps the starting screen, which says so (ADR-0036, 2026-10-20, accepted 2026-11-20). A tap Steam lost while it updated itself is sent again (ADR-0037, proposed, 2026-10-20). Game tiles show the game's picture from the Guardian's Steam (ADR-0035, proposed, 2026-10-19). Remaining: pictures for the other tiles (DESIGN §14 Q3). | — | Runs as a window under Plasma and fullscreen under nested labwc; RSS recorded in `docs/research/launcher-footprint.md`. |
| **P0-6** | **Restricted shell v0** in `shell/`: C++ interpreter behind a QML text surface. L1 vocabulary candidate of six real commands (`ls`, `cd`, `open`, `cat`, `help`, `exit`), large type, aggressive completion, suggestion-style errors ("I don't know \"opn\" — did you mean open?"), icon-augmented `ls`. Nothing destructive reachable. The interpreter is a pure C++ class with no Qt GUI dependency so it is unit-testable in isolation. Slices 1 and 2 landed 2026-09-04 and 2026-09-05: the interpreter over doors and `home`, six words, suggestions, completion, and the surface inside the launcher with `open` through `AppLauncher`. Split into `Cairn-Linux/footpath` on 2026-09-05 (ADR-0014). Remaining, in that repository: a `--home` layout file, icons on `ls` beyond colour chips (DESIGN §14 Q3); here: a child opening something from it, which Phase 0 did not see (P1-17, #83). | P0-5 | Child can open an app from it. Vocabulary written up for testing (DESIGN §14 Q2). |
| **P0-7** | **malcontent-on-Plasma check** (DESIGN §14 Q7). In a VM: install malcontent, restrict a test user, log into Plasma, confirm restricted Flatpaks refuse to launch and the restriction UI is reachable. **Done 2026-09-06:** yes on both counts, recorded in `docs/research/malcontent-plasma.md`; §4.5 and §9.1 stand. malcontent 0.14's own session timer and web filter are recorded there for P1-9, D10 and #38. | — (parallel) | Result recorded in `docs/research/malcontent-plasma.md` and, if it changes §4.5 or §9.1, an ADR. |
| **P0-8** | **Import `kidscan`** into `tools/kidscan/` with its README; no GUI yet. | — (parallel) | **Done 2026-09-03.** Imported with a fixture-based test suite. Ran against a real library in the VM on 2026-09-08 (four Humongous titles, all detected as native ScummVM), which found and fixed the headless-detect bug; the rest of #24 stands. |
| **P0-9** | **Child test.** Real hardware, real child, twenty minutes, observer takes notes and does not intervene unless asked. Iterate on P0-5/P0-6 and repeat at least once. A pilot ran 2026-09-25 in the VM (#8), not the exit test; its findings are #77–#83, and #77 is closed by ADR-0019. Two children at L1 used the kids' laptop offline on 2026-10-10; its findings are #138–#141, the first being that a child who cannot read cannot tell the games apart. The younger child used it alone and online on 2026-10-11. **Done 2026-10-12 (ADR-0031), short of the exit criterion as written:** Phase 0 exits on those two evenings; the Terminal, the grown-up screen and the 4 GB floor were not seen and move to P1-17 and P1-1. | P0-2…P0-6, P0-10 and P0-11 | Write-up in `docs/research/child-test-01.md`. Phase 0 exit criterion met. |
| **P0-10** | **Steam containment spike** (ADR-0004; the riskiest item in the design, so it runs early). **In the VM**, under labwc: start the client with `-silent` at session start; launch a game with `steam -applaunch`; force the client window open (`steam steam://open/main`, a pending client update, a signed-out client) and confirm window rules keep it off the screen; confirm the launcher learns of the foreign window via `ext-foreign-toplevel-list-v1` (P0-5) and can show "Something needs a grown-up"; confirm Family View PIN locks store/community/friends when a window does slip through. **On the Minimum-tier laptop:** record idle RSS of the client against the 4 GB floor; confirm Ctrl-Alt-Fn VT switching is unreachable. Note that the Steam client is an X11 app under XWayland, so rules match its `WM_CLASS`. **Ran 2026-09-08 in the VM with a signed-out client** (`docs/research/steam-containment.md`): the rule in `session/labwc/rc.xml` hides the sign-in window from its first map and the launcher names it on the grown-up screen; `steam://open/main` and `-applaunch` change nothing signed out; the client is about 800 MB proportional; Settings › Family has no Family View. Bazzite's `bazzite-steam` wrapper puts a KDE dialog on the child's screen on first run, so the session must start `/usr/bin/steam -silent` itself (P1-13). The signed-in rows ran the same evening: no window from a silent client, the forced main window hidden and named, `-applaunch` from a tile up and back, the login through a reboot; the client is 1.4 GB proportional signed in. D3 closed with ADR-0017. Left, now under P1-13 and P1-1 (ADR-0031): the child-role check (needs a child in the family), Steam's toast over the game, the laptop memory run, and whatever Valve forces (update, Steam Guard, expiry) when it does. | P0-3 | `docs/research/steam-containment.md` with every row passing or named as an accepted gap; D3 closes with an ADR. |
| **P0-11** | **The Cairn login screen** (ADR-0020, moved from P1-16): an SDDM theme after the brand guide's "Who's playing today?" sketch, every value from `Cairn.Brand.Tokens`. A tile per family member, children first, then Guardians; a circle in a brand colour with the first letter, the name beneath. An L1 or L2 child logs in with one press; any other tile asks for the password on the same screen. A small C++ QML module reads which kind an account is from its groups (ADR-0011), with Qt Test coverage. An account outside the family gets a password tile after the Guardians. Provisioning drops `HideUsers`, installs the theme and its module, enables `authselect`'s `with-faillock` and keeps its count in `/var/lib/faillock` so a reboot does not reset it. **Done 2026-09-30 in the VM:** the theme loads under the real SDDM with `ada`, `guardian` and the installer's `bazzite` (shown as "cairn") in that order; `ada` reached the kiosk with one Enter; three wrong passwords for `guardian` wrote three entries to `/var/lib/faillock` (labelled `faillog_t`), the right password was refused while locked and still after a reboot, and after `faillock --reset` the Guardian reached Plasma. The run found that an empty Enter counted as a wrong password; the theme no longer sends one. The children logged in from it on the kids' laptop (P0-9). Since 2026-11-05 the screen says when an account is locked and for how long (#284, ADR-0052; VM checks open). Anyone can restart or power off from it, after one question (ADR-0063, proposed, part of #326; checked in the VM on 2026-12-15: all passed but the power button's hold after Switch User, which gets a change of its own). Left: the Atkinson fonts, which the VM does not have. | P0-3 | Checked in the VM: `ada` logs in with one press, `guardian` with a password, repeated wrong passwords lock `guardian` out for a while, still after a reboot, and the screen says so plainly; `qsTr()` and `Accessible.name` everywhere; 18px minimum. |

---

## 3. Phase 1 — MVP image (L1 only)

Ships: launcher, shell, core educational apps via Flatpak, ScummVM and Steam
integration, Guardian role with account creation and level management,
first-boot wizard, quick-actions overlay, signed image, CI, ISO.

| ID | Task |
|---|---|
| P1-1 | Measure image size and first-boot RAM on both hardware tiers with the Steam client resident. On the Minimum tier this includes the laptop runs Phase 0 left (ADR-0031): the launcher's memory and Tux Paint's start (`docs/research/launcher-footprint.md`), and the Steam client's memory (`docs/research/steam-containment.md`). Until the project has a Minimum-tier laptop, the VM gives upper bounds, not floor numbers. Disable Bazzite's first-boot portal, Game Mode session and Waydroid. Done ahead of them on 2026-11-03: Bazzite's first-login step, which ran a root step in every account, a child's included, is out of the image, and a build check keeps it out (#261, `build_files/bazzite-extras.sh`). The network inventory issue #36 asks for has its first pass (2026-11-12, `docs/research/network-activity.md`): what the image contacts without being asked, read from the image's files, with one proposal for each thing that runs. Still open: the maintainer's decisions on those proposals and the capture on a running system, and until both are done #36's interim public wording stays in force. On 2026-11-12, rpm-ostree's "count me" report, which Fedora's presets turned on and which went to Fedora's and Terra's servers once a week, is off: its timer and service are masked, no repository file asks for the count, and a build check keeps it so (#36, `build_files/no-countme.sh`). On 2026-11-15 the image began to keep four reports off, with one build check (#36, `build_files/check-reports-off.sh`): Homebrew's usage reports, the line Flatpak adds to app downloads naming the system and Tailscale's logs, each a default a grown-up can change on the computer, and KDE's usage reports in an L3 or L4 child's login, where System Settings' User Feedback page is hidden too. |
| P1-2 | Package launcher, shell and session as RPMs (in-tree spec files, built in a Containerfile stage or via a COPR). Footpath is packaged from its own repository (ADR-0014). Until then the first image compiles Cairn in a build stage and copies the tree `cmake --install` makes, with every file where an RPM would put it (ADR-0038, accepted, 2026-10-21); the install rules and their test landed that day. |
| P1-3 | Build the first image on the dev PC and boot it in the VM (#164, ADR-0038): the build stage and the steps provisioning does by hand for the whole machine (packages, SDDM, groups, folders, faillock; both built on the dev PC and booted in the VM 2026-10-21), then what is the family's own (slice 4: `provision/cairn-family-setup.sh` and the renumbering of `cairn-guardian`, built 2026-10-21 and run in the VM that day, renumbering included), then name and logos (slice 5: `os-release`, `generic-logos` for `fedora-logos`, the Cairn mark in Bazzite's logo places, Bazzite's welcome and support links removed; built 2026-10-21 and booted in the VM 2026-10-21). The build stage's tests pass again from 2026-10-30: two Guardian tests now say their own locale, since a container build has none, one waits for its buttons to be laid out before it clicks, and the stage has the one file from `system_files/` a provisioning test reads. Since 2026-11-02 the build names the commit and Cairn's version in the image's revision and version labels with `podman build --label`, the version in image-template's `<tag>.<date>-<commit>` form with `dev` as the tag (`docs/DEVELOPMENT.md`). Since 2026-11-15 the same version goes into `os-release` as `IMAGE_VERSION`, from `--build-arg CAIRN_VERSION`, so Family's About page (#308) and `hostnamectl` can show it; with none given there is no such line, and the `Justfile` adopted below must pass it too. Since 2026-12-09 the `Containerfile` names the Bazzite base by its digest, with Bazzite's dated tag beside it, 45.20261117.1 that day; a check stops the build when the tag and the base disagree, the image names its base in a label, and a person moves the pin on purpose (#320; `docs/DEVELOPMENT.md`, "Moving the base"). The kids' laptop's move to the image was rehearsed in the VM on 2026-11-02, from its snapshot of a Bazzite set up by hand to the image built from e005b7a, and again on 2026-11-03 to the image built from 2d37676, and `provision/README.md`'s list for that move now says what they found; no Steam was signed in during either rehearsal, but a game then started on the VM's copy of the moved laptop in the Steam session of 2026-11-03 (snapshot `ada-signed-in-2026-11-03`, ADR-0049). The laptop itself moved on 2026-11-04, to the image built from 2d37676 (ADR-0051; #287 names the image), and was updated on 2026-11-05 to the image built from 00f4d67 and on 2026-11-07 to the one built from 57bd89a, which it still ran when last looked at on 2026-11-22. Adopt `image-template`'s `Justfile` and `build.yml`, with its rechunk step (`just ostree-rechunk`); then measure the image and one update's download again, because today the image carries the base's initramfs as well as Cairn's (#262, ADR-0044); decide who renews the pin of the Bazzite base, which a person moves until then (ADR-0006, #37); generate cosign keys; add `SIGNING_SECRET`; push to `ghcr.io/cairn-linux/cairn` as a private package, made public only after P1-14, #86 and P1-17 (ADR-0031). |
| P1-4 | ISO from an installer image Cairn builds (ADR-0050, proposed); until its slices land, via `bootc-image-builder` (`disk_config/iso.toml`). Cairn keeps its own ISO step rather than image-template's `build-disk.yml` (ADR-0050, proposed). Test install on both tiers. The image ships no user accounts and `sshd` disabled, and the ISO configuration does not let the installer create a user; the first account is the Guardian from the first-boot wizard (ADR-0020). Prepared 2026-10-21 (#164, ADR-0038 slice 6): `disk_config/iso.toml` (Anaconda's Users module off, a kickstart so the installer asks before it touches a disk, hostname `cairn`), `tools/build-iso.sh` run once with `sudo`, the builder pinned in `cairn.env`. Built on the dev PC and test-installed in a new VM `cairn-iso` 2026-10-22, from a private test config with a test Guardian: a 6.0 GB ISO, an installer that stops for the language, disk, keyboard and time, and a computer called `cairn` with Cairn Linux boot titles, the groups at their numbers and Cairn's login screen. ADR-0050 (proposed 2026-11-03) changes how the ISO is made, in five slices: Cairn's own installer image on Fedora's bootc image, with Anaconda, `generic-logos` and Cairn's art, made into the ISO by image-builder's generic ISO type, with a kickstart that lorax's `mkksiso` adds to the finished ISO. On a computer started with EFI the kickstart queues Universal Blue's key, and a grown-up enrolls it once, on a blue screen at the first start, with a password from the install notes (#260, decided by Mason on 2026-11-02). It is checked in a VM with Secure Boot on before the first ISO goes to a friend; thirteen choices in the ADR are Mason's. Left: an install with no account (untested), Secure Boot (ADR-0050 slice 4, with its checks in a VM with Secure Boot on), the installer's Fedora artwork (ADR-0050 slices 1 to 3, P1-14), the install notes (slice 5), the Minimum and Recommended panel in the installer, which ADR-0003 asks for and the install notes show first (ADR-0050 choice 13), an ISO workflow in CI that runs Cairn's own steps, after P1-3 and in place of `build-disk.yml` (ADR-0050 choice 12), whether a Guardian's tile belongs on the login screen (maintainer's question), and the installs on both tiers. |
| P1-5 | Guardian tooling: a CLI first (`create-child`, `set-level`, `set-pin`, `allow-app`, and `install-app` / `remove-app` from the curated list at `catalogue/`, ADR-0015), then a minimal GUI on it. Level changes symmetric (DESIGN §3). Planned first: a Guardian opens a chosen child's own Steam from their own login, to sign in, switch account or change Steam's settings, without ssh or `rc.xml` (ADR-0032, proposed; `docs/research/steam-visit.md`; #131). Its root helper and the Guardian's window are in: "Steam for <child>" in a Guardian's menu opens `guardian/`'s window, which runs `session/bin/cairn-steam-visit` with `pkexec`, closes the Guardian's own Steam for the visit, and closes the visit on Done, the screen lock or its close button. Since 2026-12-14 the helper finds the Guardian's Wayland socket whatever its number: on the kids' laptop KWin 6.8 named it `wayland-1`, and visits there were refused while the helper looked only for `wayland-0` (seen 2026-12-12, a section in ADR-0032; the fix is tested, not yet run on the laptop or in the VM). Since 2026-10-30 the window follows its words for every message, puts its height back if KWin gives it an old one, and asks to come to the front when a step has a button to press (#172, open until the cut-off buttons are seen fixed in the VM). Since 2026-10-31 it is no taller than the free height Qt gives, less room for its title bar and the panel, so on a short screen, such as a parent's at 200%, its words scroll and Open and Done stay in sight (#231, seen on the VM on 2026-10-31: the title bar and the panel took 76 of the 84 px kept). A child who tries to log in meanwhile is refused by PAM, and the login screen says a grown-up is setting something up and to try again soon. ADR-0032 is accepted once the rest of the checks under its Consequences pass: those that need a signed-in Steam. Its main one, a sign-in made in a visit reaching the kiosk, passed on 2026-11-03 (ADR-0049's check 1); Exit in Steam's menu was not tried. Since 2026-11-20 the visit's window and Family ask for the password only, because the image's password boxes offer no fingerprint; the maintainer chose to turn the fingerprint on later, in a change of its own, once a computer with a reader can check it, and that change carries ADR-0032's fingerprint check (#264). Games are installed once, from the Guardian's own Steam, into a folder only Guardians can write, and each child gets their own copy, so saves stay in the child's home (#130); ADR-0033 (proposed) and `docs/research/shared-steam-library.md` say how. The kids' laptop moved over on 2026-10-13, and seven of the sixteen checks ADR-0033 needs have passed there, and the first half of check 11. Provisioning now makes that folder and copies its games into each child's own library, as the child, with the visit helper's lock. It also makes the game tiles from that folder, in `/var/lib/cairn/games.json`, which a re-run keeps and the launcher reads with `--games`, each with the game's picture from the Guardian's own Steam (ADR-0035, proposed, 2026-10-19); not yet run on the laptop. The command under the Guardian's tool landed 2026-10-22 (#167 slice 1, ADR-0039, accepted 2026-10-23): `cairn-family create-child` and `set-level`, a root command in C++ behind its own polkit action that asks for a password for every change. It gives levels 1 and 2 only, refuses any account Cairn did not make, and writes the child's "Steam for <child>" entry. The family's setup on the image makes its children with it. The login screen and the command share one account rule in `accounts/`. The window on it followed 2026-10-23 (#167 slice 2, ADR-0040, accepted 2026-10-23): the Guardian tool, "Family" in a Guardian's menu, a program of its own whose first page, Children, lists each child with their level, adds a child at level 1 or 2 and moves a child up or down with the same button. It makes the login name from the child's name and runs `cairn-family` through pkexec, one change at a time, with one plain sentence for every answer. Both ran in the VM on 2026-10-23, at the Guardian's desktop with the real password prompt. Each child gets their own list of games, chosen on a Games page in the Guardian tool (ADR-0041, proposed 2026-10-27), in six steps; the first, a copy that follows a list, is in, and so is the second, `cairn-family save-games`, the root side of the page's Save, which copies each child's newly ticked games as a system job and writes their own list in `/var/lib/cairn/games/`, the third, a switch between the Guardian tool's pages and a Games page that shows each child's list over a grid of the shared games' pictures and opens the child's own Steam, and the fourth (2026-10-28), highlighting games and Save, with the image's launcher reading each child's own list and the family's setup no longer copying every game. Step 5 followed on 2026-10-29: a logged-in child's games are greyed and blurred with **Log Ada out**, which only logs them out (`cairn-family log-out`, its own password), and Save opens a progress window with a warning not to log out or close the lid, while a `systemd-inhibit` lock keeps the computer from sleeping mid-copy. It replaced the first version's "Later" and "Log them out now". The Games page also names any game in the Guardian's own Steam library rather than the shared folder, and says how to move it there in Steam's Settings (2026-10-29, a note in ADR-0041). On 2026-10-30 the Guardian tool gained a third page, Your account, for the Guardian's own password and picture, and System Settings lists it as "Family" in place of Plasma's Users page, which the image hides (ADR-0043, proposed). Since 2026-10-31 a new password there brings an offer to change KDE Wallet's password too, as the Users page did (ADR-0043), checked in the VM that night. ADR-0042 (proposed 2026-10-29) has the Games page list every game in the Guardian's own Steam and Save move a picked game into the family folder, so a parent no longer adds that folder in Steam's Settings › Storage. Its first step landed on 2026-11-01: `provision/cairn-share-games.py` moves a picked game from the Guardian's own Steam into the family folder by reflink, as the Guardian and with their Steam closed, and adds the folder to their library lists once; nothing runs it yet. Since 2026-11-03 the copy step leaves Steam Cloud's marker, `steam_autocloud.vdf`, which names the grown-up's Steam account, out of a child's copy, and the move step leaves it out of a moved game, so that a child's own Steam can write its own; a copy made before then loses it only while it is byte for byte the shared folder's, and a game's saves are still copied (#250, a section in ADR-0033, ADR-0041 and ADR-0042). On the test VM on 2026-11-03 a child's Steam, signed in to an account other than the Guardian's, wrote its own marker in a copy without one, and replaced the Guardian's marker put in by hand with its own, asking nothing either time; what it does with real saves beside another account's marker is still to be seen. Since 2026-10-30 a Save and a Look also copy Steam's tools from the Guardian's Steam into a tools folder, and each child's copy takes the tools their Steam lacks from there, so a new child's first game should not wait for the tools Cairn has copies of (ADR-0046, proposed, #206; checked in the VM with a child's own tools set aside, not yet on a child whose Steam never had them). Since 2026-10-31 a game keeps its picture while a child has it, a picture copied later reaches every child who has the game, and the Save's window and the game's card name a game without a picture and say how to add one (ADR-0047, accepted 2026-11-20, #205). ADR-0060 (proposed 2026-11-20) would let a parent fill a missing picture from Steam's store, only after a yes or a press in Family; nothing of it is built yet. Look for new games now names the games it found, or says there are none, its password box speaks of looking as well as of changing a child's games, and a Look whose games list could not be made says so first (2026-10-31, #220, #227, a section in ADR-0041). Since 2026-10-31 the Save's window keeps Close in sight under words that scroll, and a game card stays under the pointer when a sentence above the grid comes or goes, also when the card is at the page's edge (#218, #219, seen on the VM on 2026-10-31). Since 2026-11-01 Family opens with the keyboard on its Children button, so Tab works at once, and Up, Down, Page Up and Page Down scroll the words in the Save's window and the Steam window from the button under them (#242, #243, seen on the VM on 2026-11-01). ADR-0048 (proposed 2026-11-01, #181) puts **Update Ada's Steam** on the Games page: after a warning and the password, a child's own Steam updates itself out of sight while the child is logged out, with a card, Stop and a 90-minute limit, through `cairn-family update-steam` and a new mode of the visit helper; nothing of it is built yet. Since 2026-11-07 the Children page changes a child's name, at any level, through `cairn-family set-name`, and a child can no longer change their own name, nor their picture or language through AccountsService (ADR-0056, accepted 2026-11-11, #292). Since 2026-11-09 it also chooses a child's language, through `cairn-family set-language`, and an L3 or L4 child's Plasma starts in it and hides the page that changes it (ADR-0058, accepted 2026-11-11, #299). Since 2026-11-12 the Children page reads the accounts again each time it is shown, each time Family comes back to the front, and before each change, so a child removed in a terminal while Family is open leaves the list and no longer holds their name; before, Add a child refused that name until another change was answered or Family was closed (seen on the VM on 2026-11-09; on 2026-11-12 the fix was tried once there, on a test image with other branches merged in, and the row went and Add a child took the name again). The sentence under the rows for the last change now goes once a read finds a child it is about gone from the list, back on it, or there with another name, level or language, and stays otherwise; before, "Cy can log in now" stayed after Cy's account was removed in a terminal, and "Cy is not a child's account on this computer" after Cy was added again (seen on the VM on 2026-11-12; the fix is tested, not yet run there). Since 2026-11-12 Add a child also shows levels 3 and 4 as planned, each with a sentence on what it will be, and neither can be chosen (ADR-0040; tested, not yet seen on the VM). Next: what ADR-0058's image runs left untried, ADR-0041's VM checks (step 6), ADR-0042's steps 2 and 3, #250's check with real saves, ADR-0043's checks with the image's own paths, ADR-0046's and ADR-0047's VM checks, ADR-0048's checks that need nothing built, its pieces, and the checks on them, `reset-child` (P1-8), `set-pin` (#35), and adopting an existing account (#113). |
| P1-6 | First-boot wizard (DESIGN §4.3.1): Guardian account (the only required step), PIN with its warning, an optional security key for the Guardian (ADR-0020), an optional first child, the starter set from the curated list with Tux Paint pre-ticked (ADR-0015), game scan offer, where creations live. Add Wi-Fi setup, which the design doc's list omits and the starter set needs. No secret (a password, the PIN) is ever traced, logged or passed as a command-line argument: a program that needs one reads it on its standard input, as `cairn-family set-own-password` does (#103, #111, ADR-0043). |
| P1-7 | Quick-actions PIN overlay with the fixed allowlist (DESIGN §14 Q8): extend time, unlock one app this session. Logging out is the child's own since ADR-0021. Nothing persistent. |
| P1-8 | Child account reset and creations export (DESIGN §11): skeleton home, one protected creations directory, sync to a Guardian-readable location. |
| P1-9 | Time limits and schedules. malcontent does not do this; needs a session-side timer with a calm end-of-time screen and logind integration. (Gap in the design doc; add a section.) |
| P1-10 | Update policy: `bootc upgrade` timer, apply on reboot; rollback documented as a one-command Guardian operation. |
| P1-11 | Documentation site skeleton: install, hardware tiers stated plainly, "what this does not do" (no remote management), rollback, getting creations out. |
| P1-12 | Guardian-loss recovery path (DESIGN §14 Q9) decided and documented. |
| P1-13 | Steam integration (moved from Phase 3 by ADR-0004): client `-silent` at login (done for a child with a Steam tile, ADR-0027), `steam -applaunch` tiles from the `kidscan` manifest (game tiles from the shared folder, with pictures found by app id and kept while a child has the game, ADR-0033, ADR-0035, ADR-0047; filled from Steam's store after a parent's yes or press, ADR-0060, proposed), launch watchdog with the "needs a grown-up" screen (a game Steam is getting ready waits and says so, ADR-0036; a tap lost to Steam's own update is sent again, ADR-0037, proposed; a Steam that cannot sign in ends the wait soon, #182; Steam's updater windows are hidden while it updates itself, #183; a launch Steam stops on part-way gets Steam started again once and otherwise says to log out and back in, #206 and ADR-0045; a later tap on a game Steam holds behind a hidden question names it in the journal, and for the cloud question, once Steam has signed in again, the grown-up screen says to log out and back in, #211 and ADR-0045; offline, the journal names the internet beside a hidden question, #274; the journal says what Steam asks and why it refused, and Steam preparing shaders counts as getting ready, ADR-0036; a Steam whose sign-in was turned down gets "Log out, then a grown-up can fix it from their own login." on the grown-up screen, and a Guardian signs it in again from their own login, ADR-0049 and ADR-0032, proposed; a child's Steam gets the parent's Steam tools with their new games, ADR-0046, proposed; a Guardian can update a child's Steam out of sight while the child is logged out, so a tap waits less often for Steam's own updates, ADR-0048, proposed), the child role in a Steam Family, Steam Families documented as the family's relationship with Valve, Flatpak-vs-RPM client decision. Builds on P0-10. From P0-10 (ADR-0031): what a child-role account's client locks, once the family has a child member; Steam's toast over a running game; and what a client update, a Steam Guard prompt or a sign-in expiry puts on the child's screen (`docs/research/steam-containment.md`). Found on the test VM on 2026-11-03: offline, a game Steam had set up, one with Steam Cloud saves, waited on a window the kiosk hides (#274); Steam's updater window showed for about a second at a child's login before the kiosk hid it (#275); and after a game quit, the starting page stayed 10 to 15 s before the tiles came back (#276; timed on 2026-11-07 at 15 s after the tap, about 60 s just after login; the tiles now come back as Steam says the game ended, ADR-0057, proposed). |
| P1-14 | Base image compliance. Checklist in `docs/research/base-image-policy.md`. Done in the image on 2026-10-21 (ADR-0038, slice 5): `os-release` rewritten, `fedora-logos` swapped for `generic-logos` (a `cairn-logos` package can follow with P1-2), no `fedora-release-notes`, Bazzite's terminal banner and support links removed, Bazzite, Universal Blue and Fedora in `NOTICE`. The boot screen is Cairn's own since 2026-10-29 (#165, ADR-0044, proposed): the stones building at boot and shutdown, on Ink since 2026-10-31, a plain disk-password prompt, and an initramfs the image builds again, so a computer that updated from Bazzite is called `cairn` and has "Cairn Linux" boot titles (checked in the VM that day). The grown-up's start-menu button shows the Cairn mark under both names it may hold, existing accounts included (#166 step 1, 2026-10-30). The pictures a grown-up chooses from are KDE's own: the image removes the game art Bazzite adds to Plasma's picture folder (#166, ADR-0043, 2026-10-31). The Guardian's wallpaper, colours, loading splash and lock screen are the rest of #166. The image's labels name the commit and Cairn's version when the build is given them (2026-11-02, `--label` in `docs/DEVELOPMENT.md`'s build command). `os-release` names that version as `IMAGE_VERSION` too (2026-11-15). The README says Cairn is not affiliated with Bazzite, Universal Blue, Red Hat or the Fedora Project, with Fedora's notice and attribution in its guidelines' own words, which `NOTICE` now uses too (2026-11-02). A plain `fastfetch` draws no logo, where it drew Fedora's beside "OS: Cairn Linux", picked from `ID_LIKE` (seen 2026-11-02): the build writes `/etc/xdg/fastfetch/config.jsonc`, which asks for none, and its check stops if one comes back (2026-11-12, checked in a container from an image built before the change with the new build lines run in it, and as steps of a build on top of that image; no image is built from this change alone; one test image that holds it with five other branches ran on the test VM the same day, where a plain `fastfetch`, typed once in the test Guardian's terminal window and once in a level 3 test child's, drew no logo; a person's own fastfetch config that names no logo, as `fastfetch --gen-config` writes it, still gets Fedora's). Family has an About page with the not-affiliated line, Fedora's "not provided or supported" notice with its address, and the attribution (2026-11-12, ADR-0040, "The About page"; tested, not yet seen on the VM or on an image). Left: that page seen on an image, the not-affiliated line and the Fedora "not provided or supported" notice on the website (`cairn-site`), the installer's artwork (bootc-image-builder installs `fedora-logos` there, slice 6; ADR-0050, proposed 2026-11-03, replaces that installer with Cairn's own image, with Cairn's art and no Fedora art, which answers PR #259's choice 7: no generic-art step first), and Bazzite's updater and portal menu entries (P1-1). Blocks publishing any image. |
| P1-15 | High-contrast and large-text modes as per-child Guardian settings, driven by token-set variants from `brand/build.py` (ADR-0008). |
| P1-17 | **Child test 2** (ADR-0031): what Phase 0 did not see. A child opens something from the Terminal, with the tile as it is: #83's choice of how a child who cannot read meets it is made after the test (maintainer, 2026-11-02); a child leaves an app on their own (#77); a child meets the grown-up screen and presses Back (ADR-0030); Steam games with the overlay off (#74) and a Guardian's way to fix Steam from their own login (ADR-0049; the in-session step-in stays #88), or no Steam in that run, as #8 asked. Also #8's script rows, none of which an evening ran: a native ScummVM game scanned, launched, quit and launched again; ScummVM frozen and ended with Ctrl-Alt-Home; every help button and outside link in the allowed apps; a stale or unrelated window that cannot trap the child; a sibling at the login screen and the Guardian tile; a level change interrupted part-way, which fails closed; no path from a child's session to Plasma. A child at the tiles with the battery low, and whether a child who cannot read notices the battery's fill (ADR-0034). Whether children read the volume bar over a game: a child who cannot read from the cross and the faded fill, a child who reads before the bar goes (ADR-0064). Whether a game's picture tells the younger child which game it is, and whether the pictures pull the children away from Draw (ADR-0035). On a Minimum-tier laptop if the project has one by then. Blocks publishing any image, like P1-14 and #86. A draft plan and blank notes sheet, not yet run, is `docs/research/child-test-02.md` (2026-11-11). |

---

## 4. Phase 2 — the ladder (L2, L3)

- L2: launcher grows; dock gains the files view, which is the **creations
  gallery** (ADR-0009): everything the child made, from any app, with export
  to a Guardian-readable place (DESIGN §11); ~12-command vocabulary.
- L3: Plasma session with a KDE Kiosk profile; malcontent integration (only if
  P0-7 passed); browser present and filtered (D10).
- Level up and level down both routine from the Guardian tool.
- Expanded shell: real shell at L3, no sudo; decide how the restricted shell
  hands off to bash without a vocabulary cliff.

## 5. Phase 3 — games and polish

- Steam polish on top of P1-13: per-title launch options, cloud-save conflict
  handling, Proton version pinning where a title needs it.
- Minecraft Java as a first-class integration, not a tile.
- `kidscan` GUI for category assignment; pictures for tiles other than games
  decided (DESIGN §14 Q3; games have theirs, ADR-0035).
- Catalogue additions from the software survey (ADR-0009); revisit the
  first-party app question with child-test findings.
- Accessibility, second tranche (ADR-0008): screen reader via AT-SPI/Orca,
  dwell click, review with a specialist.

---

## 6. Parallel workstreams (start any time)

| Workstream | Where | Notes |
|---|---|---|
| **ScratchJr on Linux** | Wish list (issue #23) | Desired feature, deferred by ADR-0010. No repository, no work until the image is stable and a child test has shown whether a young child misses block coding at L1 (ADR-0010); then decide how: port, contribute a Linux patch to the community port, or adopt a package if one exists. |
| **Linux Mark Institute sublicence** | Legal | Free and routine but has lead time. Start now. |
| **Trademark reviews** | Legal | Universal Blue / Fedora / Bazzite derivative policies; Scratch Foundation branding; "Cairn" search in software classes. |
| **Website** `cairnlinux.com` | Separate repo, later | Hold until Phase 1 has something a parent can install. Family's About page has a button that opens https://cairnlinux.com/ (ADR-0040, "The About page", 2026-11-15). The maintainer asked the same day for a documentation section on the site; how to build it is Cairn-Linux/cairn-site#4. Once it exists, the button should open it: one line in `guardian/src/AboutPage.cpp`. |
| **Brand v0.2** | `docs/brand-guide/` | Iconography, motion (the rule is ADR-0028), avatars, spacing, sound policy, high-contrast and large-text variants. See the review notes in issue tracker. |
| **Guardian boundary audits** | Issues #85 and #86, then `docs/research/` | Can an older child get into a Guardian account or around their level (ADR-0020)? Twice: #85 early, against what Phase 0 built; #86 before the first public image, against the installed image, and it blocks publishing like P1-14. From ADR-0049, the audits gain four rows: what a program of a child can still do in the seconds after Log out, through `/dev/uinput` and some keyboards' raw HID nodes (its check 4); three wrong passwords keeping a Guardian out of every prompt for 10 minutes, and the words shown (check 5); a copy of the login screen drawn in a child's kiosk, which nothing tells from the real one today except holding the power button until the computer turns off and starting it again, as `docs/TRY.md` says (check 6; a copy can draw the login screen's Restart button too, ADR-0063); and a child's delay lock, which holds the power button's power-off back for up to 5 s (check 3). Before any friend gets the ISO, each in a change of its own: launched apps in a session of their own, `kernel.yama.ptrace_scope` 1, Ctrl+Alt+Del doing nothing on a text console, a shorter stop for a child's user manager, and keyboards' raw HID nodes kept from children; what is not built by then is stated in the parent docs as a known gap. Two findings filed on 2026-11-02: `uupd.rules` lets any account, a child's included, start or stop the system updater (#265, for #85; since 2026-11-11 the levels rule refuses a child first, checked in a container, and once on 2026-11-12 in the test VM, typed at level 3 and, at levels 1 and 2, started from a root shell into the child's session; the audits check it from a child's login), and the image has no fingerprint in its PAM stack, against ADR-0032 (#264; on 2026-11-20 the maintainer chose to have Family's words say password only now, and to turn the fingerprint on later in a change of its own, once a computer with a reader can check it). Found on 2026-11-04: the lock screen's fingerprint check counted a missing reader as a wrong try and locked the Guardian out (#283); ADR-0051 (proposed) gives the image its own `kde-fingerprint`, so #283 no longer blocks #264, though that later change must still decide how wrong fingers count at sudo and polkit. From ADR-0052 (proposed, #284): `sddm` reads every account's faillock record through an ACL (when each wrong try was made, and from where), and the login screen shows anyone at it, a child included, the countdown to a locked account's next try. Found on 2026-11-05 and fixed by ADR-0053 (proposed, #289): a child's `su` made another account's faillock count in the child's group, so the child could empty or fill it; the folder is now setgid, group root. The audits check that every count in `/var/lib/faillock` is in group root, and that a child cannot write any count but their own. Found on 2026-12-15 (ADR-0063, check 5): with a Guardian's Plasma session left open behind the login screen, the power button's five-second hold does nothing; behind a child's kiosk, logind's source says the same (not tried). Telling a copy of the login screen from the real one then rests on holding on until the computer's own firmware cuts the power, which has not been tried either. The fix is a change of its own; until then `docs/TRY.md` states the gap. |
| **Software catalogue survey** | Issue tracker, then DESIGN §5.2 | Find existing, maintained, kid-oriented apps for music composing, writing/story, camera and coding so the project does not build or maintain its own (ADR-0009). Criteria: actively maintained; Flatpak or Fedora package; offline; no accounts, ads or telemetry; free licence; Wayland/XWayland; age fit with mouse and keyboard; fits the Minimum tier. |

---

## 7. Risks

| Risk | Signal | Mitigation |
|---|---|---|
| C++ is new to the maintainer and most code is AI-written | Bugs that can't be read; crashes without messages | Conventions in `CLAUDE.md`; sanitizers on in Debug; tiny classes; tests from the first commit; the trust boundaries get the most tests and the plainest code. |
| malcontent doesn't work cleanly on Plasma | P0-7 | Revisit §4.5/§9.1 before Phase 2; KDE Kiosk alone may suffice for app gating. |
| A Kiosk folder Cairn adds to an L3 or L4 child's session is a hide, not a wall | ADR-0058's image run of 2026-11-09: one start-up file in an L3 child's home took Cairn's Kiosk folder out of that child's session. L4, and a list without `/etc/xdg`, were not tried | What a level must enforce should not rest on Kiosk alone (DESIGN §9.1); Kiosk is kept for what a child should not meet by accident. Decide lock by lock when Phase 2 builds the L3 Kiosk profile. |
| Kiosk escape via VT switch or forced windows | P0-4, P0-10 | logind `HandleXXX` and compositor config; labwc window rules plus foreign-toplevel detection (D3, ADR-0004); logind's `chvt` refused at L1 and L2 (ADR-0049). A program can still switch VTs through its controlling terminal until launched apps get a session of their own (ADR-0049). |
| Steam client in every child's session | P0-10 RSS on the 4 GB floor; client UI changes under us | Measured 2026-09-08: about 800 MB proportional idle signed out and 1.4 GB signed in, in the VM. The child role in a Steam Family as defence in depth (Family View is gone); the launcher's grown-up screen is the universal fallback. |
| Steam changes client behaviour under us | Phase 1 onward | Detection + graceful failure, never rely on a quiet client. |
| Steam changes the files Cairn reads and writes, which Valve does not document: its manifests, among them the tool manifests a Save copies into a child's Steam, the `librarycache` layout, which already has two forms and two names for a game's picture, and the Guardian's `libraryfolders.vdf`, which Cairn adds the family folder to once (ADR-0033, ADR-0035, ADR-0042, ADR-0046, ADR-0047) | After a Steam update, provisioning leaves games out, provisioning's notes and the Family app's Save window name new games without a picture, a game moved to the family folder does not show in the Guardian's Steam, or a child's Steam downloads a copied tool again | A game with no picture shows its name, and a launch that fails ends on the grown-up screen (ADR-0030). A moved game stays in the family folder, and the parent can add the folder in Steam's Settings › Storage (ADR-0042). A copied tool Steam does not take is expected to be fetched at the first tap, as before ADR-0046, with #206's restart and grown-up line as the floor (not tested). |
| Phase 0 exited on thin evidence | One family, one laptop above the 4 GB floor, no Terminal use seen (ADR-0031) | P1-17 tests what was not seen before an image leaves the family; P1-1 measures the floor. |
| Single maintainer | Always | Inherit upstream; keep first-party code small; document every mechanism. |
| Base image trademark constraints | Reviewed 2026-09-03, no blocker | Compliance checklist in `docs/research/base-image-policy.md`; P1-14 executes it before any image is published. |
| The pinned Bazzite base goes stale or is deleted (#320) | Bazzite's clean-up job can delete a dated image once it is 90 days old; a build on a PC without the base then stops at `FROM`. Fedora's Qt can move past the base's; a build that has to fetch Qt's headers then stops at `build_files/build-deps.sh` | Move the pin on purpose before its base is twelve weeks old (`docs/DEVELOPMENT.md`, "Moving the base"): by 2027-02-09 for the pin of 2026-12-09, Bazzite 45.20261117.1. P1-3 decides who renews it (ADR-0006, #37). |
| Atkinson Hyperlegible Mono licence | **Closed 2026-09-04** | Atkinson Hyperlegible Next and Atkinson Hyperlegible Mono are both OFL-1.1, verified against the Fedora packages on 2026-09-04 (`docs/DEVELOPMENT.md`). |

---

## 8. How work is tracked

- **GitHub milestones** per phase: Phase 0, Phase 1, Phase 2, Phase 3,
  Pre-release legal.
- **Labels**: `area:launcher`, `area:shell`, `area:session`, `area:image`,
  `area:guardian`, `area:games`, `area:brand`, `area:docs`, `area:provision`,
  `accessibility`, `decision`, `research`, `upstream`, `legal`.
- **ADRs** in `docs/decisions/` for every D-number when it closes.
- `DESIGN.md` changes go through a pull request, even from the maintainer, so
  the reasoning is recorded.

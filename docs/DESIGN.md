# Cairn Linux — Design Document

**Status:** Draft
**Last updated:** 2026-09-30
**Home:** cairnlinux.com

A Linux system for children aged roughly 5–8 that grows with them, built for
public release.

A cairn is a small stack of stones left by someone who walked the trail
first — a marker that helps whoever comes next without walking the path for
them. That is the design brief.

---

## 1. Context

### 1.1 The problem

Young children get handed either a tablet (consumption-oriented, hides the
machine entirely) or an adult desktop OS (overwhelming, breakable, full of
things they shouldn't see). There's little in between that treats a
six-year-old as someone capable of learning how a computer actually works.

Meanwhile most households have a laptop from 2013–2018 sitting unused that is
more than adequate for this purpose.

### 1.2 Goals

- A system a 5-year-old can use unsupervised without getting lost or breaking it.
- Teach the machine, not just apps: keyboard, mouse, files, sequencing,
  and eventually the command line.
- Grow with the child through age ~14 rather than being outgrown at 8.
- Work as a shared family computer, with each child at their own level.
- Run the games and software children actually want, not only educational software.
- Survive its maintainer going quiet for six months.

### 1.3 Non-goals

- Not a classroom management or fleet deployment system (see Debian Edu for that).
- Not a general-purpose distro that happens to have a kids' theme.
- Not a walled garden. The system should make itself legible, not hide itself.
- Not a replacement for adult supervision.

### 1.4 Who the user actually is

**The user is a parent or teacher, not the child.** A six-year-old does not
download ISOs, evaluate distros, or configure parental controls. Every
acquisition decision, install decision, and trust decision is made by an adult
who has never heard of this project.

This has consequences that run through the whole design:

- Installation must be boring and safe. A parent will not wipe a working laptop
  for an unsigned image from a stranger.
- Documentation is a first-class deliverable, not an afterthought.
- Anything that requires the adult to hand-edit config is a design failure.
- The pitch has to be concrete. "Another educational Linux" is not a reason to
  spend an evening on this.

### 1.5 Why previous attempts died

DoudouLinux, Qimo4Kids, LinuxKidX, and Kano OS were all reasonable projects that
are now dead or dormant. The common cause was not technical failure. It was that
each was a **fork** maintained by one or two people, so security updates,
hardware support, and package maintenance all landed on them personally until
they burned out.

Debian Edu / Skolelinux survived because it is a package set and configuration
layer on top of Debian rather than a fork.

**Design consequence:** inherit everything possible from upstream. Own only the
thin layer that makes this project distinct. This principle drives the base OS
decision in §4.

---

## 2. Principles

1. **Tools, not toys.** The child makes things. Activities and drills are
   available but are not the front door. Respect reads as capability to a kid
   faster than cartoon mascots do.

2. **The machine is legible.** The Linux underneath is invisible at Level 1, but
   the *computer* is not. Deterministic behaviour, real vocabulary, real
   consequences at an appropriate scale.

3. **Capability grows, the system doesn't change.** A child moves up levels on
   the same machine with the same visual language. No "big kid mode" that looks
   like a different product.

4. **No storefront in front of a child.** Games yes, shops no. See §8.

5. **Failure is safe and boring.** Wrong commands, broken states, and confused
   six-year-olds are normal. Every failure path leads somewhere calm.

6. **Nothing phones home.** No telemetry, no accounts, no analytics. See §9.3.

---

## 3. The capability ladder

The spine of the design. Level is a **property of a user account**, not a mode
toggle, so a shared family machine serves multiple children at different levels
simultaneously with proper file separation and per-child controls.

| Level | Age | Shell | Desktop | Games |
|---|---|---|---|---|
| L1 | 5–6 | ~5 commands over the app tree, launches apps only (ADR-0013) | Launcher only, no filesystem | Curated tiles, incl. allowlisted Steam titles |
| L2 | 7–8 | ~12 commands, sees own files | Launcher + own files | Curated tiles, incl. allowlisted Steam titles |
| L3 | 9–11 | Real shell, no sudo | Plasma, locked down | Steam, allowlisted |
| L4 | 12+ | Full bash | Stock Plasma + controls | Full |

An adult raises a child's level from the Guardian role (§3.2). Levels are not
age-gated automatically.

**Level changes are symmetric.** Dropping a child from L3 to L2 must be as
routine as raising them. A level is a fit assessment, not a rank, and lowering
one should not feel like a punishment ritual.

### 3.1 The terminal

The most distinctive part of the design, and the reason the ladder works.

The premise: a generation of children learned computing by typing `cd games`
and a filename into MS-DOS to launch a floppy. That worked, and it worked
because of four properties — not because a terminal is inherently good for
children.

1. **A reward on the other side.** The child wasn't learning DOS. They were
   getting to the game. The command was a door.
2. **A tiny memorizable vocabulary.** Perhaps five things total.
3. **Perfect determinism.** Same input, same result, every time. This is what
   builds a mental model of a machine rather than a magic box.
4. **Consequence-free failure.** "Bad command or file name." Nothing broke.

Modern bash has none of these: unbounded surface area, cryptic errors, genuine
destructive power, and no reward at the end.

**Therefore:** a purpose-built restricted shell, Footpath (ADR-0014), not
bash with a constrained `.bashrc`. Design requirements:

- Real command names (`ls`, `cd`, `open`, `cat`), not invented kid-verbs. The
  entire value is transfer to a real system later; made-up vocabulary means
  relearning.
- Large type, generous line height, high contrast.
- Aggressive autocomplete and hinting. A 5-year-old typing at one character per
  five seconds is expected and fine — that *is* the keyboard lesson.
- Errors that suggest rather than scold. Never a stack trace, never a raw errno.
- Nothing destructive reachable at L1 or L2.
- Icon-augmented output where useful (`ls` showing pictures alongside names for
  pre-readers).

Vocabulary per level is an open question (§14). What the commands see is
decided: at L1 the shell's tree is the launcher's manifest, one folder per
kind, and `open` resolves only to a manifest entry, never to a path or
`xdg-open` (ADR-0013). L2 adds the child's own files.

### 3.2 The Guardian role

Adult administration is a **role beside the ladder, not a level on top of it.**

It is deliberately *not* "L5". Three reasons:

1. An L4 teenager should not perceive themselves as one rung from
   administering the machine. Levelling up should never terminate in root.
2. Households have more than one adult. A role supports N guardians; a ladder
   rung implies one.
3. A rung invites the wrong implementation — "same session type, more
   permissions" — when what's needed is a real privilege boundary with its own
   authentication.

The Guardian role is **invisible from child sessions.** No greyed-out entry, no
locked icon, nothing to probe.

#### What Guardians own

| Area | Actions |
|---|---|
| Accounts | Create, archive, delete child accounts; set name and avatar. A child's name is the Guardian's alone: a child cannot change it at any level, and Family changes it. A child cannot change their picture through AccountsService either, though at L3 and L4 a picture from files in their own home can still show (ADR-0056). A child's language is the Guardian's too: Family sets it, at any level, and an L3 or L4 child's Plasma starts in it and hides the page that changes it, which stops an accident and not a child who writes start-up files (ADR-0058) |
| Levels | Raise or lower any child's level |
| Permissions | Per-child app allowlist, game allowlist, browser access |
| Time | Schedules and daily limits |
| System | OS updates and rollback (§10), Wi-Fi, printers |
| Games | Run the scanner, choose each child's own games from the Guardian's own Steam (ADR-0041, ADR-0042), get a missing game picture from Steam's store, only on a Guardian's yes or press (ADR-0060, proposed), update a child's Steam while they are logged out (§8.3; ADR-0048, proposed), open a child's own Steam to sign it in or answer it (ADR-0032, proposed), assign categories, manage tiles (§8.7) |
| Data | Reset a child account; export creations (§11) |
| Notices | See in Family each time wrong passwords were typed on the computer in the last 30 days, for every account, where, from whose login, and whether that locked the account, read from the journal and kept nowhere else (ADR-0054) |
| About | See in Family what Cairn Linux is, which version the computer runs when the image says, that it is not Bazzite's, Universal Blue's, Red Hat's or Fedora's, and where its licences are (ADR-0040, ADR-0038) |

#### Two access paths

**Full administration — separate login.** Requires the Guardian account
password. This is where account creation, level changes, updates, rollback, and
data export live. Its tool is Cairn's own app, "Family" in the Guardian's
menu, not pages added to System Settings (ADR-0040). System Settings lists
"Family" too, in place of Plasma's Users page, which Cairn hides; a
Guardian changes their own password and picture in Family (ADR-0043),
and a child's name on its Children page (ADR-0056).
Fixing what a child's Steam waits for, such as a sign-in Steam turned
down, is done there too, once the child has logged out (ADR-0032,
proposed; ADR-0049). Cairn does not ask for a Guardian's password
inside a child's session, and a way to step in there is not chosen yet
(#88).

**Quick actions — PIN-gated overlay inside a child session.** Because the common
case is a parent standing at the child's shoulder wanting to grant fifteen more
minutes or unlock one app. Logging the child out and back in for that is enough
friction that parents will simply disable the controls instead.

**Assume the PIN is compromised.** Children watch hands; an eleven-year-old will
have it within a week. The design constraint follows directly: the overlay
exposes a small, fixed, allowlisted set of actions and is **not a door to the
full admin surface.** A leaked PIN should cost fifteen extra minutes of
screen time, not the machine.

Candidate quick actions: extend time, unlock a specific app for this session.
Nothing that changes persistent configuration. Logging out is not among
them: ending a turn is the child's own, from the launcher (ADR-0021).

#### No remote management (deliberate)

Parents are accustomed to approving requests from a phone — Steam Families works
this way. Doing the same here would require a network service and accounts,
which §9.3 explicitly rules out.

**We accept the limitation.** All administration is local, at the machine. This
is a real disadvantage versus commercial parental control products and should be
stated plainly in user-facing documentation rather than discovered.

---

## 4. Architecture

### 4.1 Base OS: bootc (decided)

The system is built as an OCI container image and booted natively via `bootc`,
following the Universal Blue `image-template` pattern: a `Containerfile`, a
GitHub Actions workflow that builds and signs the image, and
`bootc-image-builder` to produce installable ISOs. The base is **Bazzite**
(KDE variant), a Universal Blue image derived from Fedora Linux, chosen in
ADR-0006 after a licence and trademark review; one Intel/AMD image in v1.

**Why, over Debian + live-build:**

- **Sustainability.** CI is a container build, not bespoke ISO tooling. The base
  image keeps receiving updates whether or not this project is actively
  maintained that month. This addresses §1.5 more directly than anything else.
- **Immutability.** `/usr` is read-only. A child, a bad install, or a confused
  parent cannot damage the OS in place.
- **Atomic updates and free rollback.** See §4.6.
- **Reproducibility.** The image is the same everywhere. Bug reports become
  tractable.

**Costs accepted:**

- Fedora-based, so a faster release cadence and less familiar territory than
  Debian for a Debian-experienced maintainer.
- Package layering is more constrained than `apt install`. Most software must
  come via Flatpak (§4.2), which is fine and arguably better here.
- Smaller precedent for this specific use case.
- One more image to keep: the installer. Cairn builds it itself, on Fedora's
  bootc image, so that it shows Cairn's art in place of the Fedora art the
  installer from `bootc-image-builder` shows, and can still start on a
  computer with Secure Boot on (ADR-0050, proposed).

**Rejected: Ubuntu.** Snap packaging is the disqualifier. Firefox and
increasingly Steam ship as snaps, and snap first-launch latency on 2015-era
hardware means a child taps an icon and stares at nothing for many seconds. That
reads as "broken" to both the child and the parent watching. Secondary reasons:
stricter and more actively enforced trademark policy for derivatives, and
Ubuntu Pro upsell messaging in MOTD, which is advertising on a child's machine.

**Rejected: Debian + live-build.** A perfectly defensible conservative choice
and the fallback if bootc proves unworkable. Loses on structural durability:
snapshot-based rollback via Timeshift/btrfs is something you configure and
maintain, versus something that is structurally true.

### 4.2 Application delivery: Flatpak

- Sandboxing by default.
- The integration point for `malcontent` parental controls (§9.1).
- Current application versions rather than whatever the base froze.
- Fits the immutable base cleanly; avoids package layering.

RPM layering is reserved for things that genuinely must be in the image:
the launcher, the shell, session plumbing, ScummVM.
Until Cairn's own parts are RPMs (ROADMAP P1-2), the image compiles them in
a build stage and copies the tree `cmake --install` makes, with each file
where its RPM would put it (ADR-0038).

### 4.3 Sessions and accounts

**Accounts, not modes.** Each child has a real user account. The level is a
property of that account and determines which session type launches at login.

- Login screen: "Who's playing today?" and a large tile for everyone in the
  family, children first, then Guardians (ADR-0020). A tile is a circle in a
  brand colour with the first letter of the name; pictures a child chooses
  are for later. No password for L1/L2 accounts.
- Guardian accounts (§3.2) are standard administrative accounts, password
  protected. Their tile asks for the password on the same screen, because
  the family computer has to be as easy for a parent as for a child. A few
  wrong passwords lock the account for a while, and a security key can be
  added as a second step (ADR-0020).
- File separation, per-child parental controls, and per-child app allowlists all
  fall out of standard Linux multi-user for free.

The level is a supplementary group (ADR-0011), and one session entry
dispatches on it (ADR-0012).
The login screen is SDDM with a Cairn theme (ADR-0016, ADR-0020); the
passwordless rule for L1 and L2 lives only in the greeter's PAM service.
The login screen says when an account is locked and how long is left
(ADR-0052).
Everything that reads the groups uses one order (ADR-0023): an
administrator (`cairn-guardian` or `wheel`) first, whatever else the
account is in, then L1 and L2, then L3 and L4. An account Cairn did not
make keeps what the machine gave it until the Guardian tool gives it a
role.

### 4.3.1 First boot

The first thing a parent sees after installation, and therefore the project's
first impression. A wizard that:

1. Creates the first Guardian account and its password.
2. Sets the quick-actions PIN (§3.2), with a plain warning that children will
   learn it and that it intentionally unlocks very little.
3. Offers to create the first child account: name, avatar, level. Only the
   Guardian account is required; a child can be added here or later from
   the Guardian tool (ADR-0020). Offers a security key for the Guardian as
   an option, with a plain note that a watched password is the weak point.
4. Proposes a starter set of apps from the curated list (§5.2, ADR-0015),
   Tux Paint pre-ticked, and installs what is left ticked. Needs a network
   and says so plainly; skipping it is allowed and leaves the tiles empty.
5. Offers to scan for installed games (§8.7) if any are present.
6. Explains where creations are stored and how to get them out (§11).

Nothing here may require editing a config file. If a step can't be done in the
wizard, it isn't ready to ship.

One step comes before the wizard and cannot move into it. On a computer started
with EFI, the boot loader's blue screen asks the grown-up, once, to enroll
Universal Blue's Secure Boot key, with the password the install notes give. It
is in English only and reads a US keyboard, so the notes show each screen
(ADR-0050, proposed).

A mode toggle within a single account was rejected: no file separation, controls
can't differ per child, and any child can flip any other child's mode.

### 4.4 Display stack

**Wayland, with XWayland for games.**

The deciding factor is focus stealing. Under Wayland a rogue window cannot grab
focus or escape the kiosk surface, which matters when the entire L1/L2 design
premise is that the child cannot get out of the launcher.

### 4.5 Sessions per level

| Level | Session |
|---|---|
| L1–L2 | Kiosk compositor running the launcher fullscreen: `labwc` in kiosk configuration, because §8.3 needs window rules and foreign-toplevel notifications that a single-app compositor such as `cage` lacks (ADR-0004, decided by ADR-0017) |
| L3–L4 | KDE Plasma |

Every first-party surface (launcher, greeter, shell, Guardian tool) is C++20
with Qt 6 and QML (ADR-0002).

**L1/L2 use no desktop environment at all.** There is no panel, no window
management, no application menu — those are precisely what's being removed.
Installing a DE and then disabling it for months would be the wrong path.

**Plasma for L3/L4** primarily for the KDE Kiosk framework, which provides
first-class infrastructure for locking down and hiding desktop features via
immutable configuration keys. Nothing in GNOME or Xfce matches it for "this
desktop is real but constrained," which is exactly what L3 needs. Secondary
benefit: Qt/QML alignment with GCompris.

The two session types share a visual identity (§6) but not a desktop.

**Leaving a program (L1/L2).** Every app hides its quit somewhere
different, so the kiosk gives the child one key for all of them: Super+Q
asks the app in front to close, as a titlebar's close button would. An app
that asks about unsaved work still asks; Tux Paint asks once whether to
quit, with a tick and a cross, then saves the picture without asking.
Inside the launcher the same key is one step back and never ends the
session (ADR-0019). A game can also freeze, and a frozen app
cannot answer, so a grown-up has one key combination that ends whatever the
child launched and returns the tiles; it never appears to the child as a
button to find (ADR-0018). Every program a child starts runs in a systemd
scope of its own, so that key ends a native game and whatever it started as
surely as a Flatpak app (ADR-0025). It ends only what was running when the
keys were pressed, so a tile the child taps the moment the tiles come back
starts as usual (ADR-0055). The power button is a tap to ignore and a hold
to power off in order; a child cannot switch the machine off by brushing
it, and a grown-up never has to pull the plug.

**Leaving the computer (L1/L2).** A Log out button sits above the tiles.
It asks once, with the focus on Back, then ends everything the child
started and returns to the login screen for the next person (ADR-0021).

### 4.6 What rolls back and what doesn't

An important distinction that the "immutable OS" framing tends to obscure:

| Swappable | Persistent |
|---|---|
| `/usr` — read-only, shipped in the image | `/home` — drawings, settings, saves |
| Multiple deployments on disk; bootloader picks | `/var` — Flatpak data, game installs |

`bootc rollback` plus a reboot restores the previous OS exactly. It does
**nothing** to a child's mangled settings or lost files. OS reset and child-account
reset are two separate problems; bootc solves only the first. See §11.

---

## 5. Software catalog

### 5.1 The make/practice split

The front door is **instruments**, not exercises. This is the Papert
constructionist lineage — "objects to think with" — and it's the main thing
distinguishing this from previous kids' distros, which were largely activity
collections with a themed wallpaper.

**Front page (make):** draw, music, build (block coding), write/story, camera,
terminal.

**Practice:** GCompris and the Tux suite. Excellent software, genuinely
useful, but not the identity of the system, and not bundled: a Guardian
adds them from the curated list like anything else (ADR-0015), and they sit
in the same flat grid, told apart by colour.

### 5.2 Bundled applications

| Application | Role | Notes |
|---|---|---|
| GCompris (Qt variant) | Practice activities, ages 2–10 | Actively maintained; v26 has ~197 activities. The GTK-era `gcompris` package is unmaintained — avoid. |
| Tux Paint | Drawing | Proven, dated-looking |
| TuxMath, Tux Typing | Practice | |
| ScummVM | Game engine | See §8 |
| ScratchJr | Block coding, ages 5–7 | **Problem — see below** |
| Scratch 3 | Block coding, ages 8+ | Offline builds are unofficial on Linux |
| First-party launcher + shell | Identity | §6, §3.1 |

This table is the seed of the **curated list** (ADR-0015): apps a Guardian
can add to a child's tiles from the Guardian tool, none of them bundled in
the image and none of them maintained by this project. A survey of existing,
maintained kid-oriented software for music composing, writing, camera and
coding fills it (ADR-0009).

**The ScratchJr problem.** ScratchJr is the canonical block-coding tool for
exactly this age range and it effectively does not exist on Linux. There is no
official Linux build; the community Electron port targets Mac and Windows with
Linux explicitly not implemented, and the AUR package builds from that repo with
an external patch.

It stays a **desired feature**, not a workstream (ADR-0010). How to provide it
— port it, contribute a Linux patch upstream, or adopt a package if one
appears — is decided after Phase 0, once the distribution is solid and the
child test has shown whether a young child misses block coding at L1. Until
then the "Build" tile is filled from software that already exists: GCompris's
programming activities at L1, with Scratch 3 and KTurtle as candidates from L2.

---

## 6. Interface and visual design

### 6.1 The launcher

The launcher **is the product.** Everything else is packaging.

- Fullscreen grid of large tiles. No window management, no taskbar, no
  filesystem, nothing to get lost in.
- No reading required beyond app names, which are paired with distinct icons.
- Flat at L1: no folders, no sub-menus. When there are more tiles than fit,
  the grid scrolls, by wheel, by two fingers on a touchpad and by arrow
  keys, whole rows at a time, with the next row showing at the edge
  (ADR-0015). The Guardian chooses what appears, including approved Steam
  titles. L2 adds a small dock with a files view.
- Log out above the tiles, always in view (ADR-0021).
- The battery on the same bar, when the computer has one: a drawn battery
  whose fill shows how full it is, a plug while it is on the charger, and
  one sentence when UPower says it is low. Nothing shows over a running
  game yet (ADR-0034).
- A pressed tile answers at once: until the app's window has stayed up for
  a few seconds, the Cairn mark builds itself stone by stone over one
  sentence, "Putt-Putt Joins the Circus is starting." (ADR-0028).
- Colour groups by *kind* (make / practice / games / machine), not one colour
  per app. Games are Paper cards with a hairline edge (ADR-0024).
- A game's tile shows the game's own picture inside its Paper card, in place
  of its title, so a child who cannot read can find it. The picture is the
  header art the Guardian's Steam already keeps, copied on the computer; a
  game with no picture shows its name as a quiet card.
  ADR-0024 kept the games quiet so that making stays the loudest thing in
  the grid; the pictures make the games louder than making, which the next
  child test checks (ADR-0035, proposed).
  The tile finds the picture by the game's Steam app id, so a picture
  copied later reaches every child who has the game.
  A game a child still has keeps its picture when the shared folder no
  longer has it.
  The Guardian's Family app names each game without a picture and says how
  to add one (ADR-0047).
  A missing picture can also come from Steam's store, but only when a
  Guardian asks for it in Family. A yes also covers each later Save and
  Look for new games (the maintainer's answer of 2026-12-07). Family
  shows what is sent and to whom before the yes, and before each press
  while the answer is not yes. The store
  only fills a gap: the Guardian's own Steam's picture comes first, and the
  launcher still reads only files on the computer (ADR-0060, proposed).

### 6.2 Visual direction

The brief is "creative workspace," not "toy." Concretely:

- **Restrained palette.** Four or five colours on a neutral ground. Not primary
  colours, not rainbow.
- **Flat.** No bevels, gloss, gradients, or skeuomorphism.
- **Generous whitespace.** Large touch/click targets with real space around them.
- **Typography:** Atkinson Hyperlegible Next (the name the Fedora package
  ships), with Atkinson Hyperlegible Mono for the terminal, both OFL-1.1 and
  defined in `brand/tokens.json`.
  The typeface disambiguates letterforms like I/l/1 and O/0, which matters
  disproportionately for early readers.
- **No** sound effects on every interaction, sticker rewards, gamification
  streaks, or mascot characters.
- **Motion only says something true** (ADR-0028): tiles sliding into view,
  a tile starting. Never to decorate, distract, reward, or hold a child's
  attention. Slow and small, nothing flashes, every duration a token.

### 6.3 The consistency limit (accepted)

You can control the frame completely: login screen, launcher, dock, terminal,
transitions, and first-party apps. You **cannot** make GCompris and Tux Paint
match it. Retheming ~197 GCompris activities is not realistic, and Tux Paint
looks its age.

Every project in this space has hit this wall. The workable answer is:

1. Make the frame consistent enough that app windows read as *contents* rather
   than as parts of the system.
2. Let the frame carry the identity, including the terminal and the
   creations gallery in the launcher's files view. **No first-party make-app
   in v1** (ADR-0009): prefer existing, maintained, kid-oriented software
   found by the catalogue survey, and revisit after Phase 2 with the child
   test in hand. If a gap is confirmed, a picture-book maker is the leading
   candidate, then music.

Do not attempt to reskin third-party applications.

---

## 7. Hardware

**x86_64 only.** ARM and Raspberry Pi are explicitly out of scope for v1:
Raspberry Pi OS already serves that niche well, and a second architecture roughly
doubles build, test, and support surface. Steam and Proton are x86 regardless.

**Two documented tiers**, presented the way the back of a PC game box did
it — Minimum and Recommended — because that is a format parents already know
how to read. The games decision (§8) is what separates them. Decided in
ADR-0003; the previous 2 GB minimum contradicted the 2013–2018 target above.

| | Minimum | Recommended |
|---|---|---|
| Laptop age | About 2013 or newer | About 2015 or newer |
| Processor | 64-bit Intel or AMD | Same |
| Memory | 4 GB | 8 GB |
| Graphics | Intel HD 4000 or newer integrated | Discrete, or modern integrated (Iris, Vega) |
| Storage | 64 GB | 128 GB |
| Firmware | UEFI | UEFI |
| Runs | Launcher, shell, educational stack, ScummVM titles, Plasma at L3/L4 | Everything above, plus Steam/Proton titles and Minecraft Java |

Nvidia graphics are unsupported in v1 (ADR-0006), so "Discrete" in the
Recommended column means AMD or Intel.

State this plainly in the documentation, in this form, everywhere it appears.
Below Minimum the honest answer is "not this machine". A parent installing on
a 2009 netbook and concluding the system is broken is a worse outcome than a
parent who reads the table and buys nothing. BIOS-only machines are not
supported in v1.

---

## 8. Games

### 8.1 Why this matters

Children are pragmatic. If their friends play something and this system doesn't
run it, it becomes the boring computer. Bundled educational software alone has
never been enough to drive adoption for any project in this space.

### 8.2 Games ScummVM can run: no Steam client required

The Humongous Entertainment catalogue (Putt-Putt, Freddi Fish, Pajama Sam, Spy
Fox — 35 games in the Complete Pack) are SCUMM engine titles, and the Steam
releases are ScummVM builds. Several shipped as native Linux releases in 2014.
ScummVM's Mohawk engine also knows many Living Books titles.

Therefore: no Proton, and no Steam on the child's side for these. A parent
installs a game once, from their own Steam in their own login, and picks it for
a child (ADR-0041, ADR-0042). When the family's games list is made, the image's
ScummVM looks at each game's files, as a throwaway user. A game ScummVM
recognises and starts without asking anything becomes a tile that starts
native ScummVM directly with the game's ID, reading the game from the family
folder. Two more things must hold: ScummVM finds exactly one game at the top of
the game's folder, and the game's ID and folder name pass Cairn's rules. The
image's ScummVM asks nothing before a SCUMM game. A Living Books game is taken
to start without asking only once its Steam edition has been seen starting
cleanly. The few SCUMM games with network play stay on Steam, and so does a
game in whose folder ScummVM finds more than one, such as a demo beside the
game (ADR-0059, proposed, has every condition).
The child taps Freddi Fish and Freddi Fish starts. Every other game starts
through the child's own Steam (§8.3). A child whose games all start in ScummVM
never starts Steam. A game that has started in ScummVM stays there: it never
goes back to Steam because one look at its files failed, except in one case
after a rollback (ADR-0059, proposed).

The games file keeps each such game's Steam command, so an older image after a
rollback still shows its tile. It also gives the game's ScummVM ID and folder
name. The launcher builds the ScummVM command itself from those two, which it
checks; the games file never names a program. Cairn writes ScummVM's settings
for each start, so nothing a child changes in ScummVM's own windows lasts. When
ScummVM leaves the game for its own windows, through its menu's Return to
Launcher or after an error, the launcher ends it. An error box that comes while
the game runs stays until the child presses it (ADR-0059, proposed).

A ScummVM game's progress is kept in the child's home, one folder per game,
and not in Steam Cloud. Progress a child made in their own Steam copy is copied
there the first time the game starts this way. Cairn never changes the Steam
copy, and only a reset of the child's account (§11) deletes it. After an image
update the children's lists catch up by themselves, with nothing for a parent
to press (ADR-0059, proposed).

These games are an unusually good fit for ages 5–8: point-and-click problem
solving, fully voice-acted, no reading required.

### 8.3 Steam and Proton: available, but never visible

Steam titles are supported at all levels, including L1 and L2, because
exploration games matter for adoption and because the library a family already
owns is the point of §8.6. This is a **v1 requirement** (ADR-0004), not a
stretch goal. But the **client UI** is never what a child touches.

Mechanism:
- Steam starts with `-silent` at session login, without a window, for a child
  who has a Steam tile. A ScummVM game's tile is not a Steam tile (§8.2). The
  client costs about a gigabyte of memory, so a child without one never starts
  it (ADR-0027). There is no tray in the L1/L2 kiosk, so the compositor keeps
  the client's windows off the screen (mitigation 3 below).
- Each Steam game is a tile running `steam -applaunch <appid>`. That command
  returns at once while the game loads, so the launcher tracks the game by
  its **window**, not the process: it is "running" while the game's window
  is up and returns to the tiles when the window closes (issue #42). A game
  whose window came and went while the starting screen is up brings the
  tiles back as soon as Steam's own log says its process ended (ADR-0057).
  While Steam is still starting after login, or its `reaper` for the game
  is running, the launcher keeps waiting for that window past its usual 15 s,
  up to two minutes (ADR-0029). While Steam's own log says it is getting the
  game ready, downloading an update or running its install script, the wait
  runs up to ten minutes and the starting screen says "Getting it ready.
  This can take a few minutes." (ADR-0036). Steam starting, or installing an
  update of its own client, counts as getting the game ready too, by Steam's
  update log; a tap the client lost when it restarted after its update is
  sent again, once (ADR-0037). While Steam updates itself, at login or
  later, its updater's windows are neither the game's nor windows on their
  own: the launcher asks the compositor to hide them, so the child sees the
  tiles or the starting screen, never Steam's Cancel button (ADR-0037,
  #183). A Steam that cannot sign in is not getting
  the game ready: when its sign-in was turned down the wait ends at the
  next grace, and when it cannot reach its servers after a minute
  (ADR-0036, #182). A new child's first Linux game can stop part-way:
  Steam takes the game off its download schedule while its launch still
  says it is downloading, and nothing more happens. A minute later the
  launcher starts the child's Steam again, once per tap, and sends the tap
  again, while the child still sees "Getting it ready" (ADR-0036, #206).
  A game that has put nothing on the screen when the
  wait ends, such as one Steam holds behind a dialog the kiosk hides, ends
  on the grown-up screen, and its window still takes over if it comes late
  (ADR-0030). If starting Steam again does not bring the game, the
  grown-up screen adds one line: "Log out and back in, then try it again."
  (ADR-0045). It adds the same line for a later tap on a game Steam holds
  behind the question it asked about the game's cloud saves while
  offline, once Steam has signed in again: Steam keeps that question
  until the child logs out (ADR-0045, #211). When Steam's sign-in was
  turned down, the grown-up screen says "Log out, then a grown-up can fix
  it from their own login.", and a Guardian signs the child's Steam in
  again from their own login (ADR-0032, proposed; ADR-0049).
- A child's Steam gets Steam's own tools, the Steam Linux Runtimes and
  Proton, from the parent's Steam: a Guardian's Save copies them into the
  child's own library with the child's new games, by reflink, so a first
  tap does not wait for them to download (ADR-0046, proposed). Each
  child's Steam still updates its own copies, and a tool Cairn has no
  copy of, or a build newer than Cairn's copy, still downloads when a
  game first needs it.
- A Guardian can update a child's own Steam while the child is logged
  out, one child at a time, from a button on the Family app's Games
  page. After a warning that it can take a while, the child's Steam runs
  as the child, out of sight, while a card shows what Steam is doing. It
  starts only on mains power, has Stop and a 90-minute limit, and the
  child cannot log in meanwhile. The card ends by saying plainly what
  Steam left for later, since Steam may hold back updates for games and
  tools a child has not played lately (ADR-0048, proposed).
- Proton work happens in the background; the game comes up fullscreen.

**Known failure modes.** Steam forces its window open for client updates, game
updates, login expiry, Steam Guard prompts, and cloud save conflicts. Mitigations:

1. The account signed in on the child's machine holds the child role in a
   Steam Family (§8.4), so that even when the window surfaces, the store,
   community and friends are restricted by Valve, not by us. Defence in
   depth. (The client's older Family View PIN no longer exists; the P0-10
   spike found Settings › Family offers Steam Families only.)
2. The launcher watches for failed or slow launches and shows a plain
   "something needs a grown-up" screen rather than leaving the child staring at
   whatever Steam decided to display. **Graceful failure matters more at this age
   than at any other.** When the launcher knows what will help, the screen
   adds one short line saying it, never a reason (ADR-0045).
3. The kiosk compositor enforces containment. Window rules keep Steam's own
   windows (main client, login, update progress, Steam Guard) minimised or off
   the screen. The compositor's foreign-toplevel protocol tells the launcher
   when one has appeared, but a hidden one never counts (ADR-0026). Window
   rules and that protocol are why L1/L2 use `labwc` rather than a single-app
   kiosk compositor (§4.5, ADR-0017), and both were proven in Phase 0 against
   a signed-out and a signed-in client (`docs/research/steam-containment.md`).
   A launch held behind one of Steam's windows ends on the grown-up screen
   (mitigation 2, ADR-0030). No Steam window is shown in a child's session,
   even for a grown-up (ADR-0049).

Combined with a child Steam account in a Steam Family with an explicit game
allowlist, the exposed surface is small. A game that starts in ScummVM (§8.2)
never passes through Steam, so Steam's allowlist does not cover it; Cairn's own
list for each child is its gate (ADR-0041; ADR-0059, proposed).

### 8.4 Steam Families

Steam Families replaced the older Family Library Sharing and Family View. Up to
six members share a pooled library, each with their own saves and achievements.
Adults can allowlist which games a child sees and can launch, set playtime
schedules, restrict store/community/friends access, and approve purchase
requests.

None of this reaches a game that starts in ScummVM (§8.2). Steam never sees it
start, so its allowlist and playtime schedules do not apply. Cairn's list for
each child is the only gate, and Cairn has no playtime limit of its own yet
(ADR-0059, proposed).

Caveats to document: developers can opt titles out of Family Sharing at any
time, and two people cannot play the same title simultaneously unless the family
owns multiple copies.

### 8.5 Minecraft Java

Not on Steam; a separate integration. Java Edition has an official native Linux
launcher, no Proton involved. Bedrock has no official Linux build — Java is the
right target regardless.

Worth treating as a **first-class integration rather than one more tile**,
because it is the best available expression of the ladder in §3: play → command
blocks → resource packs → datapacks → mods → actual Java. A child can enter at
six and still be climbing at fourteen on the same install.

Requires a Microsoft account per player; document as a family setup step.

### 8.6 Bring your own library

The project ships the **plumbing**, never the games. ScummVM, launcher
integration, the detection tool, and tile generation all distribute freely. Game
data belongs to whoever bought it.

Position this as a feature: *turn the point-and-click games you already own into
a child's home screen.* That is a far more concrete pitch to a parent than
another list of bundled edutainment.

### 8.7 Tooling

A scanner (`kidscan`) exists in prototype: finds Steam roots including the
Flatpak path, parses `libraryfolders.vdf` for secondary drives, reads every
`appmanifest_*.acf`, runs `scummvm --detect` per install directory, and emits a
launcher-agnostic JSON manifest plus optional `.desktop` files. Titles ScummVM
recognises get native launch commands; everything else routes through Steam.
In Cairn's own run, a title that meets the conditions of §8.2 keeps its Steam
command and gains its ScummVM ID and folder name (ADR-0059, proposed).
Every title is a `games` tile unless a Guardian says otherwise (ADR-0024).
The launcher takes from kidscan's output only a title, an app id and, for a
ScummVM game, its ID and folder name, which it checks, and builds every command
itself (ADR-0033; ADR-0059, proposed).
Filters out Proton, Steam Linux Runtimes, and Steamworks Redistributables so
they don't appear as games.
On the image the Guardian tool's Games page runs it as root over the family's
shared Steam folder for the children's tiles (ADR-0033). ADR-0042 (proposed)
has the page also run it as the Guardian over their own Steam, with
`--no-scummvm`, so a game the parent installed anywhere can be picked, and has
Save move a picked game into the shared folder before copying it to each
child. ADR-0059 (proposed) makes the run over the shared folder a throwaway
user's, with no network and no home, so ScummVM's detection never runs as
root, and has Save copy only the games that start through Steam.

Not yet built: a GUI for category assignment (a parent should never edit
appids), pictures for tiles other than games (§14; games have theirs,
ADR-0035, proposed), the launch-timeout handling described in §8.3, and the
ScummVM path of §8.2 (ADR-0059, proposed).

---

## 9. Safety, privacy, and parental controls

### 9.1 Two complementary control layers

- **`malcontent`** — app-level control. Which applications can run, OARS age
  ratings, installation permissions. Originated at Endless; integrates with
  Flatpak. A D-Bus service and library rather than a GNOME-only component.
- **KDE Kiosk** — desktop-level control. Which UI elements exist at all, via
  immutable configuration keys. A Kiosk folder Cairn adds to a child's
  session is a hide, not a wall: one start-up file in an L3 child's home
  took it out of that child's session, and whether the locks in `/etc/xdg`
  can be dropped the same way was not tried (ADR-0058). What a level must
  enforce should not rest on Kiosk alone.

These solve different problems and the design wants both. **Verify early that
malcontent works cleanly on Plasma** — if it doesn't, the L3/L4 desktop choice
may need revisiting.

### 9.2 Content filtering

DNS-level filtering as a baseline. Browser access is absent at L1, curated at
L2–L3. Details TBD.

### 9.3 No telemetry, no accounts

The system collects nothing and requires no account to function. This is:

- The correct default for software used by children.
- A legitimate selling point to parents.
- The simplest way to sidestep COPPA (US) and GDPR children's-data obligations
  (EU) entirely, rather than trying to comply with them.

Exception: Steam and Minecraft require their own accounts. These are the
family's relationship with those vendors, not this project's, and should be
documented as such.

Cairn's own programs open no internet connection by themselves. The Steam
the launcher starts at the login of a child with a Steam game is the
family's, the exception above. Under ADR-0060 (proposed), the one Cairn
program that opens a connection itself is the step that gets missing game
pictures from Steam's store, and it runs only on a Guardian's press in
Family. Family shows what is sent and to whom before a Guardian's yes, and
before each press while the answer is not yes. Valve, and the companies
that deliver Steam's store over the internet, then see the computer's
internet address, the time, its country setting and which shared games
need a picture. No account, no one's name and nothing about a child is
sent, and nothing in a child's session can start a request. Family's About
page also hands two web addresses to the grown-up's own browser when its
buttons are pressed, and provisioning a computer by hand installs packages
from the internet. `docs/research/network-activity.md` is the inventory of
what the image contacts.

---

## 10. Build and release

- `Containerfile` + GitHub Actions, following the Universal Blue image-template
  pattern.
- Images signed with cosign; published to a container registry.
- ISOs made by `image-builder`, which `bootc-image-builder` is now a build of,
  from an installer image Cairn builds on Fedora's bootc image, with Cairn's
  art; lorax's `mkksiso` then adds a kickstart that queues Universal Blue's
  Secure Boot key (ADR-0050, proposed).
- Update cadence inherited from the base image. `bootc upgrade` on a schedule,
  applied at reboot.
- **Rollback is a documented, supported, one-command parent operation**, not an
  advanced recovery procedure.

---

## 11. User data and reset

Two separate reset problems (see §4.6):

**OS reset** — solved by bootc. `bootc rollback`, reboot.

**Child account reset** — must be built. Design:

- Everything in a child's home is **disposable except one creations directory**
  and the progress of the games that start in ScummVM, which Steam Cloud does
  not keep (§8.2; ADR-0059, proposed). A reset keeps both.
- Reset wipes the rest and re-copies from a skeleton.
- Creations sync automatically to a parent-accessible location.

This makes resetting a stuck six-year-old's account safe and boring. Without it,
reset means losing their work and no parent will ever dare do it.

**A child's drawings are the emotional payload of this system.** "I couldn't get
my kid's pictures off it" would sink the project regardless of technical merit.
Getting creations out must be trivial and obvious.

---

## 12. Legal

### 12.1 Name

"Cairn Linux", at cairnlinux.com. Due diligence completed 2026-09-03:

- **No existing Linux distribution** uses the name. This is the collision that
  would have mattered and it is clear.
- Known unrelated uses: Cairn.info (Francophone academic publishing, since
  2005), CairnOpen (CEA-Liten energy simulation), a survival-climbing game by
  The Game Bakers, and several AI developer tools. Different categories; no
  category overlap with an operating system.
- **Accepted cost — search.** Because the climbing game runs on Linux via
  Proton, the exact phrase "Cairn Linux" currently returns Proton compatibility
  pages and gameplay videos. Expect to share the search term for a while.
  Games fade from results faster than distributions do.
- **Accepted cost — Cairo.** `cairo` is a foundational Linux graphics library
  and sits one letter away. End users never encounter it; developers can cope.
  A small ongoing tax, judged worth paying.
- `cairnlinux.org` is registered by a third party. `.com` chosen instead, which
  is also the better fit for a parent audience (Ubuntu, Linux Mint, Zorin, and
  EndeavourOS all use `.com`).

### 12.2 Pre-release tasks

- **Linux Mark Institute sublicense.** "Linux" is a registered trademark held by
  Linus Torvalds and administered by the LMI under the Linux Foundation. Using
  it in a product name requires a sublicense. These are granted free and the
  process is routine, but it is paperwork with a lead time — start early, not at
  release.
- **Universal Blue / Fedora trademark policy** for derivative images — review
  before publishing.
- **Scratch Foundation branding guidelines** — review before using the name or
  marks anywhere in UI or documentation.
- **Trademark search** on "Cairn" in software classes for the target
  jurisdiction. Cairn.info is the nearest adjacent-sector holder.

### 12.3 Licensing

- **ScummVM is GPLv2**; the Steam releases note this explicitly. Redistribution
  of the engine is fine; game data is not ours to ship (§8.6).
- **Project licence** — Apache-2.0 for code, CC BY-SA 4.0 for documentation
  and brand assets, with the name and mark as project trademarks (ADR-0005).

---

## 13. Roadmap

### Phase 0 — validate the experience (no ISO)

Build the launcher shell and a provisioning script that turns a stock install
into this system.
Run the Steam containment spike (P0-10) and the malcontent-on-Plasma check
(P0-7).
Put it on a real machine in front of a real 5–8 year-old and watch.
Iterate on the design before investing in build tooling.

*The point: avoid months of image plumbing on a design that hasn't been tested
with a child.*

### Phase 1 — MVP image

L1 only. Launcher, restricted shell, the curated list with Flatpak install
from the Guardian tool (ADR-0015), ScummVM integration, Steam integration
with the silent client and containment (§8.3, ADR-0004). Guardian role with
account creation and level management (§3.2), first-boot wizard (§4.3.1),
quick-actions overlay. Signed image, CI, ISO. High-contrast and large-text
modes (P1-15, ADR-0008).

*Note: the Guardian surface is not deferrable to a later phase. Without it there
is no way to create a child account, so there is no product.*

### Phase 2 — the ladder

L2 and L3. Plasma session, malcontent + Kiosk integration, files view, expanded
shell vocabulary.

### Phase 3 — games and polish

Minecraft Java integration, `kidscan` GUI, icon system. (Steam integration
moved to Phase 1 by ADR-0004.)
Accessibility second tranche: screen reader, dwell click and specialist
review (ADR-0008).
Revisit the first-party app question with survey results and child-test
findings (ADR-0009).

### Ongoing / parallel

The software catalogue survey (§5.2, ADR-0009). ScratchJr is a desired
feature whose implementation is decided after Phase 0 (ADR-0010), not a
parallel workstream.

---

## 14. Open questions

| # | Question | Notes |
|---|---|---|
| 1 | Launcher implementation | **Decided (ADR-0002):** C++20 with Qt 6 and QML for every first-party surface. |
| 2 | L1/L2 command vocabulary | Which ~5 and ~12 commands, exactly. Needs testing with an actual child. |
| 3 | Icon art source | **Partly decided (ADR-0035, proposed):** a game's tile shows the header art the Guardian's Steam keeps under `appcache/librarycache`, copied on the computer, inside Cairn's own Paper card. A picture the Guardian's Steam does not have can come from Steam's store, only after a Guardian says yes in Family or presses the Games page's button for it (ADR-0060, proposed). That brings some of the store's visual language onto the home screen; the next child test (ROADMAP P1-17) checks whether it pulls the children away from making. Still open for every other tile: the app's own icon, a picture a parent chooses, or a first-party icon set (brand v0.2)? |
| 4 | Offline-first? | **Decided (ADR-0007):** offline-capable, not offline-first. Everything a child does works without a network; updates and the Steam/Minecraft integrations need one and fail calmly. |
| 5 | Localization scope | **Decided (ADR-0007):** English-only v1, every first-party string externalised from the first commit so translation later is a translation job. |
| 6 | Accessibility beyond typography | **Decided (ADR-0008):** high-contrast and large-text modes in v1 as token variants; screen reader and dwell click in Phase 3; `Accessible.name` on every control from the start. |
| 7 | Does malcontent work cleanly on Plasma? | If not, §4.5 and §9.1 need revisiting. Verify early — this is cheap to test and expensive to discover late. |
| 8 | Guardian quick-actions: exact allowlist | §3.2 sets the constraint (small, non-persistent). The specific set needs deciding. "Extend time" in particular — by how much, how many times, and does it need a cap? |
| 9 | Can a household have zero Guardians? | If the only Guardian account is lost or forgotten, what's the recovery path? Rescue via bootloader is the honest answer but needs documenting, and it's also a bypass a determined teenager will find. Full-disk encryption closes it and makes a forgotten password brick the family computer. |

---

## 15. Prior art

| Project | Why it's worth studying |
|---|---|
| Raspberry Pi OS | The de facto kids' learning Linux. Scratch, Thonny, sane defaults. |
| Debian Edu / Skolelinux | The sustainable architecture: config layer, not a fork. |
| Endless OS | Immutable OSTree base, offline-first, `malcontent` origin. |
| Sugar / OLPC | Radical UI rethink for children. Also a cautionary tale about diverging too far from what children see everywhere else. |
| DoudouLinux, Qimo4Kids, LinuxKidX, Kano OS | The graveyard. Read §1.5. |
| Universal Blue (Bluefin, Bazzite, Aurora) | The build pattern this project adopts. Bazzite in particular for gaming on an immutable base. |

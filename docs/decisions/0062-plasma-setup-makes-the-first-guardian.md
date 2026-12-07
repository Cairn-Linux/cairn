# ADR-0062: KDE Plasma Setup makes the first account, and it becomes the Guardian

**Status:** proposed
**Date:** 2026-12-07
**Part of:** issue #319, ROADMAP P1-6. Adds one exception to ADR-0016
(nobody is logged in without the login screen), uses ADR-0012's one
session for it, and fills in ADR-0038's "A first account". Family
opening by itself at the Guardian's first login is #324 and is not in
this decision.

## Context

A computer installed from Cairn's installer has no account, and its
login screen has no picture to choose (ADR-0038, "A first account";
`disk_config/iso.toml` turns the installer's Users page off).
DESIGN §4.3.1 asks for a first-boot wizard that makes the first Guardian.
Until now only test installers, with a test account written into their
config, could be used.

The maintainer decided on 2026-11-09 that KDE Plasma Setup makes the
first account, that this account becomes the Guardian, and that no
account is made in the installer.
Plasma Setup is KDE's own first-run program.
Fedora packages it as `plasma-setup`, and Bazzite leaves it out of its
image.
It asks for a language, a keyboard, a name and password, a computer name
and the time, and makes one administrator.

It cannot start on Cairn's image as it is, for four reasons, each read
on the image and in Plasma Setup's package:

1. The package is not in the image.
2. Plasma Setup's own unit, `plasma-setup.service`, writes
   `/etc/sddm.conf.d/99-plasma-setup.conf`, which tells SDDM to log in
   Plasma Setup's own account, `plasma-setup`, without the login screen.
   Cairn's `zz-cairn-no-autologin.conf` sorts after it and empties both
   lines, so that nobody is ever logged in without the login screen
   (ADR-0016).
3. That file names Plasma's session, and Cairn's login screen offers
   only Cairn's own (ADR-0012).
4. Nothing would put the new account in `cairn-guardian`.
   Plasma Setup's setting for extra groups, `UserGroups=`, refuses a
   group name with a hyphen in it.

So Cairn needs a small step of its own: one that lets SDDM log
Plasma Setup's account in on a computer with no account, and only there,
and that makes the account Plasma Setup made a Guardian.

A plan was written and tried on 2026-11-12, on a test image with Plasma
Setup 6.8.2, outside this repository.
It found that the hard part is SELinux.
The file that lets Plasma Setup's account in must go away by itself when
the computer is turned off, so it belongs in `/run`, with a link to it
in `/etc/sddm.conf.d`.
SDDM's domain, `xdm_t`, may not read a plain file in `/run`
(`var_run_t`).
It may read one labelled `etc_t`.
Three ways to get there were named, and this decision was to be made
from what each showed in a VM:

1. The step puts the label on its own file with `chcon`.
2. The step writes a real file in `/etc/sddm.conf.d` and removes it.
3. A rule in the image's policy labels the folder, as `/run/cairn`
   already is for the Steam visits file (ADR-0032), and the step asks
   `restorecon` for the label the policy names.

## Decision

**The image carries `plasma-setup`, with its own unit off.
A small root program, `cairn-first-run`, runs before every start of the
login screen and when Plasma Setup says it is done.
On a computer with no person's account it writes
`/run/cairn/first-run-autologin.conf`, which the image's link
`/etc/sddm.conf.d/zzz-cairn-first-run.conf` points at, and SDDM then
logs Plasma Setup's account in through Cairn's one session.
The file takes its label from the policy rule the image already has for
`/run/cairn` (the third way).
When Plasma Setup has made its one account, the same program adds it to
`cairn-guardian`, once, and writes down that it decided.
Cairn's own two SDDM files keep their settings, and nothing writes to
them while the computer runs.**

### The package

`build_files/packages.sh` installs `plasma-setup` from Fedora.
Bazzite's version lock holds it at the build that matches the rest of
Plasma in the base.
`build_files/build.sh` turns `plasma-setup.service` off, and
`40-cairn.preset` keeps a first start's presets from turning it on
again.
With its unit off, Plasma Setup never writes its own SDDM file.
Bazzite's base already has the account `plasma-setup`, though not the
package; the account has a home in `/run` and a locked password.
The package brings a polkit rule that lets that account alone make a
user, set the language, keyboard, computer name and time, and change the
computer's network connections.

### The step

`cairn-first-run` is C++, in `guardian/`, beside `cairn-family`, and
shares its code for reading accounts and for writing a file only root
can change.
`cairn-first-run.service` runs it.
`sddm.service` wants that unit and starts after it, so it has run before
every start of the login screen, also when SDDM is started again later.
`cairn-first-run.path` runs it when `/etc/plasma-setup-done` changes,
which is the file Plasma Setup writes at its last page.

Every run begins by removing the file in `/run/cairn`.
It is written again, further down, only on a computer with no account.
So a run that stops for any reason leaves it removed.

The rule is one function, `FirstRunRule::decide`, that reads the facts
it is handed and changes nothing.
A person's account is one numbered 1000 to 60000.
The first line that fits wins:

| What the step finds | What it does |
|---|---|
| Its own note that it decided before | Nothing, ever again. |
| The list of accounts cannot be read for certain | Nothing. The unit fails. |
| Nobody, on an installer's or live medium | Nothing. |
| Nobody, and no `plasma-setup` account | Nothing. |
| Nobody | Writes the note `begun`, then the file in `/run/cairn`. |
| People, and no note `begun` | Writes `decided`. No account is changed. |
| No "done" file yet, and a program of `plasma-setup` runs | Nothing yet. |
| No group `cairn-guardian` | Nothing. The unit fails. |
| More than one person | Writes `decided`. Nobody is made a Guardian. |
| One person, without a password that can be typed | Nothing yet. |
| One person, in a level group | Writes `decided`. |
| One person, not in `wheel` | Writes `decided`. |
| One person, and someone else is in `cairn-guardian` | Writes `decided`. |
| One person, an administrator, with a password | Adds them to `cairn-guardian`, then writes `decided`. |

Plasma Setup's "done" file is a reason to look, never the proof.
Plasma Setup writes it after a failure too, and a power cut can come
before it.
The proof is the account itself.

The step prints one line to the journal, and that line never names an
account.
A family's names stay out of the system's log.

### The two notes

`/var/lib/cairn/first-run/begun` says Cairn let set-up start on this
computer.
Without it no account is ever made a Guardian by this step, so a
computer that already has people, such as one that moves to this image
from an older one, is left alone.
`/var/lib/cairn/first-run/decided` holds the line of the run that
decided.
After it the step does nothing, so an account added or removed later
never opens set-up again and is never given a role by it.

The notes are in `/var`, which every boot-menu entry of the computer
shares, and that is on purpose.
A newly installed disk has two entries after its first start, because
Bazzite's hardware step adds a kernel argument and restarts once.
Each entry has its own `/etc`.
The older one never got the account, so it shows a login screen with no
picture.
With the notes in `/etc`, anyone who chose the older entry at the boot
menu would get set-up again, and with it a new administrator.
With the notes in `/var` the older entry stays a login screen nobody
can use, which is safe and plain, and is written down here rather than
mended.

### The file that lets set-up in

```ini
[Autologin]
User=plasma-setup
Session=cairn
Relogin=false
```

`Session=cairn` is the one session the login screen has.
`cairn-session` gives an account in no Cairn group a plain Plasma
desktop, which is where Plasma Setup's own autostart entry opens its
window.
The link sorts after `zz-cairn-no-autologin.conf`, so on the one
computer where the file exists its two lines win, and everywhere else
SDDM reads Cairn's own files as before.
`build_files/check-first-run.sh` stops the image build if the package,
the units, the link, its place in the order, or the label the policy
gives the file is not as written here.

The step never starts or stops SDDM.
It only writes or removes the file before SDDM reads its settings.

One line more is in the login screen's drop-in:
`ExecStartPre=-/usr/bin/loginctl terminate-user plasma-setup`.
If SDDM stops while Plasma Setup is open, the first desktop of the
set-up account keeps running, and the one SDDM starts next cannot start
beside it.
The VM showed a black screen there until the computer was restarted
(Checked, 9).
The line ends whatever that one account still runs before each start of
the login screen.
On every other start the account runs nothing, and the `-` lets the
start go on.

## The three ways, and what each showed

All three were tried on 2026-12-07 in one guest, on the image of this
change (Checked, below).
Ways 1 and 2 were put in by hand, as drop-ins in that guest's `/etc`,
with the image's policy rule for `/run/cairn` taken away first.
Each row is one start of one guest.

| Way | What was seen | What it costs |
|---|---|---|
| None: the rule taken away, nothing in its place | The file was `var_run_t`. SDDM, its helper and the login screen were each refused it (19 AVC lines). The login screen came with no picture and nobody logged in. | Nothing starts set-up. It fails shut. |
| 1. `chcon -t etc_t` after the step | The file was `etc_t` in a `var_run_t` folder. Plasma Setup came by itself. No AVC line for it. | A label the policy does not know: any relabel of `/run` puts `var_run_t` back. A second program, with its own way to fail, between the step and the file. |
| 2. A real file in `/etc/sddm.conf.d` | Plasma Setup came by itself. With the step kept from running and the power cut, the next start logged Plasma Setup's account in again from the file left in `/etc`, though the step never ran. | The file outlasts a power cut, and goes only if the step runs. |
| 3. The policy rule and `restorecon` (the image) | The file and its folder were `etc_t`. Plasma Setup came by itself, on two copies of a newly installed disk that had never been started. No AVC line for it. With the step kept from running and the power cut, the next start had no file, and the login screen came with nobody logged in. | One rule in the image's policy, which was there already for the Steam visits file. If the rule is ever lost, see the first row. |

Way 2 is out: its file outlasts a power cut, and it let Plasma Setup's
account in on a start where the step never ran.
Ways 1 and 3 both keep the file in `/run`, and the first row is what
either gives when its label is missing: nobody is let in.
Way 3 was also seen to let nobody in when its step did not run.
Way 1 was not tried that way; its file is in `/run` too, so the same is
expected, and it was not seen.
Way 3 is chosen over way 1 because its label is the one the policy
names, so a relabel keeps it, because no second program stands between
the step and the file, and because it adds nothing to the policy.
The try of 2026-11-12 used way 1, on ten fresh starts with Plasma Setup
6.8.2, and it worked there too.

## Consequences

- An installer with no account can lead to a Guardian without a
  terminal or a config file.
  The parent sees KDE's pages, in KDE's words and looks, and then Cairn's
  login screen with their picture.
- Cairn owns about six hundred lines of C++ with their tests beside
  them, three small unit files, a build check and one link.
  Plasma Setup's pages, its account, its polkit rule and its way of
  making a user stay KDE's and Fedora's.
- ADR-0016's rule has one exception: Plasma Setup's own account, which
  no password opens, is logged in without the login screen, on a
  computer with no person's account, until that start of the computer
  ends or the first account is made.
- Plasma Setup asks for the language, keyboard, computer name and time,
  which the installer asked for already.
  It has no setting to leave a page out.
- DESIGN §4.3.1's other steps (the PIN, a first child, starter apps, a
  games scan, where creations are kept) are not in Plasma Setup.
  They stay with Family (#324, #325) or later work.

## Known limits

- **The names Plasma Setup asks for are in the journal.**
  Cairn's step writes none.
  In the VM, the test account's name was in journal lines of
  Plasma Setup itself, `useradd`, `usermod`, `chpasswd`, the audit log,
  and `gpasswd`, which the step runs and which writes its own line.
  The journal is root's and the administrators' to read.
- **A login screen with no picture says nothing.**
  When set-up cannot start (a live medium, no set-up account, the label
  lost) the family sees "Who's playing today?" and no way on.
  A restart is all there is to try, and the login screen has no power
  control yet (#326).
- **A power cut between the account and its password** would leave one
  picture that no password opens.
  The step does not decide then, and does not let set-up in again,
  because a person's account exists.
  It was not reached: Plasma Setup made the account and its password
  before the one power cut that was tried landed.
  Whether Cairn should remove such an account by itself is the
  maintainer's to decide.
- **The older boot-menu entry** of a newly installed computer shows a
  login screen with no picture and no set-up, on purpose (The two notes,
  above).
  ostree keeps two entries, so the first update should take its place.
  That was not seen.
- **Anyone at the computer before set-up is finished** becomes its
  administrator.
  That is true of any first-run program, and of the installer.
- **Set-up asks again** for the language, keyboard, computer name and
  time.
  Plasma Setup 6.8.3 has no setting to leave a page out.
- **Plasma Setup's pages are KDE's**, with KDE's picture behind them,
  "Welcome to Plasma Desktop", and Konqi on the last page.
  They say "Powered by Cairn Linux" and "Enjoy Cairn Linux!", from
  `os-release`.
  Cairn changes nothing in them.
- **The first thing a new Guardian sees after logging in** is Bazzite's
  box "Steam is opening for the first time", not Family.
  Family opening by itself is #324.
- **Plasma Setup's account runs a whole Plasma desktop** while set-up is
  open: 49 programs in the VM, KDE Connect's among them.
  What they reach on the network was not watched in this run (#36), and
  what that account can do is for the Guardian audit (#86).
- **A second Guardian, and a Guardian made later by hand,** are outside
  this step.
  After its `decided` note it changes nobody.
- **`provision/` does not install any of this.**
  A computer set up by hand already has people.

## Checked

**Unit tests**, on the dev PC (Fedora 44, Qt 6.11.2) and again in the
image build's own stage: `firstrunrule` (a row for every line of the
table above, the sentences, and which verdicts are final), `firstrun`
(the step in a temporary folder with stand-ins for the accounts,
`gpasswd` and `restorecon`), and `programsof`.
`ctest --preset release` passed, 112 tests, with `install_tree` skipped
there as on every build for `/usr/local`; it ran in the image build.

**In a container** of the built image, as root, with no network
(`podman run --rm --network none`), with made-up accounts: the step's
own line and what it left behind for sixteen cases, among them nobody,
a second run, one administrator, the same before and after a password,
people before first run, two people, a person who is not an
administrator, an administrator in a level group, a program of the
set-up account running with and without the "done" file, a folder
others can write, and not root.
Each ended as the table says.

**In the VM**, on 2026-12-07.
The image was built from this change at commit `769dbdd`, version
`test.20261207-first-guardian-769dbdd`, on the dev PC's cached
`ghcr.io/ublue-os/bazzite:stable`, which is 45.20261117.1, not the
45.20261207 that upstream had that day.
It had `plasma-setup-6.8.3-1.fc45`, `sddm-0.21.0-16.fc45`,
`selinux-policy-45.24-1.fc45` and `systemd-262.1-1.fc45`, SELinux
enforcing.
A test layer on top turned `sshd` on, and nothing else.
It was installed with `bootc install to-disk` on an empty 40 GiB disk,
with a root key for looking in, and no account.
Two guests were made from copies of that disk before it was ever
started (UEFI, Secure Boot off, 8 GiB, 3 processors).
Keys and clicks were sent to the guest's screen; nobody was at it.
Soon after most starts the updater's timer, `uupd.timer`, was stopped by
hand over ssh, for that start only, so that no update ran during the
checks.
Each item is one sample unless it says otherwise.

1. **Set-up came by itself.**
   A new disk's first start was two boots, as before.
   On the second, the step wrote "no account yet: set-up may start",
   SDDM opened a session for `plasma-setup` one second later, and
   Plasma Setup's first page was on the screen half a minute after
   that, when the first screenshot was taken.
   Seen on both guests.
   The file and `/run/cairn` were `etc_t`.
   `plasma-setup.service` was disabled, there was no
   `99-plasma-setup.conf`, and Cairn's two SDDM files had the same
   checksums before, during and after.
   The only AVC lines of the boot were two of Bazzite's own, about
   `tuned`.
2. **The pages of 6.8.3**, each with its screenshot: "Welcome to Plasma
   Desktop" with "Powered by Cairn Linux", Restart and Shut Down;
   Language; Keyboard Layout; "Before we get started..." with one Dark
   Theme switch; About You, which says "This user will be an
   administrator."; Hostname, which offered `cairn`; Time and Date;
   "Completed!".
   The guest had no Wi-Fi, and no network page came.
   No account existed until Finish.
3. **Finish made the one account the Guardian.**
   Plasma Setup wrote its "done" file, the step started 2 ms later and
   wrote "the first account is a Guardian" 61 ms after that.
   The account was number 1000, in `wheel` and `cairn-guardian` and no
   level group.
   The file in `/run/cairn` was gone.
   Twenty seconds after Finish the screen was Cairn's login screen with
   the one picture, and no program of `plasma-setup` was left.
4. **The password typed in set-up logged in** at that picture, to a
   Plasma desktop.
   Bazzite's box "Steam is opening for the first time" was in front.
   Family did not open, which is not in this change.
5. **Afterwards nobody was logged in by the computer.**
   After each of three restarts of the computer, and after a restart
   of `sddm.service`: the login screen, only the login screen's own
   session, and "decided before: nothing to do" from the step, which
   ran again before the restarted SDDM too.
6. **Names.**
   None of the step's eleven journal lines held the test account's
   name.
   Lines of `plasma-setup`, `useradd`, `usermod`, `chpasswd`, `gpasswd`
   and the audit log did (Known limits).
7. **Without the label nobody was let in**, and ways 1 and 2 worked when
   put in by hand (The three ways, above).
8. **Without the step nobody was let in** with way 3, and Plasma
   Setup's account was logged in again with way 2 (the same table).
9. **A restart of `sddm.service` while Plasma Setup showed its first
   page left a black screen** with a text cursor, still there after 70
   seconds.
   The first desktop's programs were still running, and the second
   session's could not reach a display.
   With `ExecStartPre=-/usr/bin/loginctl terminate-user plasma-setup`
   added by hand to `sddm.service` in that guest, a restart from the
   black screen brought Plasma Setup's first page back, and so did one
   more restart from that page.
10. **A power cut within half a second after Finish.**
    At the next start there was one account, with a password, in
    `wheel`, and no "done" file.
    The step made it the Guardian from the account alone.
    The login screen showed the picture, and the password logged in.

**In the VM again, with the line of item 9 in the image.**
The image was built again at commit `d18ead6`, version
`test.20261207-first-guardian-d18ead6`, on the same base, and installed
the same way on a second empty disk.
One guest, one sample each:

11. Set-up came by itself on the new disk, with the file `etc_t` and no
    AVC line but `tuned`'s.
    At each start of `sddm.service` with nobody of that account logged
    in, `loginctl` wrote "Could not terminate user", and SDDM started.
12. A restart of `sddm.service` while Plasma Setup showed its first
    page: 40 seconds later Plasma Setup's first page was on the screen
    again, in a new session, with nothing left of the first.
13. Finish made the one account the Guardian, 53 ms after Plasma Setup's
    "done" file.
    The login screen showed the picture, the password logged in, and
    after a restart the login screen came with nobody logged in.

The commits after `d18ead6` change documents only.

## Not checked yet

- **An install from Cairn's installer** with its committed settings
  (#321).
  Building the ISO needs `sudo` on the dev PC.
  `bootc install to-disk` also makes no account, but it is not the
  installer, and what the installer writes for the language, keyboard
  and time zone was not there to meet Plasma Setup's pages.
- **Today's base.**
  Everything above is on 45.20261117.1 (#320).
- **A laptop**, Secure Boot on, Wi-Fi and Plasma Setup's network page.
- **The older boot-menu entry.**
  It could not be chosen without the boot menu: `grub2-reboot 1` was
  ignored.
  The rule has a test for it ("decided before, nobody here"), and the
  try of 2026-11-12 saw a login screen with no picture there, with
  another build of the step.
- **A computer with people that moves to this image.**
  The container case and a unit test say no account is changed.
  It was not run on an installed computer.
- **These lines of the rule, on an installed computer:** more than one
  person, a child's account, a person who is not an administrator, an
  account without a password, a live medium.
  Unit tests and the container cover them.
- **Wrong passwords at the new Guardian's picture.**
  That waits for #302.
- **What the computer reaches on the network** from power-on to Finish
  (#36).
  #319 asks for that watch, and this run did not make it.
- **A first child added through Family** by the new Guardian.
  #319 asks for one at level 2.
- **SDDM stopping by itself.**
  Every restart of `sddm.service` here was `systemctl restart`.
  systemd's own restart after SDDM ends was not tried.
- **What Plasma Setup writes.**
  With no region chosen the time zone stayed UTC, and with the offered
  name kept the static hostname stayed unset.
  Language and keyboard were left as offered and not looked at.
- **The pages by keyboard alone on 6.8.3**, a language other than
  English, and a screen reader.
  This run used clicks on Next.
- **More samples.**
  The power cut is one sample, the black screen one, and the line that
  mends it three restarts in two guests.

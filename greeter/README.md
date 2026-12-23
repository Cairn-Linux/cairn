# greeter

The login screen (ADR-0020, P0-11): "Who's playing today?" and a tile for
everyone in the family. SDDM is the display manager (ADR-0016); this is its
theme and the small C++ module the theme imports.

- `theme/`: the SDDM theme, QML only. `Main.qml` draws the tiles from the
  brand tokens; `FamilyTile.qml` is one round tile, `PasswordRow.qml` the
  password field under a tile that needs one, `TextButton.qml` a plain
  button, `PowerButtons.qml` Restart and Power off along the bottom
  (ADR-0063). Anyone may press them. Each shows only when SDDM offers
  it, and both are off while a login is under way. Each asks once,
  "Restart the computer?" or "Power off the computer?", with the focus
  on Back; Escape is Back too. The question sits away from the buttons,
  so a double tap only asks, and it closes once the focus goes
  elsewhere. After the yes, "Restarting." or "Powering off." takes the
  place of the tiles, with nothing left to press. SDDM sends no answer,
  so if the screen is still here after 30 seconds, the tiles come back
  and say it did not finish. A held key presses a button or a tile
  once, and one held as the password field gets the focus does not type,
  send the password or close the row there. The bottom rows want a screen
  at least 1024 px wide and 768 px tall: on a narrower one a double tap
  on Restart can reach the question's action, and on a shorter one the
  password row's words can run under the buttons.
  `mark-on-ink.svg` links to the brand's mark. The screen is
  Ink, so its focus rings use `Tokens.focusOnInk`, Sky, 7.45:1.
  `Tokens.focus` is the ring for light grounds and would be 1.97:1 here
  (#216).
- `src/`: `Cairn.Greeter`, the module. `AccountKind` says what kind of
  family member an account is from its groups (ADR-0011) and whether its
  tile asks for a password. It takes the role from the family's one rule
  in `../accounts/`, which also looks an account up through NSS, as PAM
  does. `FamilyModel` sits over SDDM's user model: it sorts children
  first, then Guardians, then anyone outside the family, and adds the
  name, first letter and colour a tile draws. `FailedLogin` says why PAM
  refused a login, and the theme picks its words from that: a wrong password,
  "Something needs a grown-up.", or, for a child whose Steam a grown-up has
  open from their own login, "A grown-up is setting something up for you.
  Try again soon." It reads the list of children on a visit that PAM reads
  (`/run/cairn/steam-visits`, ADR-0032).
  `AccountLock` says whether faillock has locked the account whose
  password row is open, and for how long (ADR-0052). It reads faillock's
  settings (`FaillockSettings`, in `../accounts/`, which Family shares) and its count of wrong tries
  (`TallyFile`, from `/var/lib/faillock`, which the image lets `sddm`
  read), and applies faillock's own rule (`LockRule`, copied from
  linux-pam 1.7.2). The screen then says "This account is locked … Try
  again in N minutes.", counting down by the minute, or "One more wrong
  try locks this account for 10 minutes." When it cannot tell, it keeps
  the plain words, and the password row stays open either way.
- `tests/`: `tst_accountkind`, `tst_familymodel`, `tst_failedlogin`,
  `tst_tallyfile`, `tst_lockrule` and
  `tst_accountlock` for the C++; `tst_loginscreen` loads the real
  `theme/Main.qml` with a stand-in for SDDM's `sddm`, `userModel` and
  `sessionModel` and drives it by keyboard and mouse. The stand-in says
  whether SDDM offers a restart and a power-off, and counts each one
  asked for. The tests check that a button asks before it acts, that
  Back and Escape do nothing, that a held key or a double tap acts at
  most once, that a key held on Back or on a tile leaves the password
  field alone, that the buttons are off during a login and a login closes
  the question, what the screen shows after the yes and when the
  computer does not go, that the rows keep clear at 1024x768, 1280x800
  and 1366x768, and that Tab reaches every button and each has a
  screen-reader name. The test host sends the repeats of a held key,
  which TestCase cannot. `StandInFaillock`
  writes faillock's records in a folder of its own, so no test needs
  root. `fixtures/` holds two lists of children on a visit and a
  faillock settings file the screen does not follow.
- `i18n/greeter_en.ts`: the theme's strings (ADR-0007), from the
  `greeter_lupdate` target.

The theme only decides what to draw. PAM decides who gets in: the greeter's
own PAM service lets `cairn-l1` and `cairn-l2` in with no password and asks
everyone else for one (`../session/sddm/pam.d/sddm`). `AccountKind` repeats
that rule so the screen shows a password field exactly where PAM will want
one.

## Installing

`../provision/cairn-provision.sh` installs the theme to
`/usr/local/share/cairn/sddm/themes/cairn/`, and the `Cairn.Brand` and
`Cairn.Greeter` modules to `/usr/local/lib64/cairn/qml/`, which
`../session/sddm/sddm.conf.d/10-cairn.conf` puts on the greeter's import
path. The module comes from the release build.

In the image, `cmake --install` puts the theme in
`/usr/share/sddm/themes/cairn/`, where SDDM looks by default, and both
modules in `/usr/lib64/cairn/qml/`. The modules stay in Cairn's own folder
rather than Qt's, because only the login screen imports them (ADR-0038).
The same settings file, installed as
`/usr/lib/sddm/sddm.conf.d/zz-cairn.conf`, names those paths.

## Not here yet

A picture a child chooses for their tile (ADR-0020 leaves it for later),
a Sleep button (ADR-0063 leaves it off until games survive a wake), and
a translation beyond English.

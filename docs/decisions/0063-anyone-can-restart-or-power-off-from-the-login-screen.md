# ADR-0063: Anyone can restart or power off from the login screen

**Status:** proposed. The maintainer decided on 2026-12-11 that anyone
at the login screen, children included, may restart or power off, after
one question with the focus on Back. Leaving Sleep off is proposed.
It was to become accepted when the checks under "Checks in the VM" had
passed on cairn-min.
On 2026-12-15 they did, all but the second half of check 5 (Record).
On 2026-12-22 the maintainer decided that this half does not hold the
change back: the power button's hold is still to be fixed, in a change
of its own ("Not decided here").
Whether the ADR is now accepted is the maintainer's to say.
**Date:** 2026-12-11
**Closes:** (none) — answers the question in issue #326; its other half,
a sentence for an empty list of people, stays open. Amends ADR-0020 (the
login screen gains two buttons) and replaces the "Not here yet" line in
`greeter/README.md`.

## Context

Cairn's login screen has no way to restart or power off the computer.
The stock SDDM theme had Sleep, Restart and Shut Down buttons
(`docs/research/malcontent-plasma.md`).
That note called them a matter for the levels' polkit rule (#35), which
never covered the login screen.
Cairn's own theme (ADR-0020) was written without them, and nothing
records that leaving them out was weighed.
`greeter/README.md` listed "a power-off control for a grown-up at the
login screen" under "Not here yet".
"For a grown-up" could mean a control a grown-up wants, or one only a
grown-up may press.
Issue #326 asked which.

Today the way to turn the computer off at the login screen is the power
button.
A tap does nothing; a five-second hold powers off in order (ADR-0018,
`session/logind.conf.d/10-cairn-power.conf`).
Any child can already do that.
The hold goes past every program's shutdown lock, though a delay lock
holds it back for up to 5 s (ADR-0049).
It does not go past a lock on the power key itself.
In a Guardian's Plasma session, Plasma takes the key and the hold does
not power off (ADR-0032).
With such a session still open behind the login screen, the hold does
nothing there either (check 5, under "Record").
Plasma's power manager runs outside any session, and logind counts a
lock held outside any session as active on every screen.
So with such a session open behind a child's kiosk, the hold most likely
does nothing there either (from logind's source, not tried).

An update to the image needs a restart before it takes effect.
A family should be able to do that without logging in first.

## Decision

Anyone at the login screen, children included, can press **Restart** or
**Power off**.
Each asks once before it acts.

- The two buttons sit in a row at the bottom right of the screen,
  outside the column of tiles, so the tiles never move for them.
  They are the screen's existing `TextButton`, in the brand's tokens.
- Each shows only when SDDM says the computer can do it
  (`sddm.canReboot`, `sddm.canPowerOff`).
- Both are off while SDDM answers a login, so they cannot cut one short.
- Pressing one hides the row and asks at the bottom left, in bold at the
  heading size: "Restart the computer?" or "Power off the computer?",
  with **Back** and the action.
  The focus starts on Back, so a stray Enter or Space does nothing.
  Escape is Back too.
  Back gives the focus back where it was.
- The question sits away from the buttons that opened it.
  A double tap on a button asks; the second tap lands on bare ground.
- The tiles stay while the question shows.
  The question closes once the focus goes elsewhere: by Tab, by a tap on
  a tile or the password field, or when a login starts.
  So it never waits behind a login.
- A held key presses once: the keyboard's repeats are ignored, on the
  buttons and on the tiles.
  A key already held when the password field gets the focus, on the
  question's Back or on a tile, does nothing there: it does not send
  the password, add to it or close the row.
- Pressing the action calls `sddm.reboot()` or `sddm.powerOff()` once.
  In the same press the question closes, and "Restarting." or "Powering
  off." takes the place of the tiles, with nothing left to press.
  A password typed before the yes is cleared.
- SDDM sends the screen no answer.
  If the screen is still here after 30 seconds, the computer did not go:
  the tiles come back with "Power off did not finish. Try again, or ask
  a grown-up." (or "Restart did not finish. ...").
  30 seconds is six times the longest a program's delay lock holds a
  power-off back (5 s, ADR-0049).
  In the VM the longest wait before the computer went was about 5.3 s.
- Like a child's Log out (ADR-0021), it asks once with the focus on
  Back, and after the yes it says what is happening, with nothing to
  press (#155).
  Unlike Log out, the question does not cover the tiles.
- Every button has a screen-reader name.
  For a screen reader the question's Back is "Back, do not power off"
  (or "do not restart"), so it differs from the password row's Back.
  Tab reaches every button and the password field, and the focus rings
  are the ones for Ink.
- The rest of the screen keeps a band clear along the bottom, so on a
  screen 768 px tall or more the password row and its words do not run
  under the buttons.
  On a screen 1024 px wide or more, the question stays to the left of
  the buttons, so a double tap on Restart never reaches its action.
- There is no Sleep button.
  Games often quit after the computer wakes (#156).

SDDM's daemon, which runs as root, makes the call to logind, not the
greeter's own account: in the VM, logind's journal names `sddm`.
So Cairn's polkit rule for the levels does not take part.

## Alternatives considered

The maintainer chose one question with the focus on Back over these.

- Plain buttons, as the stock theme had: a stray tap or key powers off.
- Press-and-hold, the answer first put to the maintainer for #326: it
  stops a stray tap too, but a screen reader's press cannot hold.
- Grown-ups only, behind a Guardian's password or shown only after a
  Guardian's tile: a parent types a password every evening to switch
  off, and a child can still hold the power button.

## Consequences

- A child can restart or power off the computer from the login screen.
  They could already, with the power button.
  The question stops a stray press; it does not stop a child who means
  it.
- logind ends any session still open behind the login screen, without
  asking.
  Unsaved work in it can be lost, and so can a Steam Cloud save Steam
  had not sent yet (`docs/TRY.md`, ADR-0032).
  The question does not say so: the screen does not ask logind who is
  still logged in.
- If another session holds a shutdown lock, the daemon is refused.
  The screen then comes back after its 30 seconds and says the
  power-off did not finish.
  The power button's five-second hold is still there, unless someone's
  Plasma session is open.
- While someone's Plasma session is open behind the login screen, the
  five-second hold does nothing.
  Restart and Power off are then the way to turn the computer off in
  order.
  They do not replace the hold for telling a copy of the login screen
  from the real one, below.
- A program in a child's session can draw a copy of the login screen,
  buttons included (ADR-0049, check 6).
  So the habit stays as `docs/TRY.md` writes it: when you are not sure
  the login screen is real, hold the power button until the computer
  turns off, and log in after it starts again.
  With a Plasma session open behind the screen, the five seconds do
  nothing, and only the computer's own firmware can cut the power, if the
  button is held on.
  `docs/TRY.md` says to keep holding, and to log out rather than Switch
  User.
  The firmware's own hold has not been tried: the VM cannot show it.
  The docs keep saying "hold the power button", never "press Restart".
- Pressing Power off during an update cuts the update short.
  An image update is meant to be whole or not at all, and in the VM the
  old image still started.
  A Steam download carries on next time.

## Checks in the VM

1. With nobody logged in, both buttons show, and each restarts or
   powers off the VM after its question.
   Note how long "Restarting." or "Powering off." shows first.
2. With a Guardian's Plasma session still open, Power off ends it and
   powers off. Note what happens to an open Steam, and how long
   "Powering off." shows.
3. With a program holding a shutdown lock in an open session, note
   whether Power off goes ahead, or the screen comes back after 30
   seconds with "Power off did not finish." With a delay lock in a
   child's session, note how long "Powering off." shows.
4. During an image update, note whether the update holds a lock, and
   whether the computer starts afterwards.
5. The power button's five-second hold still powers off while the
   question shows, and with a Guardian's Plasma session left open
   behind the login screen (Switch User).
   The second half now belongs to the power button's own change (Status).

## Check with a child

At child test 2 (P1-17), note whether a child who presses Power off
sees the question at the bottom left, and what they press next.

## Not decided here

- How the power button's five-second hold can work while someone's Plasma
  session is open.
  It fails without this change too: the lock is Plasma's, and logind's
  settings are not touched here.
  The likely fix keeps Plasma from taking the power key.
  That changes the polkit rule for every account (ADR-0018, ADR-0023,
  ADR-0049), so it is a change of its own with its own run in the VM.
- Sleep, which stays off until games survive a wake.
- A sentence for an empty list of people, the other half of #326.
- Words that say someone is still logged in.
- Saying at once that a restart or power-off was refused: SDDM sends no
  answer, so the screen waits 30 seconds.

## Record

2026-12-15, cairn-min on `test.20261215-combined-f7b6b23`, this change
at 8ffcaef together with #337, #338 and #339, at 1280x800:

- Checks 1 to 4 passed, and so did the first half of check 5.
- **The second half of check 5 failed.** With a Guardian's Plasma
  session left open behind the login screen by Switch User, logind saw
  the five-second hold, and nothing followed.
- "Powering off." showed for about 0.3 s with nobody logged in, under
  2 s with a Guardian's Plasma session open, and about 5.3 s with a
  delay lock. "Restarting." was gone too soon to catch.
- With a block lock the tiles came back after 30 seconds with "Power off
  did not finish. Try again, or ask a grown-up." Once the lock was gone,
  a second try worked.
- Power off ended the Guardian's session, and Steam closed by itself.
- The update held no lock. Power off cut it short while it wrote the new
  image to the disk; a cut during a download was not tried.

A key held as the password field gets the focus was fixed after this
run, and has run only in the login screen's tests.

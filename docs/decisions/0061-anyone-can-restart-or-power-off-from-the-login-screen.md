# ADR-0061: Anyone can restart or power off from the login screen

**Status:** accepted. The maintainer decided on 2026-12-11.
The checks under "Checks in the VM" are still to run.
**Date:** 2026-12-11
**Closes:** (none) — part of issue #326, its question. Amends ADR-0020
(the login screen gains two buttons) and replaces the "Not here yet"
line in `greeter/README.md`.

## Context

Cairn's login screen has no way to restart or power off the computer.
The stock SDDM theme had Sleep, Restart and Shut Down buttons
(`docs/research/malcontent-plasma.md`).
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
The hold ignores every program's shutdown lock (ADR-0049).
It does not ignore a lock on the power key itself.
In a Guardian's Plasma session, Plasma takes the key and the hold does
not power off (ADR-0032).
So with a grown-up's session still open behind the login screen, the
hold may do nothing there (not checked).

An update to the image needs a restart before it takes effect.
A family should be able to do that without logging in first.

## Decision

Anyone at the login screen, children included, can press **Restart** or
**Power off**.
Each asks once before it acts.

- The two buttons sit in a row at the bottom right of the screen,
  outside the column of tiles, so the tiles never move.
  They are the screen's existing `TextButton`, in the brand's tokens.
- Each shows only when SDDM says the computer can do it
  (`sddm.canReboot`, `sddm.canPowerOff`).
- Both are off while SDDM answers a login, so they cannot cut one short.
- Pressing one hides the row and asks at the bottom left: "Restart the
  computer?" or "Power off the computer?", with **Back** and the action.
  The focus starts on Back, so a stray Enter, Space or tap does nothing.
  Escape is Back too.
  This is the same shape as a child's Log out (ADR-0021).
- The question sits away from the buttons that opened it.
  A double tap on a button asks; the second tap lands on bare ground.
- Pressing the action closes the question, then calls `sddm.reboot()`
  or `sddm.powerOff()` once.
- Every button has a screen-reader name and is reached with Tab, and
  its focus ring is the one for Ink.
- There is no Sleep button.
  Games often quit after the computer wakes (#156).

SDDM's daemon, which runs as root, most likely makes the call to logind,
not the greeter's own account.
If so, Cairn's polkit rule for the levels does not take part.
This is read from upstream SDDM, not checked on the image.

## Consequences

- A child can restart or power off the computer from the login screen.
  They could already, with the power button.
  The question stops a stray tap; it does not stop a child who means it.
- logind ends any session still open behind the login screen, without
  asking.
  Unsaved work in it is lost, and so is a Steam Cloud save Steam had not
  sent yet (`docs/TRY.md`, ADR-0032).
  The question does not say so, because the screen cannot tell whether
  anyone is still logged in.
- If another session holds a shutdown lock, the daemon may be refused,
  and the screen says nothing.
  The power button's hold is still there.
- A program in a child's session can draw a copy of the login screen,
  buttons included (ADR-0049, check 6).
  So the habit stays as `docs/TRY.md` writes it: when you are not sure
  the login screen is real, hold the power button until the computer
  turns off, and log in after it starts again.
  The docs keep saying "hold the power button", never "press Restart".
- Pressing Power off during an update cuts the update short.
  An image update is meant to be whole or not at all, so the old image
  should still start (not checked).
  A Steam download carries on next time.

## Checks in the VM

1. With nobody logged in, both buttons show, and each restarts or
   powers off the VM after its question.
2. With a Guardian's Plasma session still open, Power off ends it and
   powers off. Note what happens to an open Steam.
3. With a program holding a shutdown lock in an open session, note
   whether Power off goes ahead or nothing happens.
4. During an image update, note whether the update holds a lock, and
   whether the computer starts afterwards.
5. The power button's five-second hold still works while the question
   shows.

## Not decided here

- Sleep, which stays off until games survive a wake.
- A sentence for an empty list of people, the other half of #326.
- Words that say a restart or power-off was refused.

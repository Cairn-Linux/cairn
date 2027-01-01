# ADR-0065: Family shows the Steam games that did not start

**Status:** accepted 2026-12-31. The maintainer agreed to this step on
2026-12-27, with three changes to the plan: the password warning in the
Steam window now, a limit on how many notices show, and a way to fix a
game only where it was seen to work. The checks under "Checks in the VM"
have run, and the maintainer has read the notices' words and agreed to
them, with one sentence made clearer: "We have not tested answering this
one". What is under "Not run" there stays listed without holding the
label.
**Date:** 2026-12-27
**Closes:** (none). Part of #274, #133 and #134. Builds on ADR-0036 (what
Steam says when a game does not start), ADR-0049 (a grown-up fixes Steam
from their own login) and ADR-0054 (the Notices page), and amends 0036
and 0054.

## Context

A child taps a Steam game, waits, and sees "Something needs a grown-up."
and that the game did not start.
The reason is often a question Steam asks in a window the kiosk hides.
The journal has it, in a sentence (ADR-0036), but a parent would have to
open a terminal, know the command, and know that Family's Games page is
where the answer goes.

On the kids' laptop, in December 2026, one game did not start because
Steam asked which of its launch options to use.
A grown-up who opened Steam for the child from Family, chose, and ticked
"Always use this option" fixed it for good.
Nothing on a screen had told them to.

What the launcher and the journal allow:
- The launcher runs as the child.
  Whatever it writes, a program in the child's login can write too: the
  text, the name it is under (`SYSLOG_IDENTIFIER`), and even `_EXE`.
  Only `_UID`, which journald takes from the kernel, cannot be chosen.
- The launcher's own lines reach the journal by its standard error, which
  every program it starts inherits, so an app's words can stand under the
  launcher's name by accident, with nobody forging anything.
- A Guardian made by Cairn is in `wheel` and may read every person's
  journal file; children may not (ADR-0054).
- A child's list of games, `/var/lib/cairn/games/<login>.json`, is written
  by root (ADR-0041), titles included.

## Decision

**The launcher writes one record for each Steam game a tile starts**, with
`logger`, under a name of its own, `cairn-steam-launch`:

| Record | When |
|---|---|
| `opened 294530` | The game's window stayed on the screen. |
| `closed 294530` | A window came and went before the game was open. |
| `not-started 294530 licence` | Nothing came. The last word is one of fifteen reasons, by the same rules as the journal's sentence. |
| `not-started 294530 refused 33` | Steam would not start it, with Steam's number. |

It holds a game's number and words from a fixed list: no title, no login,
nothing Steam wrote.
Only `main()` turns this on, so no test writes to a real journal.
The sentence for a person reading the journal stays as it was.

**Family's Notices page has a first part, "Steam games that did not
start".**
For each game, only the last record counts: a game that opened since, or
whose window came and went, is gone from the page.
Each notice says which game, which child, when, what Steam said, and that
it has not started since.

**It says what to do only where that was seen to work.**
That is: a launch option (kids' laptop, December 2026), a refused sign-in
mended from the Guardian's login (ADR-0049, check 2), and cloud saves
Steam could not check, or a game it stopped part-way, mended by logging
the child out and in (ADR-0036, ADR-0045).
For no internet it says to check the Wi-Fi, and for a game someone else in
the family is playing, to try again when they have stopped.
For Steam's other questions it says how to see the question, and that we
have not tested answering it.
For the rest it says what is known and stops there.

**At most three games for each child**, the newest, with a line that says
how many more there are.

**What a child writes is never trusted** (`SteamRecordRules`):
- One run of journalctl for each child, for that child's `_UID`, and each
  entry's `_UID` is checked again.
  So a child can touch only the notices under their own name.
- A record must match the pattern whole, with a reason from the list.
  Anything else is dropped, and nothing from a record is shown.
  Family's own words say each reason.
- The game must be on the child's list, and its title comes from there,
  as plain text without control or direction characters.
- The newest 200 records of each child are read, so one child's flood
  cannot push out another's, or a wrong password: ADR-0054's reader is
  apart from this one and does not read these lines.
- The page says, before the first notice, that they come from the child's
  own login, and that a program there could write a false one.
- When there are notices about wrong passwords too, a line at the top
  says so.

**An empty page never says more than it knows.**
There are different words for no record at all, for a record with nothing
wrong in it, for a journal this account may not read, and for one child's
file or list of games that could not be read.

**The "Steam for" window warns about passwords.**
While a child's Steam is open from the Guardian's login (ADR-0049), the
window now says that Steam's window never needs the computer password, to
press Done if it asks, and to sign in only with the child's Steam account.
A notice can bring a parent to that window, and a program in the child's
login can draw something that looks like Steam there.

## Consequences

- A parent finds out what Steam asks without a terminal, on a page they
  already have.
- A child can make, change or clear the notices about their own games.
  The worst a false one does is send a Guardian to open that child's Steam
  and sign in with that child's Steam account, which programs in the
  child's login could already see (ADR-0049).
- A game that Steam started but that closed itself is not told apart from
  one the child closed, so it makes no notice (#133).
- A game that comes up after the child has pressed Back opened on its own,
  as the launcher sees it (ADR-0030), so its notice stays until the next
  tap on it.
- Nothing leaves the computer, and Family keeps no copy.
- Nobody is told that a notice came. A parent sees it when they open
  Family, then Notices.
- The records start with the update that brings them. Until a child has
  started a game, the page says there is no record.

Not chosen:
- *Reading the journal's sentences.* They are written for people, change
  with their wording, and have the child's own apps' words under the same
  name.
- *A file the launcher writes.* The Guardian would read a file in the
  child's home, which can be a link, a pipe or endless. journald already
  keeps the time and the account, and lets go of old entries.
- *A button on each notice* that opens Steam for that child. It comes
  next, once the words are right.

## Checks in the VM

Run on 2026-12-27 on the test VM, on the image of f8582b8 with this
branch's launcher, Family and "Steam for" laid over `/usr`. The three were
built in the image's own build stage, whose tests passed. Family was built
there again after each of the two changes named below; the tests for those
ran on the development PC.
1. A real launch in a level 1 child's kiosk, with that child's internet cut
   off, left `not-started 294530 no-internet` in the child's own journal
   file, with the child's `_UID`, and the launcher's sentence gave the same
   reason. SELinux denied nothing of it.
2. The Guardian's Family, opened from the menu, showed it. With the
   internet back, a real launch left `opened 294530`, and the page then
   said no Steam game was waiting.
3. Lines written by hand in another child's login, one of them with a
   made-up `_UID` field, changed nothing for the first child. In the first
   child's own login, a reason not on the list, a game not on their list, a
   line with more words after the reason, and an account's number for an
   error number all changed nothing. A line the launcher could have written
   changed that child's notice, as expected.
4. The page was read with Tab and Page Down. The words saying that a notice
   can be false stood under the cards then, and Page Down went past them;
   they are now above the first card, and the keyboard stops there.
5. A card's own directions, followed step by step, opened that child's
   Steam. The "Steam for" window showed its warning at the size Plasma
   chose for that screen, where the window scrolls: the sentence about the
   computer password shows without scrolling, the one about programs does
   not. Plasma asks for the Guardian's own password before Steam opens, so
   the sign-in notice now says that too.

Not run: a notice for each of Steam's questions from a real question (the
words were read, with lines written by hand), two children's notices at
once on a real screen, the screen reader, and the kids' laptop.

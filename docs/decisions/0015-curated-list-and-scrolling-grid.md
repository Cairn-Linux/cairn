# ADR-0015: Nothing is bundled beyond the frame; the front door is a flat grid that scrolls

**Status:** accepted
**Date:** 2026-09-05
**Amends:** ADR-0009 (the catalogue survey becomes the list itself)
**Amended by:** the section "Two fingers on a touchpad" (2026-12-11): the
grid also scrolls by two fingers on a touchpad, a row at a time.

## Context

[DESIGN §5.1](../DESIGN.md#51-the-makepractice-split) keeps GCompris and the
Tux suite "in a folder (practice)", bundled, "not the identity of the
system". Run on the dev PC, a Practice tile that opens GCompris still reads
as a native part of Cairn, and a Build tile that opened the whole of it read
as the themed activity pack the design set out to avoid.
[DESIGN §3.2](../DESIGN.md#32-the-guardian-role) already gives Guardians a
per-child app allowlist;
[§4.2](../DESIGN.md#42-application-delivery-flatpak) delivers apps by
Flatpak;
[§9.1](../DESIGN.md#91-two-complementary-control-layers) gates them with
malcontent; the `kidscan` manifest is how a program becomes a tile.
[DESIGN §6.1](../DESIGN.md#61-the-launcher) says L1 is about six tiles and
"nothing to get lost in", and that the grid grows only at L2, which leaves no
room for the Steam titles a parent has approved
([§8.6](../DESIGN.md#86-bring-your-own-library)).
Principle 4 bans a storefront in front of a child; it says nothing against
one in front of a parent.

## Decision

**Nothing is bundled beyond the frame.** The image ships the launcher,
Footpath, the session and the Guardian tooling. Every other program a child
can open is one a Guardian added on purpose, from a **curated list** kept in
this repository: one entry per app with its Flatpak id, kind, level fit and
one honest sentence. The Guardian tool installs from the list, allows the app
for a child, and adds the tile to that child's manifest. Nothing on the list
is maintained by this project. The catalogue survey (issue #26) becomes the
list's first contents. GCompris is on the list, not in the image.

Tux Paint is on the list too, not in the image. So that Draw works on day
one, the first-boot wizard (DESIGN §4.3.1) proposes a **starter set** from
the list with Tux Paint pre-ticked; the Guardian can untick it. Which apps
make up the starter set is settled by testing, not here.

Two things the image carries regardless, because the base image does: the
Steam client, which starts silent at login as §8.3 requires, and its
Proton runtime. ScummVM is installed with the first ScummVM game a Guardian
adds, not up front.

**The front door stays flat.** At L1 there are no folders and no sub-menus.
When a child has more tiles than fit, the **grid scrolls**: by mouse wheel
and by arrow keys, whole rows at a time, with the next row visible at the
edge so that "more" is seen, not guessed. The Guardian chooses what appears.
Scrolling with a wheel or a key, where the screen moves and the hand does
not, is a lesson of its own and a different one from swiping a tablet.
Folders arrive with the dock at L2.

## Consequences

- The image gets smaller and the front door is honest: on a fresh install a
  child sees Draw because the Guardian left it ticked at first boot, and
  nothing else unless the Guardian added it.
- Approved Steam titles, ScummVM games and installed apps are all tiles in
  one grid; the launcher's colour by kind still says what each is.
- Installing needs a network; a Guardian's action, failing calmly without
  one, as ADR-0007 allows. Nothing a child does needs it.
- P1-5's Guardian tooling gains `install-app` and `remove-app` on top of
  `allow-app`; the list lives at `catalogue/` when that work starts. P1-6's
  wizard gains the starter-set step, which needs a network and says so.
- The launcher's grid gains scrolling (issue in `launcher/`); the Phase 0
  child test sees whichever tiles the dev-PC manifest names.
- ADR-0009 stands: still no first-party app. The list is data, not code.

## Two fingers on a touchpad (2026-12-11, #TBD)

The maintainer asked for two-finger scrolling on the tiles, on the kids'
laptop.
Qt hands a touchpad's scrolling to the launcher as wheel events, and the
grid took none of them.
Seen headless with Qt 6.11.2 and labwc 0.20.2: Qt on Wayland says every
wheel event comes from a touchpad, a mouse wheel's too, and the grid
listened only to a mouse.
So a mouse wheel most likely did nothing in the kiosk either; no mouse was
tried on the laptop.

The grid now takes both, and two fingers scroll it as a wheel does: whole
rows at a time, the focus moving and the window following.
A touchpad sends many small moves, so a row is a set distance: 100
pixels.
By libinput's own figures that is about a centimetre of finger movement.
Less than a row counts toward the next one until the fingers lift, turn
back or pause for half a second.
A move back of less than 5 pixels, about half a millimetre, is a wobble,
not a turn.
Qt rounds a touchpad's moves to whole pixels and carries what it rounded
off to the next move, so a tremble in a slow swipe can come as a pixel
back.
Some platforms carry a flick on after the fingers lift.
That moves nothing here, so a flick goes as far as the fingers did and no
further.
A wheel's notch is still one row, and a high-resolution wheel's parts of a
notch add up to one.
The direction is the system's natural scrolling setting.
The kiosk's labwc configuration sets nothing for libinput, so the laptop
has libinput's default: natural scrolling off.
There, two fingers moving down move the focus down, and once the window
follows, the tiles slide up, against the fingers.
Two fingers moving up from the top row do nothing, and that may be the
first thing a child used to a tablet tries.
With natural scrolling on, the tiles follow the fingers, but the focus
moves against them.
Turning it on in the kiosk would change it for every app, so that is the
maintainer's choice, not part of this section.

The wheel and the fingers scroll wherever the pointer is on the screen,
the bar above the tiles and the margins included.
A child on a touchpad is not pointing at anything, and the pointer stays
wherever it was last left.
Scrolling moves the focus to the tile it lands on, so from Log out it
brings the focus back to the tiles, as Down does.
While another screen is up, such as the Terminal or the question before
logging out, the wheel and the fingers move nothing behind it.

This keeps the point of the decision above.
A touchpad is not the screen: the fingers move on the pad, and the tiles
still move by whole rows, as they do for the wheel.
Nothing on screen follows a finger the way it does on a tablet, and
dragging the tiles on a touchscreen is still not part of this.

Not checked yet, on the laptop's own touchpad and with a child:

- The distance.
  If a short swipe moves nothing, or a long one runs to the last row too
  easily, the distance changes (`WheelRows::rowPixels` in the launcher).
- Which way the children expect the tiles to move.
- A slow, careful swipe.
  If it stalls, the wobble allowed grows (`WheelRows::wobblePixels`).
  Run as root, `libinput debug-events` shows how much the touchpad
  trembles.
- Short strokes, one after another.
  Each lift starts the count again, so strokes shorter than about a
  centimetre never move a row.
  Libinput also uses the start of each stroke to tell a scroll from other
  gestures.

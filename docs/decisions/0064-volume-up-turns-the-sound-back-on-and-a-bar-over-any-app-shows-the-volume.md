# ADR-0064: Volume up turns the sound back on, and a bar over any app shows the volume

**Status:** proposed. The maintainer decided its two main points on
2026-12-11: volume up turns a muted speaker back on, and a bar shows the
volume over any app, a game that fills the screen included. The rules
for the other two keys and the way the bar is built are Claude's
defaults, for the maintainer to confirm. The whole becomes accepted once
the checks under "Checks on the kids' laptop" have run there.
**Date:** 2026-12-11
**Closes:** (none) — issue #171, which stays open until the checks on the
kids' laptop have run. Refs #43 and ADR-0034, whose "nothing over a
running game" this answers for the volume, not for the battery.

## Context

On 2026-12-11 the speaker on the kids' laptop was found saved muted in
two children's logins, and at 0% in a third.
Nothing on the screen said so.
Turning the sound back on fixed it.
One of the muted ones stood at 100%: up had most likely been pressed,
and it had raised the level of a muted speaker in silence.

Since 48f30de (#125) each volume key runs `wpctl` directly, from
`session/labwc/rc.xml`: up 5% to at most 100%, down 5%, and mute to
toggle.
Up never turns the sound back on, and no key shows anything.

Issue #171 asks for a small, calm bar for about two seconds after each
volume or mute key:
- the level, and a clear muted state;
- shown at 0% and at 100% too, so the child sees the key worked;
- the brand's tokens, text of 18 px or more, and an accessible name;
- nothing that takes the focus or a tap.

What labwc 0.20.2 does, read in its source:
- An `Execute` action runs its command without a shell, and the actions
  of one key run side by side. So "turn the sound on, then step up" has
  to be one program.
- A held key's binding runs again 25 times a second, after 600 ms
  (`rc.xml` defaults, `src/input/keyboard.c`). A binding with
  `onRelease="yes"` runs once, when the key comes up, and never repeats.
- The wlr-layer-shell protocol has four layers. labwc hides the top
  layer while a window fills the screen, never the overlay layer, which
  it draws above every window, X11 ones included (`src/desktop.c`,
  `src/server.c`).
- A layer surface that asks for no keyboard never gets the focus, and a
  surface with an empty input region lets a click or a tap through to
  the window under it.
- Layer surfaces have no foreign-toplevel handle, so the launcher's
  window list (ADR-0026) never sees one.
- labwc runs the file `autostart` in its configuration folder with `sh`,
  just after it starts the `-S` session client (`src/main.c`,
  `src/config/session.c`).

ADR-0034 left a surface above other windows to the maintainer, and
named KDE's LayerShellQt as the new dependency it would take.
The dev PC has no -devel package for PipeWire, libpulse or
LayerShellQt, and none can be added there now, so a design that
compiles against one could not be built or tested there.

## Decision

**The rules.**
- Up turns the speaker back on, then steps up 5%, never past 100%:
  `wpctl set-mute @DEFAULT_AUDIO_SINK@ 0`, then
  `wpctl set-volume --limit 1.0 @DEFAULT_AUDIO_SINK@ 5%+`.
- Down steps down 5% and leaves a muted speaker muted:
  `wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-`. The bar shows it muted,
  and its fill still moves.
- Mute turns the sound off or on: `wpctl set-mute @DEFAULT_AUDIO_SINK@
  toggle`. It acts when the key comes up, so a held Mute toggles once,
  as Super+Q already does.
- A held Up or Down steps on at labwc's 25 a second. A press of Up or
  Down that comes while the last press is still at work is dropped. A
  slow computer then steps more slowly, never overshoots, and ends on the
  true level. The helper cannot tell a repeat from a quick second tap,
  so such a tap is dropped too; the bar shows the level, and the child
  can press again.
- A Mute never repeats, so it waits for the press at work, five seconds
  at most. Two quick taps turn the sound off and back on.

**One helper, `cairn-volume up|down|mute`, for each press.**
- It takes `$XDG_RUNTIME_DIR/cairn/volume.lock` with `flock`, so only
  one press runs at a time. Up and Down ask with `--nonblock` and exit at
  once when the lock is taken; Mute asks with `--wait 5`.
  `--conflict-exit-code 75` tells a lock that is taken from a `flock`
  that failed. After any other failure the press goes on without the
  lock, and says so in the journal.
- Each `wpctl` run gets two seconds at most (`timeout 2`).
- It then asks `wpctl get-volume`, and writes the answer's first line
  into `$XDG_RUNTIME_DIR/cairn/volume-bar`, all under the lock, so the
  file always ends with the newest state.
- It writes only while a bar holds its lock on that file. Otherwise it
  writes one line to the journal, and the volume has changed all the
  same.
- It runs `wpctl`, `flock` and `timeout` by name, through the kiosk's
  `PATH` (#244).

**One resident `cairn-volume-bar` for each kiosk session.**
- labwc's `autostart` starts it: `cairn-volume-bar &`.
- It makes the file at start and holds an exclusive `flock` on it for
  as long as it runs. The kernel lets go of that lock when the process
  ends, however it ends, so the helper can tell a running bar from one
  that has crashed. A second bar sees the lock taken and exits.
- After each write it shows the bar for two seconds, at the bottom of
  the screen, on the overlay layer. A write while it shows starts the
  two seconds again.
- It takes no key, click or tap: no keyboard, an empty input region,
  no activation when it shows.
- It draws with the CPU (Qt Quick's software renderer), and while it is
  hidden it has no surface at all.
- `VolumeKeyWatch` hears the file, `VolumeLook` decides what to show,
  `VolumeBarStart` joins the two, and `VolumeBar.qml` draws it
  (ADR-0002). It lives in `volumebar/` and is its own program, not a
  window of the launcher's.

**What the bar shows.**
- A drawn speaker, and beside it a track whose fill is the level. The
  speaker has its waves only while sound comes out: at 0% it has none,
  and no cross, since the sound is not turned off.
- Muted: a cross in place of the speaker's waves, the fill faded to
  `Tokens.fillOffOpacity` (0.45, 3.58:1 on the Ink card), and "The sound
  is off."
- An answer it cannot read, from a PipeWire that is down or has no
  speaker yet: a cross, no track, and "The sound is not working." with
  "Ask a grown-up." on a line of its own.
- The words are at a heading's size, one sentence to a line; a longer
  translation wraps and the card grows, and nothing is made smaller.
- No number on the screen. The accessible name carries it: "Volume, 40
  percent", "Volume, sound off", "Volume, the sound is not working". The
  window's title is "Volume".
- Nothing on the bar is animated: nothing slides, flashes or fades in or
  out (ADR-0028).

**The new dependency: KDE's LayerShellQt, at run time only.**
- The bar uses its QML module, `org.kde.layershell`, and nothing else
  of it. Nothing is compiled against it, so no -devel is needed. The
  bar's QML modules skip Qt's import scan (`NO_IMPORT_SCAN`), which
  would look for a CMake target LayerShellQt does not ship and warn at
  every configure; with Fedora's shared Qt it links nothing anyway.
- Its licence is LGPL-2.1-only OR LGPL-3.0-only OR
  LicenseRef-KDE-Accepted-LGPL (`src/interfaces/window.cpp`).
- It is in the base because Plasma needs it: 6.8.3 on the kids' laptop,
  6.8.4 on the dev PC. Nothing is vendored, `NOTICE` is unchanged, and
  `build_files/packages.sh` adds nothing.
- The build stops with a sentence that names the package if the module
  is missing.
- `flock` (util-linux) and `timeout` (coreutils) are in every Fedora.

## Consequences

- A muted speaker comes back with the key a child tries first.
- Every press shows, at 0% and at 100% too, and whatever app is in
  front.
- The keys work without the bar: a bar that is missing or broken never
  stops the volume from changing.
- The logic is tested C++ and a short script tested with stand-ins.
- A second resident Qt program in every kiosk session: 15 MB
  proportional in the headless check below, 12 MB of it the bar's own,
  with only a test game sharing Qt with it. In the VM's kiosk it was
  35 MB proportional, 14 MB of it the bar's own (Record). It uses no CPU
  between presses.
- A bar that crashes stays gone until the next login, and each press
  then says so in the journal (`journalctl -t cairn-kiosk`).
- Presses of Up and Down that come while a change runs are dropped, so
  a held key steps at the speed the computer manages, and a quick second
  tap can be lost. A Mute waits its turn, so two quick taps both count.
- Mute acts on release, so it answers a moment later than Up and Down.
- Two seconds is #171's figure, and it suits a bar with no words. A
  beginning reader takes longer than that over "The sound is off.", and
  longer still over the words for a sound that is not working, the
  last of them the thing to do. Whether the bar should stay up longer
  when it has words is for child test 2 (entry 14) to show and for the
  maintainer to decide.
- The window's title and the accessible names are groundwork for
  Phase 3 (ADR-0008). The surface never has the focus, so no screen
  reader reads them; it would need the bar to announce each change, as
  Qt's `Accessible.announce()` does.
- Nothing shows between presses: a speaker muted at login still shows
  nothing until a key is pressed. A sign at the tiles, beside the
  battery, would close that gap. It is a question for the maintainer,
  apart from #171.
- Any program the child runs could write the file and show a false bar
  for two seconds. It could already change the volume itself.
- While the bar shows over a game, the game loses direct scan-out for
  those two seconds.
- With the helper's trace on, as every Cairn script has it, a held key
  writes about 300 to 400 lines a second to `journalctl -t cairn-kiosk`,
  most of them from presses that are dropped: measured with a stand-in
  `wpctl` that takes 50 ms a call, as the real one takes 40 to 80 ms on
  the dev PC. In the VM `wpctl` was quicker, no press was dropped, and a
  held Up wrote about 600 lines a second (Record). journald drops a
  unit's lines past 10,000 in 30 s, a limit it raises with the room the
  journal has left: by three or four times under its default cap of 4 GB,
  so 30,000 lines or more. At the VM's rate a key held for 30 s writes
  about 18,000, and stays under it.
- Large text (ADR-0008) is to come through `Tokens.textScale`, which
  each program sets in its own QML engine. The bar is a program of its
  own, so when large text is built, the bar must read the child's text
  scale itself, as the launcher will.
- Later uses: the brightness keys (#43) can write their own line to the
  same kind of file, and ADR-0034's warning over a game can use the
  same kind of surface.

## Checks on the kids' laptop

1. Over a full-screen Proton game, a ScummVM game and the tiles, each
   key shows the bar for about two seconds. The game keeps the keys:
   type straight after a press.
2. A click and a tap on the bar reach the game. A click from a virtual
   pointer did in the headless check; a tap on a touch screen was never
   tried.
3. Muted: the bar says "The sound is off." Down keeps it muted. Up
   turns the sound back on and steps up.
4. Up held from 0% stops at 100%, and the bar stays up while the key is
   held. Down held goes to 0%. Up at 100% and Down at 0% still show the
   bar; at 0% the speaker has no waves.
5. Mute held: one toggle, when the key comes up. Two quick taps of
   Mute: the sound goes off and comes back on.
6. Ctrl-Alt-Home leaves the bar running. Log out ends it
   (`pgrep -a cairn-volume`).
7. Memory: `grep -E 'Pss|Private' /proc/$(pgrep -x cairn-volume-ba)/smaps_rollup`.
   The process name is cut to 15 characters.
8. `pkill -x cairn-volume-ba`, then a key: the volume changes, and
   `journalctl -t cairn-kiosk` says no bar is running.
9. The bar's corners show the game behind them.
10. Headphones, HDMI and Bluetooth: the keys follow the default speaker.
11. `journalctl -b -t cairn-volume-bar` has none but these lines. The VM
    had none at all (Record). Qt writes the first two under the bar's
    name itself.
    - At each start, where xdg-desktop-portal is on the session bus,
      which it was not in the VM's kiosk:
      "Failed to register with host portal QDBusError(...)". Qt asks the
      portal to register the program by its desktop file, and the bar
      has none; nothing else depends on it. Seen in review on the dev
      PC with its own portal: "Could not register app ID: App info not
      found for ''".
    - If labwc goes before the bar: "The Wayland connection broke. Did
      the Wayland compositor die?" The bar then ends, as it should. Log
      out ends the two together (ADR-0021), and in the VM it left no
      such line.
    - Only if a second bar ever starts: "Another volume bar is already
      running in this session, so this one stops."
12. The words in the laptop's own font, Atkinson Hyperlegible Next, at
    its resolution: "The sound is off.", and "The sound is not working."
    over "Ask a grown-up.", each whole on one line at full size, inside
    the card. The dev PC has no copy of the font installed. To see the
    second, write an empty line as the helper does when wpctl gives no
    answer, from a root shell while the child's session runs:
    `printf '\n' > /run/user/<the child's uid>/cairn/volume-bar`.

## Record

2026-12-11, the dev PC, before any of this ran on the laptop: headless
labwc 0.20.2 with the pixman renderer, in a user namespace whose
`/dev/dri` was empty and whose NVIDIA device files were `/dev/null`.
The dev PC's NVIDIA GPU had hung earlier that day, and any program that
opened it hung too.
The dev PC has no Atkinson Hyperlegible Next, so this run drew the
words in its fallback font, Noto Sans.
labwc read Cairn's `rc.xml` and `autostart` as they are, and its
`environment` with one folder put first on `PATH`.
That folder held the branch's `cairn-volume`, a `cairn-volume-bar` that
ran the release build's bar, and a stand-in `wpctl` with a made-up
speaker.
The game was a Qt window that filled the screen: red, blue after the key
"a", yellow after a click.
Keys came from `wtype`, the click from a virtual pointer, the pictures
from `grim`, and 30 checks of their pixels passed.
In this set-up the first key a window gets from a new virtual device is
sometimes lost, bar or no bar, so a key that does nothing went first.
1. Up showed the bar at the bottom of the screen, over the game, within
   half a second. Its corners showed the game.
2. "a" typed while the bar showed reached the game, and a click in the
   middle of the bar reached the game under it.
3. The bar was gone 2.6 s after the key, and the game still had the
   keys.
4. Mute showed "The sound is off.", the cross and the faded fill. Down
   while muted stayed muted, one step shorter. Up turned the sound back
   on and stepped up.
5. Up held for 3 s went from 45% to 100% and stopped there: 60 presses,
   each shown. That stand-in answered at once, so no press was dropped.
   Down held for 4 s went to 0%. Up at 100% and Down at 0% still showed
   the bar.
6. Mute held for 1.5 s did nothing until it came up, then toggled once.
7. Over an X11 game under Xwayland the bar showed and went the same
   way. `wtype`'s keys never reached an X11 window in this set-up, bar
   or no bar, so the X11 game's keys were not checked then; the run
   after review below checked them.
8. With the bar killed, Up still changed the volume, and the helper
   wrote "No volume bar is running, so nothing shows the change." to
   labwc's output.
9. labwc logged each of the bar's surfaces as asking for no keyboard,
   and made a new one at each show.
10. The bar used 15 MB proportional, 12 MB of it its own, and 71 MB
    resident.

2026-12-11, after review, again on the dev PC and in the same kind of
namespace, also with no network: the branch's `cairn-volume` and the
release build of the bar as changed after review. labwc read Cairn's
`rc.xml` and `autostart` as they are, and `environment` with one folder
put first on `PATH`; it ran with an environment as clean as the
kiosk's, `XDG_CURRENT_DESKTOP=KDE` as `cairn.desktop` sets it, and a
session bus of its own with no services on it. The bar drew its words
in Atkinson Hyperlegible Next, from a copy of the image's font in a
local image layer. Keys came from one virtual keyboard with a `us`
keymap that stayed for the whole run, as a laptop's own does; `wtype`
makes a new virtual keyboard and keymap for each call, and that is why
a window could lose the first key from it. The stand-in `wpctl` took
50 ms a call, and 0.3 s for the Mute taps in 3. 45 checks of the
pictures and the logs passed.
1. Over a full-screen Wayland game and an X11 game under Xwayland,
   every key typed before, while and after the bar showed reached the
   game, the first one included, and a click on the bar reached the game
   under it. Neither game ever lost activation. labwc logged all 14 of
   the bar's surfaces as asking for no keyboard.
2. The card was 56 px tall, 115 px with "The sound is off." and 159 px
   with "The sound is not working." over "Ask a grown-up.", 48 px above
   the bottom edge, its corners showing the game.
3. Two Mute taps about 0.1 s apart toggled twice, and the sound ended
   as it began. A held Mute did nothing until it came up, then toggled
   once.
4. Up held for 3 s went from 45% to 100%: 60 presses, 16 of them run,
   the rest dropped. Down held for 6 s went from 100% to 0%: 133
   presses, 45 run. The helper's trace wrote about 300 to 400 lines a
   second meanwhile. At 0% the speaker had no waves.
5. With no answer from `wpctl`, the bar said "The sound is not working."
   and "Ask a grown-up." on lines of their own.
6. A second bar exited 0 within a second, with its one line. With the
   bar killed, Up still changed the volume, and the helper said no bar
   was running. A bar started again showed again, and ended with the
   session, with no bar left over.
7. The bar used 14 to 15 MB proportional, 12 MB of it its own, and 69
   to 72 MB resident, about the same after 73 presses as at the start.

Also after review, offscreen with that font: each sentence came out
whole on one line at 28 px, "The sound is not working." 313 px and "Ask
a grown-up." 196 px wide of the 364 px there is, and at a text scale of
1.5 at 42 px, 470 px and 294 px of 546 px. Before review the bar set
"The sound is not working. Ask a grown-up." at 23 px, on two lines that
split "Ask a" from "grown-up.".

2026-12-15, in the VM (cairn-min, 1280x800), on an image built from this
change at 2dc444d together with #336, #337 and #339: an L1 child's
session, with the real PipeWire and the VM's own sound card, and keys
from the VM's own keyboard.
What was tried passed.
Since then this change has altered only provisioning's own wrapper, two
tests and words: nothing the image installs.
1. Over the tiles, each key showed the bar, and it was gone three seconds
   after a single press. Muted at 55%, Down went to 50% and left the sound
   off, and Up turned it back on at 55%.
2. Up held for 4 s stopped at 100%, with the bar up all the while: 82
   presses, none dropped, and about 2,050 lines of the helper's trace.
   Mute held for 1.5 s did nothing until it came up, then toggled once.
3. The bar outlived three presses of Ctrl-Alt-Home, and Log out ended it
   (check 6).
4. It used 35 MB proportional, 14 MB of it its own, and 73 MB resident,
   and no whole second of CPU after about 100 shows (check 7).
5. With the bar killed, Down and Up still changed the volume, and
   `journalctl -t cairn-kiosk` said once for each press that no bar was
   running (check 8).
6. `journalctl -b -t cairn-volume-bar` had no line at all (check 11).
7. An empty line showed "The sound is not working." over "Ask a
   grown-up.", each whole on one line, in Atkinson Hyperlegible Next
   (check 12).

Not tried in the VM: a key pressed over a game, a click or a tap on the
bar, two quick taps, Down held or at 0%, the bar's corners over a game,
and any other speaker.
All twelve checks still wait for the laptop.

## Alternatives considered

- **A C++ helper, a local socket, and a bar started on demand.** It
  starts itself again after a crash, but brings a socket, a message
  format, clock stamps and a rule for starting.
- **A bar that listens to `pactl subscribe`.** It hears no change at 0%
  and 100%, shows changes no key made, and needs a resident `pactl`.
- **A second window in the launcher.** labwc's `-S` ends the session
  when the launcher ends, so a fault in the bar would end the child's
  session. With `QT_WAYLAND_SHELL_INTEGRATION=layer-shell`, as the login
  screen uses, every window of the process would be a layer surface.
- **A Qt program for each press.** 16 to 40 ms and 33 to 52 MB each
  time on the dev PC, up to 25 times a second while a key is held.
- **libpipewire or libpulse in C++.** There is no -devel for either.
- **labwc's own on-screen display.** It has none for the volume.
- **A notification server in the kiosk.** One more dependency, and a
  decision about what may draw over a game.

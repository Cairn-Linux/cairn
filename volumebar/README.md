# volumebar

The kiosk's volume bar (ADR-0064, #171). After each volume key a small
bar shows the volume for two seconds, over any app, a game that fills the
screen included.
It is a program of its own, `cairn-volume-bar`, not a window of the
launcher's: labwc ends the session when the launcher ends, so a fault in
the bar must not take the launcher with it.
labwc's `autostart` (`../session/labwc/autostart`) starts it once a
session, just after the launcher.

The volume keys run `../session/bin/cairn-volume`, which changes the
volume with `wpctl` and then writes wpctl's own answer, such as
`Volume: 0.42 [MUTED]`, into `$XDG_RUNTIME_DIR/cairn/volume-bar`.
The bar makes that file at start and holds a lock on it for as long as
it runs, so the helper writes only to a bar that is there, and a second
bar sees the lock and leaves.

- `src/`: `VolumeKeyWatch` hears each write; `VolumeReading` reads
  wpctl's line; `VolumeLook` decides what shows: how loud, whether the
  sound is off, whether any sound comes out, or that the sound is not
  working, for two seconds after each press. `VolumeBarStart` joins the
  watch to the look, and `main.cpp` runs it, then makes the window.
- `qml/`: `VolumeBar.qml` draws the bar: a speaker, with waves only while
  sound comes out and a cross while the sound is off or not working, a
  track whose fill is the level, faded while the sound is off, and the
  words when the sound is off or not working, one sentence to a line.
  `Main.qml` puts it on a wlr-layer-shell surface on the overlay layer,
  through KDE's LayerShellQt, which Plasma brings: labwc draws that layer
  above every window. The surface takes no key, click or tap, asks for
  nothing when it shows, and is gone while the bar is hidden.
- `bin/cairn-volume-bar.in`: the wrapper the image installs in
  `/usr/bin`, which labwc's `autostart` runs by name. It sends the bar's
  notes to the journal: `journalctl -t cairn-volume-bar`.
- `tests/`: all offscreen. wpctl's lines, the file and its lock (against
  a stand-in for the helper's lock, the system's own `flock`), the look
  and its two seconds, main's start, from a line in the file to the look
  that shows it, the drawing and the window's layer-shell settings (a
  Quick Test of its own, `tst_volumebar.qml`), and the wrapper CMake
  makes, with stand-ins.
- `i18n/volumebar_en.ts`: the English catalogue. Refresh it with
  `cmake --build --preset debug --target volumebar_lupdate`.

The bar draws with the CPU, so it opens no GPU, and it runs only under
Wayland; started anywhere else it says so in one line and stops.

## On the dev PC

A nested labwc started as in `../launcher/README.md` runs the
repository's `autostart` too, and finds no `cairn-volume-bar`, so it
prints "command not found"; the volume keys likewise find no
`cairn-volume`, and do nothing. To see the bar there, add
`-s ./build/debug/volumebar/cairn-volume-bar` to the nested command,
then, from another terminal, write a line as the helper would:

```sh
printf 'Volume: 0.42 [MUTED]\n' > "$XDG_RUNTIME_DIR/cairn/volume-bar"
```

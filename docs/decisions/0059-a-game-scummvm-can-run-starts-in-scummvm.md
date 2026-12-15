# ADR-0059: A game ScummVM can run starts in ScummVM

**Status:** proposed. It becomes accepted when checks V1 to V12 under
"Checks" have run in the cairn-min VM, on an image built with slices 2
to 10 under "Slices", and checks K1 to K5 have run on the kids' laptop,
and none of them overturns a bullet of the Decision. K1 to K3 ran on
the laptop on 2026-12-07 (Record). As proposed on 2026-11-20, this ADR
said the progress copy would rename a game's save files if K1 found
that Steam's name for the game differs from ScummVM's. K1 found five
such games. The Record lists what else the three checks changed.
**Date:** 2026-11-20
**Closes:** (none) — settles the choice ADR-0033 left to the maintainer,
Steam or native ScummVM (ADR-0033, Decision, the bullet "Routing every
shared game through Steam"): ScummVM. Part of ROADMAP P1-13. Addresses
#215 in part.
**Amends:** ADR-0033 (a games entry may carry a `scummvm_game` key
beside its Steam command, and kidscan runs ScummVM's detection on the
image); ADR-0041 (a ScummVM game is given without a copy, and every
Save, Look and first start after an image update brings each child's
list up to date); ADR-0038 (a build check of the image's ScummVM, and
two new pieces in the image, `cairn-scummvm` and
`cairn-games-catch-up.service`); ADR-0027 (a note only: the rule
stands, and the launcher knows two launch forms); ADR-0025 (a note
only: the launcher's `systemd-run` line gains one option). DESIGN
§8.2, §8.3, §8.4, §8.7 and §11 change in the same change.

## Context

The maintainer decided on 2026-11-20 (spelling tidied):

> I wanted to push our steam capabilities and make sure we can try the
> more difficult implementation. We should probably default to scummvm
> since it has better compatibility and just use other steam only games
> to test our proton functionality. The goal is to make it as easy as
> possible for parents who come from windows or mac and don't know how
> to troubleshoot these types of issues.

DESIGN §8.2 has said it from the start: a SCUMM game becomes a tile
that starts native ScummVM, with no Steam client on the child's side.
The build does not follow it. Every game starts through the child's own
Steam:

- The launcher takes a games entry only when its command is
  `steam -applaunch <appid>` (ADR-0033, Decision, the bullet "Game
  tiles come from the shared folder"; `launcher/src/GamesFile.cpp:24-34`).
- Cairn runs kidscan with `--no-scummvm` (the same bullet of ADR-0033;
  `guardian/src/CatalogueRefresh.cpp:49`;
  `provision/cairn-provision.sh:902`).
- ADR-0033 left the choice to the maintainer before acceptance.

### What Steam for every game costs

Steam stands between a child's tap and every game. Much of the
launcher exists only to wait for it or to explain it:

- Steam must start at login, and takes about a gigabyte of memory
  (ADR-0027). Its own start took 10 to 14 s in the VM (ADR-0057,
  Record).
- The launcher waits up to two minutes while Steam starts (ADR-0029),
  and up to ten while Steam gets a game ready (ADR-0036). It starts a
  stalled Steam again on a new child's first game (ADR-0036, #206). It
  sends a tap again after Steam updates itself, and hides Steam's
  updater (ADR-0037). It ends a launch from Steam's log (ADR-0057).
- The grown-up screen has lines only Steam needs: log out and back in
  (ADR-0045), Steam's cloud question while offline (ADR-0045, #211),
  and a sign-in that was turned down (ADR-0049).
- A new child's Steam must be signed in once, from a grown-up's login,
  before any game can be copied to them (ADR-0032, ADR-0049; the copy
  step's `no-library`, ADR-0041). Steam's tools are copied with each
  child's games (ADR-0046). A grown-up updates a child's Steam out of
  sight (ADR-0048).
- Siblings who share one Steam account share their saves: Steam Cloud
  carries one child's newest save into the other's copy (ADR-0033,
  Consequences).
- Some storybook games open in a small window because Steam starts
  them from the wrong folder (#184).

When any of this goes wrong, the fix is in Steam's own windows. The
kiosk hides those from the child, and a parent who comes from Windows
or a Mac does not know them.

For 11 of the family's games, the nine Putt-Putt games other than
Pep's Birthday Surprise and the two Big Thinkers games, Steam adds
nothing the game needs. Steam starts a copy of ScummVM bundled inside
each game, 1.7.0, or 2.0.0 for Saves the Zoo
(`docs/research/shared-steam-library.md:441-446`).

### What is already known to work

- On 2026-09-30, in the VM, kidscan sent Putt-Putt Joins the Parade to
  native ScummVM; which version was not written down. Its tile opened
  the game fullscreen with no Steam client, and Super+Q went back to the
  tiles (ADR-0024, Consequences). Ctrl-Alt-Home ended it in its own
  scope (ADR-0025).
- The launcher already takes its plain path for any command that is
  not `steam -applaunch`, as it does for Tux Paint
  (`launcher/src/SteamGameWait.cpp:22-43`).
- The image installs Fedora's ScummVM, 2.9.1-5 on Fedora 45, at
  `/usr/bin/scummvm` (`build_files/packages.sh:14,30`; sources at the
  end).
- kidscan already writes a native ScummVM entry when ScummVM recognises
  a game (`tools/kidscan/kidscan.py:393-447`).

### Which of the family's 25 games ScummVM can run

From ScummVM's compatibility list and source (2.9.1 and 2026.4.0) and
Steam's store data, read on 2026-11-20 (Sources, at the end):

- **11 SCUMM games**, all from Humongous, use ScummVM's SCUMM engine,
  rated Excellent: the nine Putt-Putt games other than Pep's Birthday
  Surprise, and the two Big Thinkers games. Only Joins the Parade has
  been seen in native ScummVM on Cairn. The image's ScummVM recognises
  all 11 in the laptop's family folder (check K3, in the Record).
- **13 storybook games** (the Living Books and D.W.). ScummVM's
  compatibility list has nine of them under its Mohawk engine, each
  rated Good. But ScummVM recognises such a game only by the exact
  checksums of its files, so the list does not say which Steam
  editions it knows. Check K3 found that 2.9.1 names 11 of the 13 at
  the top of their folders (Record). Eight of them are on the list.
  Three are not: Reading Race, Computer Adventure and Maggie's
  Farmyard Adventure. ScummVM marks those three unstable, and the 2.0
  editions of Arthur's Birthday and Just Grandma and Me too. The ninth
  game on the list is The Tortoise and the Hare. 2.9.1 does not know
  the file at the top of its folder, which 2026.1.0 does, and names
  the game only inside a subfolder. D.W. The Picky Eater needs an
  engine 2.9.1 does not have.
- **Pep's Birthday Surprise**, a Putt-Putt game too, uses another
  engine. ScummVM cannot run it.
- Steam's store data lists eight of the storybook games, and Pep's, as
  Windows-only: Pep's Birthday Surprise (294700), Arthur's Birthday
  (2471140), Arthur's Reading Race (2471160), Arthur's Computer
  Adventure (2471170), D.W. The Picky Eater (2742020), The Tortoise and
  the Hare (2785120), The Berenstain Bears In the Dark (3319650), Just
  Grandma and Me (3853780) and Maggie's Farmyard Adventure (3996530).
  So Steam runs nine of the 25 through Proton today. The other five
  storybook games run a ScummVM that ZOOM bundled with them.

ScummVM asks a question before a game it marks unstable, and its
detection has a few other habits that shape the rules under Decision.
They are in the appendix, "What ScummVM's source shows", with the
source lines for the claims about ScummVM below.

### Where the children's progress is

- In each of the 11 SCUMM games, each child's progress is in their own
  Steam copy, in the game's `Saves` folder. The games save through
  their own save screens, into files named after the game's section
  in ScummVM's settings, for example `puttputt-puttputt.sg7`
  (`docs/research/shared-steam-library.md:452-458`). ScummVM's own menu
  cannot save in these games.
- In the shared era, the family folder's own `Saves` held one child's
  saves (`shared-steam-library.md:447-451`). Each child's copy was made
  from that folder, and the copy step leaves out only
  `steam_autocloud.vdf`. So a child's copy may hold a sibling's old
  save.
- The game writes those files, not ScummVM. So a file written by native
  ScummVM 2.9.1 probably loads in the bundled 1.7.0 too, and the other
  way round, once it has the name the other one looks for. This is
  unconfirmed; check V6 tries both directions.
- ScummVM's storybook engine saves nothing. Pep's saves in its own
  `SaveGames` folder, and Pep's stays on Steam.
- ScummVM can lose track of a game's saves, by giving the game a new
  name or by taking its save folder from elsewhere. The appendix says
  how, and "How a ScummVM tile starts" avoids both.

### What ScummVM's own windows reach

F5 in one of the 11 SCUMM games opens ScummVM's menu. The kiosk keeps
Ctrl+F5 from every app, but not plain F5 (#215). The menu's Return to
Launcher shows ScummVM's own game list (ADR-0041, Consequences, "Known
limit: the list holds only at L1 and L2"). So does an error, once the
child presses its box. From that list a child could start another
game, add one through a file chooser, or press buttons that reach the
internet. ScummVM's window title says where it is: the game's name from
just before the game starts, and ScummVM's own name in its list. The
appendix has the details.

Today ScummVM's settings live inside each game's Steam folder. With
native ScummVM, Cairn writes them.

### What a rollback would meet

DESIGN §10 calls rollback "a documented, supported, one-command parent
operation". An older launcher takes only `steam -applaunch` entries,
and an older Family finds a game's app id only there
(`guardian/src/GameCatalogue.cpp:32-43`). A Save in an older Family
drops an entry without an app id and does not count it as removed
(`guardian/src/ChildGameList.cpp:47-48`). So an entry whose command is
anything else would lose its tile after a rollback, and the next Save
would take it off the child's list for good.

An older Family also makes the full games list again at every Save and
every Look, with `--no-scummvm` (`guardian/src/GamesSave.cpp:78-79`;
`guardian/src/CatalogueRefresh.cpp:46-66`). That list has a plain
Steam entry for every game, and its top-level `scummvm` is `null`
(`tools/kidscan/README.md`, "Contract"). A Save gives each child it
names that list's entry for every game they keep that is still on it
(`guardian/src/ChildGameList.cpp:55`). So after a rollback a Save or a
Look leaves no ScummVM entry in the full list, and a Save turns those
of each child it names into plain Steam entries.

## Decision

**A game that the image's ScummVM recognises, and starts without
stopping to ask, starts in that ScummVM straight from its tile. It
reads the game from the family folder, and Steam plays no part. Every
other game starts through the child's own Steam, as today. The
parent's steps do not change, and nothing new needs pressing after an
update. Each child's progress in a ScummVM game is kept in their own
home. What they made in their Steam copy is copied there the first
time, and the Steam copy is left as it is. When ScummVM leaves the game
for its own windows, the launcher ends it.**

### Which games start in ScummVM

- kidscan decides, when the family's full games list is made: at each
  Save and each Look for new games on Family's Games page
  (`cairn-family save-games`, ADR-0041), at the first start after an
  image update, at any start where that list was made without ScummVM
  (below), and in the family's set-up (`make_game_tiles`).
- It runs the image's ScummVM, `/usr/bin/scummvm --detect --path=<game
  folder>`, once for each game in
  `/var/lib/cairn/steam-library/steamapps/common`, as it does today.
- A game gets a ScummVM entry when all of these hold:
  - ScummVM names exactly one game at the top of its folder. Two or
    more, such as a demo beside the game, give the Steam entry. K3 met
    this with two storybook games, which got two answers each (Record).
  - ScummVM starts that game without a question. That is every game of
    the SCUMM engine, and a storybook game only when its ScummVM id is
    on kidscan's short list of games whose Steam edition was seen
    starting cleanly in the image's ScummVM. The list starts empty. A
    game joins it in its own change, after a check (What comes later).
  - Its id is not on kidscan's list of games that stay on Steam. That
    list starts with the four SCUMM games with network play:
    `football`, `baseball2001`, `football2002` and `moonbase`. A game
    leaves it only after a look at its network play under #36.
  - Its ScummVM id and folder name pass the rules under "What the
    games file says".
  - Neither `steamapps/common` nor the game's folder is a link.
- Any other game gets the Steam entry it gets today.
- So of the family's 25 games, the 11 SCUMM games start in ScummVM.
  Check K3 found that the image's ScummVM names each of them at the top
  of its folder, one game each (Record). The 13 storybook games and
  Pep's stay on Steam, nine of them through Proton.
- The short list is what keeps the storybook games on Steam. In K3
  ScummVM named 11 of them too, at least four in editions it marks
  unstable, and its detection does not say which games it would ask
  about (appendix). So "every game ScummVM detects" cannot be the rule.

### A game never goes back to Steam by itself

A detection can fail or find nothing for reasons that say nothing
about the game. A game that went back to Steam would put the child back
on their old Steam progress, and anything saved there would be left
behind when it came back. So, in the run Cairn makes:

- kidscan reads the list it wrote last. A game that had a ScummVM entry
  there keeps it, with the same id and folder, while its manifest and
  folder are still there and its id is not on the stay-on-Steam list,
  whatever this run's detection said: found nothing, timed out, crashed
  or exited non-zero.
- A game new to the list whose detection fails gets the Steam entry,
  with a warning. It has no ScummVM progress to leave behind, and a
  later run moves it to ScummVM once the detection works, which copies
  its Steam progress over. One case differs: after a rollback, a Save
  or a Look in an older Family writes the list again without ScummVM
  entries, so a game that was in ScummVM looks new to the next run
  (Known limits).
- When the last list is there but cannot be read, kidscan ends with an
  error. So does a run that passes its time limit. Family then keeps
  the full games list it had, as it already does when kidscan fails
  (`guardian/src/CatalogueRefresh.cpp:46-57`), and its window says the
  list could not be made (#227). Provisioning keeps its file too
  (`provision/cairn-provision.sh:902-907`).
- One game that makes ScummVM fail at every Look therefore never stops
  the list for the other games.
- There is no fallback to `--no-scummvm` on a computer where this runs.
  If `systemd-run` cannot start the detection, the run fails, and the
  old list stays.
- Family never turns a child's ScummVM entry into a Steam entry. If the
  full list ever asks for that, the child keeps the ScummVM entry and
  the journal gets a line.
- A game leaves ScummVM only when its id joins the stay-on-Steam list,
  in an image change of its own that also says what happens to its
  saves. That change also lifts Family's refusal for that game's id, so
  each child's entry for it can become a Steam entry again.

### The detection runs as a throwaway user

- kidscan runs through `systemd-run --wait --pipe` with
  `DynamicUser=yes`, no network, no home, a private `/tmp`, `HOME=/tmp`
  and a time limit. ScummVM parses game files that any Guardian's Steam
  can write, and parsing them as root would be new risk.
- The run starts kidscan itself, not a shell that starts it. On the
  laptop kidscan's two runs left nothing behind. Two hand-written runs
  that put a shell in the same kind of unit each left their private
  `/tmp` folder in the computer's `/tmp`: SELinux kept systemd from
  deleting what the run had written there (Record). So V2 also looks
  for a folder left in `/tmp`, and writes down the SELinux type the
  unit's programs run as.
- kidscan names `/usr/bin/scummvm`; it does not look ScummVM up on
  `PATH`. It runs ScummVM from `/`, never from a game's folder: Fedora's
  build loads `lib*.so` files from its working folder and `./plugins`
  (2.9.1 `base/plugins.cpp:186-203`).
- Fedora's build loads every engine before each detection
  (`base/main.cpp:498-500`), so a Look takes one ScummVM start per
  game. Check K3 timed it on the laptop: about 0.6 s for each game,
  and 15.0 to 16.4 s for all 25 (Record). That is short enough for the
  places the Decision gives it: a Save, a Look, the family's set-up and
  the catch-up at a start. It is too long for a child's login or
  tap, and it never runs there. The run gets its own time limit, which
  is not set yet: at the laptop's speed, the two minutes Family gives
  other tools (`guardian/src/SystemTool.cpp:10`) would cover about 190
  games.
- The Games page's look at the Guardian's own Steam runs no ScummVM,
  and does not change. Today Family's own code names the games there
  (`guardian/src/OwnSteamGames.cpp`). ADR-0042's planned list of them
  runs kidscan as the Guardian with `--no-scummvm`.

### What the games file says

A ScummVM entry keeps the Steam command, so that an older launcher and
an older Family, after a rollback, still see the Steam game it was. Its
`engine` is `scummvm`, as kidscan already writes for a game ScummVM
runs; no reader looks at `engine` today. It adds one key,
`scummvm_game` (a proposed name). It is not the manifest's top-level
`scummvm`, which names the ScummVM program kidscan used.

```json
{
  "id": "steam-283920",
  "title": "Putt-Putt Joins the Parade",
  "category": "games",
  "engine": "scummvm",
  "exec": ["steam", "-applaunch", "283920"],
  "source": {"store": "steam", "appid": "283920"},
  "needs_steam_running": false,
  "scummvm_game": {"target": "scumm:puttputt", "folder": "Putt-Putt 1"}
}
```

- `id` stays `steam-<appid>`, as for a Steam entry, so it does not
  change when a game moves to ScummVM. The entry is the one game in its
  Steam app. No reader looks at `id` today.
- `needs_steam_running` is `false`, since the new launcher starts the
  game without Steam. No reader looks at it today: the launcher decides
  Steam at login from the tiles it built (ADR-0027).
- `target` is ScummVM's id for the game, as kidscan calls it: an engine
  id, a colon and a game id. The engine id is lowercase letters and
  digits, 1 to 32 long. The game id is letters and digits, 1 to 64
  long, and starts with a letter. So it never begins with `-`, which
  ScummVM would read as an option. Its capitals are kept as detection
  gives them: one of the family's games is `PuttTime` (Record). The
  game id names the child's save folder and begins each save file's
  name, so no reader or writer of the key puts it in lower case.
- `folder` is one folder name inside `steamapps/common`, by kidscan's
  rule (`tools/kidscan/kidscan.py:176-184`). It also has no control
  character and no space at either end, and does not start with `xn--`
  in any case. It is written into ScummVM's settings file, where a line
  break would add a setting and ScummVM trims spaces. ScummVM decodes a
  path part that starts with `xn--` as punycode (2.9.1
  `common/path.cpp:1140-1165`), so it could open a folder other than
  the one checked.
- The app id comes from `exec`, as today. No reader's app-id rule
  changes.
- The new launcher makes a ScummVM tile from an entry with a
  `scummvm_game` key that passes, `engine` `scummvm`, and the Steam
  command. It never takes a program or an option from the file. An
  entry whose key does not pass is left out with a sentence in the
  journal.
- The file stays version 1, since a reader may ignore the new key
  (`tools/kidscan/README.md`, "Contract"). A reader that does not know
  the key sees a Steam game.
- Readers: the launcher's `GamesFile` and Family read the key, through
  one rule in a small library both link. The picture step needs no
  change. kidscan writes the key only for an entry that passes. The
  round-trip test feeds kidscan's output to each of them.
- Slice 7 adds the key, and the `id` and `needs_steam_running` of such
  an entry, to the contract in `tools/kidscan/README.md`.

### How a ScummVM tile starts

From a ScummVM entry the launcher builds the tile's command itself:

```
/usr/libexec/cairn/cairn-scummvm scumm:puttputt "Putt-Putt 1"
```

The program's path is compiled into the launcher. On a computer set up
by hand it is `/usr/local/libexec/cairn`, and provisioning installs the
program there beside the launcher. `cairn-scummvm` (a proposed name) is
a small C++ program that runs as the child, inside the tile's scope
(ADR-0025). It:

1. Changes to `/`, so ScummVM never loads code from a folder someone
   else can write.
2. Checks both words again, by the same rules.
3. Finds the game's folder under the family folder's `steamapps`, a
   path compiled in, one part at a time: `steamapps`, `common` and the
   game's folder must each be a folder and not a link.
4. Takes the child's home from the account database, never from
   `$HOME`, and makes the child's save folder for the game (below).
5. The first time, copies the child's progress from their Steam copy
   (below). If that copy fails, it stops here.
6. Writes the child's ScummVM settings file afresh.
7. Takes `SCUMMVM_SAVEPATH` out of its environment, since it would win
   over the save folder in the settings (appendix), and replaces itself
   with `/usr/bin/scummvm --config=<settings file> puttputt`.

ScummVM is started by the plain game id, and the settings file has a
section of that name. So the name never drifts to `<id>-1`. The
section's name also begins each save file's name, which is why the
progress copy renames some files ("Progress made in Steam comes
along"). Because the settings file is written afresh, nothing a child
changed in ScummVM's own windows lasts to the next start. Nor does
anything a game itself wrote into the settings. Whether a child would
miss any of that is not known, and slice 0 looks (Record). The file is
`~/.local/share/cairn/scummvm.ini` (a proposed name). For ada on the
image, whose home is `/var/home/ada`:

```ini
[scummvm]
fullscreen=true
confirm_exit=false
gui_return_to_launcher_at_exit=false
gui_browser_native=false

[keymapper]
keymap_global_MENU=
keymap_global_DEBUGGER=
keymap_global_MUTE=
keymap_sdl-graphics_FULS=
keymap_sdl-graphics_STCH=
keymap_sdl-graphics_ASPT=
keymap_sdl-graphics_FILT=

[puttputt]
gameid=puttputt
engineid=scumm
path=/var/lib/cairn/steam-library/steamapps/common/Putt-Putt 1
savepath=/var/home/ada/.local/share/cairn/saves/puttputt
keymap_engine-default_MENU=
```

- The key names are ScummVM 2.9.1's (`default-events.cpp:335-380`;
  `backends/graphics/sdl/sdl-graphics.cpp:482-525`). Alt+Enter would
  leave fullscreen and leave a small window, as in #184. Check V7 tries
  each key.
- When a check fails, `cairn-scummvm` writes one sentence for the
  journal and ends. No window came, so the launcher shows the grown-up
  screen, as for any launch that shows nothing (ADR-0030).
- After that the launcher treats ScummVM as it treats Tux Paint: the
  same grace, the same window rules (ADR-0026), Super+Q and
  Ctrl-Alt-Home. None of Steam's waits apply.
- At login the launcher leaves out a ScummVM tile whose folder is not
  there, with a sentence in the journal. A child never sees a tile for
  a game that is no longer on the computer. A folder that goes during
  the session ends on the grown-up screen at the tap.
- The Terminal's `open` starts the same command, since its doors come
  from the tiles.
- The launcher starts a tile's command, and the Terminal's, through
  `systemd-run` (ADR-0025). Unless it is told not to, `systemd-run`
  replaces a word that is `$NAME`, and `${NAME}` anywhere in a word,
  with the value of that environment variable (Record). A game's
  folder name may hold a dollar sign. So the launcher's line gets
  `--expand-environment=no`, which Family's jobs already pass
  (`guardian/src/SystemJob.cpp:41`), and the folder name reaches
  `cairn-scummvm` as the entry has it. The launcher builds that line
  in one place for every tile (`launcher/src/AppScope.cpp:11-14`), so
  Tux Paint, GCompris and a Steam tile get the option too. No tile's
  command holds a dollar sign today, so nothing changes for them.

### The launcher ends ScummVM when it leaves the game

- The launcher watches the title of a ScummVM tile's window. When the
  title goes back to ScummVM's own name after it was the game's, ScummVM
  has left the game for its own list: Return to Launcher, or an error
  while the game ran. The launcher ends the tile's scope and shows the
  grown-up screen, as for any launch that went wrong.
- An error while the game ran shows ScummVM's error box first, and the
  title keeps the game's name while the box is up. So the launcher ends
  ScummVM only once the child presses the box. Until then the box stays
  (Known limits). Ctrl-Alt-Home ends it meanwhile, and V8 tries
  Super+Q.
- When the title is still ScummVM's own name a few seconds after the
  window opened, ScummVM stopped before the game: an error box, then
  its list. The launcher does the same, even with the box still up.
  Slice 0 measures the wait.
- So a child never stays in ScummVM's game list, its Add Game, its
  Options or its downloads. They may see its list for a short time
  first, and it takes presses then (Known limits).
- Whether the compositor passes a title change for ScummVM's window,
  X11 or Wayland, is checked in slice 0.

### Where the game is read from

- From the family folder, as it is. Native ScummVM writes nothing next
  to a game's files. The SCUMM engine writes only to the save folder,
  and the storybook engine writes nothing. Its other files, settings
  and logs, go to the child's home (ScummVM 2.9.1's source).
- Every child can already read every file there (ADR-0042, lines
  182-183). No child can write there
  (`system_files/usr/lib/tmpfiles.d/cairn.conf:14-17`). So no child can
  read anything new.
- A ScummVM game needs no copy in the child's Steam, and Save makes
  none.

### Where a child's progress goes

- To `~/.local/share/cairn/saves/<game id>/` (a proposed name), one
  folder per game, mode 0700, in the child's home. `cairn-scummvm`
  makes it, as the child.
- Not ScummVM's own default, which mixes every game's files. On the
  laptop that would be the `~/.scummvm` folder already in every home,
  which holds only a log (check K1; appendix).
- One folder per game keeps the once-only copy simple. It also makes
  "start this game over" possible later.
- `/home` is not rolled back (DESIGN §4.6). The progress is not in
  Steam Cloud. A reset of a child's account keeps it, as it keeps their
  creations (DESIGN §11, changed in this change).

### Progress made in Steam comes along

The first time a child starts a game this way, `cairn-scummvm` copies
the files in their own Steam copy's `Saves` folder:

- From `~/.local/share/Steam/steamapps/common/<folder>/Saves`, the
  child's own library (`provision/cairn-copy-games.py:96`), only when
  it is a real folder, not a link.
- Only regular files directly inside it, found without following a
  link. Not a name that starts with `.`, not `steam_autocloud.vdf`,
  which is Steam Cloud's marker and not a save (ADR-0033, #250), and
  nothing over 64 MiB.
- It never overwrites a file in the save folder. Each file goes to a
  temporary name with the source's modification time, then into place
  without replacing anything.
- It never changes, moves or deletes anything in the Steam copy.
- When every file is copied or already there, it writes a marker,
  `.from-steam`, saying where the files came from and how many. With
  the marker there it never copies again. So files that Steam Cloud
  brings into the old copy later, possibly a sibling's, are never
  pulled in.
- **A copy that fails stops the game.** On a full disk, or with a file
  it cannot read, `cairn-scummvm` leaves no marker, writes one journal
  sentence naming the Steam folder, and ends, so the grown-up screen
  shows. Otherwise a child who saw no progress would start again, the
  new save would take the old file's name, and every later copy would
  skip the old file. The next start tries again and skips the files
  already there.
- For five games the copy changes the first part of each file's name,
  its prefix, by the table under this list. Every other file keeps its
  name.
- Nothing in this change deletes a child's Steam copy of a ScummVM
  game. It is the backup of their old progress. A reset of the child's
  account (P1-8) removes it with the rest of their home, and keeps the
  save folder (DESIGN §11). A reflink copy takes no extra disk while it
  matches the family folder's (ADR-0033). Once the Guardian's Steam
  updates the family folder's copy, the child's old copy takes its own
  space.

The prefix is the name of the game's section in the settings of the
ScummVM that wrote the file, then a hyphen (appendix). `cairn-scummvm`
names the section by ScummVM's game id. Check K1 read the section
names in Steam's settings for all 11 games (Record). Six are the id.
Five are not, and the copy gives those games' files the prefix that,
by 2.9.1's source, the image's ScummVM asks for:

| Game | Old prefix, from Steam's settings | New prefix |
|---|---|---|
| Putt-Putt and Pep's Dog on a Stick | `puttdog-` | `dog-` |
| Putt-Putt and Pep's Balloon-o-Rama | `puttballoon-` | `balloon-` |
| Big Thinkers Kindergarten | `thinkerk-us-` | `thinkerk-` |
| Big Thinkers 1st Grade | `thinker1-us-` | `thinker1-` |
| Putt-Putt Travels Through Time | `putttime-` | `PuttTime-` |

- Only the prefix changes. The rest of the name is kept byte for byte.
  In the Big Thinkers games it holds a player's name.
- A file whose name does not have its game's old prefix keeps its
  name. So does every file of a game that is not in the table.
- In the Big Thinkers rows the new prefix is the beginning of the old
  one. So the copy tests for the old prefix, and never takes a file as
  renamed already because its name begins with the new one.
- The rule that nothing is overwritten holds for the new name.
- The last row differs in capitals only. By 2.9.1's source, ScummVM
  finds a save file whatever the case of its name (appendix), so that
  row may not be needed. It keeps the names exact.
- Each old prefix is the section's name in Steam's settings. Save
  files that carry it are on the laptop for three of the five games.
  Balloon-o-Rama and Travels Through Time have no save file there.
  The new prefixes follow from 2.9.1's source. No renamed file has
  been tried in the image's ScummVM yet: slice 0 tries one by hand,
  and V6 and K4 check it.
- The table covers the family's 11 games. What Steam's settings call
  any other SCUMM game is not known (Record). Until such a game has a
  row, its files keep their names, and a child's Steam progress in it
  may not show (Known limits). The marker is written all the same. A
  game whose names are right already needs the marker too, and six of
  the 11 are such games. For a game outside the table the copy cannot
  always tell right names from wrong ones: a wrong name can begin with
  the right prefix, as `thinkerk-us-` begins with `thinkerk-`. So a
  row that comes later is not applied by itself. The change that adds
  a row also says how a child who has already started the game gets
  the old files under their new names, never over a file the child has
  made since.

### Steam at login

The rule stays: Steam starts at login only for a child with a Steam
tile (ADR-0027). A ScummVM tile is not one, and
`launcher/tests/tst_steamatlogin.cpp:32-35` already checks it. A child
whose games all start in ScummVM never starts Steam.

### The parent's steps

- They stay the same: install the game in their own Steam, pick it for
  a child on the Games page, and Save (ADR-0041, ADR-0042). Save still
  moves a picked game into the family folder.
- For a ScummVM game, Save copies nothing to the child. So it is given
  even when the child's Steam was never signed in. The page's rules for
  a logged-in child stay as they are.
- The Games page says it: a ScummVM game's card says it plays without
  Steam and that its progress is kept on this computer only, and the
  Save's window says such a game was given, not copied (slice 8 has the
  proposed sentences).
- Pictures still come from the Guardian's Steam by app id, for both
  kinds of game (ADR-0035, ADR-0047).

### Lists catch up by themselves

- Each child's list keeps the form each game had when it was saved. A
  Save rewrites only the children it names, and a Look writes no list
  (ADR-0041).
- From this change, every Save and every Look also brings each child's
  list up to date. Each game already on it takes its entry from the
  full games list as it is now. No game is added and none is taken
  away.
- After an image update the computer does the same once by itself, at
  its first start, with no parent: the root side of a Look, without
  pictures, which keeps the pictures already there. A stamp in
  `/var/lib/cairn` names the image it last ran for (proposal: the
  booted image's digest, since `IMAGE_VERSION` is set only when the
  build is given one, ROADMAP P1-3). It takes the Save's lock, so it
  never runs beside a Save. A child already logged in sees the change
  at their next login.
- The stamp alone would miss one case. An image without this change
  leaves the stamp as it is, and a Save in its Family gives the
  children it names plain Steam entries ("What a rollback would
  meet"). After a rollback and a return to the same image, the stamp
  would say there is nothing to do, and those children's tiles would
  go on starting Steam. So from slice 10 the catch-up also runs at any
  start where the full games list was made without ScummVM, whatever
  the stamp says. The sign is the list's top-level `scummvm`. It is
  `null` in a list made with `--no-scummvm`, as an older Family's is,
  and it names the ScummVM program in every list Cairn's own run makes
  from slice 10. So the sign is gone as soon as the full list is
  written again. A run the sign starts therefore takes the stamp away
  first, so that a run cut off before every child's list is written
  starts again at the next start.
- So a parent never presses Look because of an update, now or when a
  later change moves a storybook game to ScummVM.
- On the image, a child reads their own list
  (`launcher/bin/cairn-launcher.in:13-15`). On a computer set up by
  hand, every child reads the full list
  (`provision/cairn-provision.sh:449`), so the next provisioning run or
  Look changes every child at once. The kids' laptop has run the image,
  with Family, since 2026-11-04. Its move followed the steps in
  `provision/README.md`, "What the kids' laptop's move will need",
  which remove provisioning's launcher and give each child their own
  list. Check K1 found both done (Record).

### Where it applies

The image, and a computer set up by hand once provisioning's
`make_game_tiles` changes. It covers the tiles at levels 1 and 2.
Levels 3 and 4 reach games another way (#107).

### Slices

Each slice is one pull request with its own tests and bookkeeping.
Three rules set the order:

- The launcher and Family read the `scummvm_game` key before anything
  Cairn runs writes it. An older reader still sees a Steam game, so no
  Save can drop it.
- The progress copy, and the end of ScummVM's own list, come before the
  switch.
- The lists catch up by themselves after an image update before the
  switch turns on, so the switch needs no parent step.

So slices 1 to 9 change nothing a child or a parent sees. Slice 10 is
the switch. Names marked "proposed" stay proposals until this ADR is
accepted.

0. **Checks before any code** (not a pull request). On the kids'
   laptop: K1 to K3, which ran on 2026-12-07 (Record). One read-only
   look there is still to do: which lines of the SCUMM games' settings
   files differ in an account's copy (Record). In cairn-min, by hand
   as ada, all still to do:
   - whether ScummVM starts a game by a section that holds only
     `gameid`, `engineid`, `path` and `savepath`;
   - whether a save file from Steam's copy of a Big Thinkers game,
     renamed by the table under "Progress made in Steam comes along",
     shows its player in the game started that way;
   - which keys a game adds to its section of the settings while it is
     played, and whether a child would miss any of them at the next
     start;
   - which window Fedora's build opens, X11 or Wayland, and whether
     labwc's `scummvm` rule matches it;
   - whether the compositor passes the title change when ScummVM goes
     from the game to its own list;
   - how long the title keeps ScummVM's own name before the game's,
     and whether it ever changes with a data file moved aside;
   - whether the emptied keys in the settings parse and take the keys
     away;
   - whether `systemd-run --user --scope --expand-environment=no`
     hands a word with a dollar sign to the program unchanged.

   The results, with what was read for this ADR (the appendix), go in
   a research note (proposed `docs/research/native-scummvm.md`). If a
   game keeps something in the settings that a child would miss, this
   ADR says what `cairn-scummvm` keeps and what the progress copy
   brings before slices 3 and 4 are built.
1. **The decision, in words.** This ADR as proposed, DESIGN §8.2, §8.3,
   §8.4, §8.7 and §11, the notes in ADR-0025, ADR-0027, ADR-0033,
   ADR-0038 and ADR-0041, and ROADMAP. Nothing is built.
2. **The image checks its ScummVM.** A build check stops the image when
   `/usr/bin/scummvm` is missing or not the `scummvm` package's, is
   older than 2.9.1, or `--list-engines` does not name `scumm` and
   `mohawk`. It runs ScummVM with SDL's dummy drivers
   (`tools/kidscan/kidscan.py:338-342`) and `HOME=/tmp`, which the
   checks' `RUN` mounts as a tmpfs. If slice 0 found a Wayland window,
   labwc's `scummvm` rule gains a match for it.
3. **The shared rule, and `cairn-scummvm`.** A new top-level folder,
   `scummvm/` (proposed), as `accounts/` is for accounts. It holds a
   static library with the rule for the `scummvm_game` key, which the
   launcher and Family both link, and the program a ScummVM tile runs:
   steps 1 to 4, 6 and 7 under "How a ScummVM tile starts", without the
   progress copy. Proposed classes: `ScummVMKey`, `GameFolder`,
   `SaveFolder` and `ScummVMSettings`. Provisioning installs the program
   beside the launcher (`provision/cairn-provision.sh:434-458`). Its
   test runs it against a stand-in ScummVM that prints its arguments,
   its environment and its working folder.
4. **Progress made in Steam comes along.** Step 5, by the rules under
   "Progress made in Steam comes along", in a proposed `SaveCarryOver`
   class. It renames five games' files as it copies them, by the table
   there. Its tests cover every row, a file that does not have the old
   prefix, and a game that is not in the table: its files keep their
   names, and its marker is written.
5. **The launcher reads the key.** `GamesFile` builds a ScummVM tile's
   command from a key that passes. It leaves out, with a journal
   sentence, a key that does not pass and a folder that is not there at
   login. `AppScope` gives `systemd-run` `--expand-environment=no`
   ("How a ScummVM tile starts"), and its test has the option on the
   line.
6. **The launcher ends ScummVM when it leaves the game.**
   `ForeignToplevel` and `ForeignToplevelList` pass on a title that
   changes after the window opened. A proposed `ScummVMWatch` holds the
   rule, as a pure function of the titles seen and the time since the
   window opened. ScummVM's own name starts with `ScummVM ` (2.9.1
   `base/version.cpp:80`). Only a ScummVM tile is watched.
7. **kidscan writes the key, and Family reads it.** kidscan gains
   Cairn's rules behind one option (proposed `--cairn`), and reads its
   last list with `--previous`, so its output for other uses does not
   change. With `--no-scummvm` its output stays byte for byte what it
   is today. It runs ScummVM from `/`. It writes each game id with the
   capitals detection gave it, and a test has `PuttTime`. Family learns
   which entries are ScummVM games through the shared rule. The
   round-trip test feeds a `--cairn` run to the launcher, Family and
   the picture step.
8. **Save gives a ScummVM game with no copy, and the page says so.**
   `ChildGameList` gives a newly ticked ScummVM game without a copy, and
   never turns a child's ScummVM entry into a Steam entry.
   `cairn-family save-games` brings every child's list up to date at
   each Save and Look. Proposed words, each with `qsTr()`, the `.ts`
   file and an `Accessible.name`:
   - In the Save's window: "Gave %1 to %2. It plays without Steam, so
     nothing was copied."
   - When a child's Steam has not run yet: "%1's Steam has not run yet,
     so the games that need Steam could not be copied. The games that
     play without Steam were given. Open Steam for %1 and sign in, then
     press Save again."
   - On a ScummVM game's card: "Plays without Steam. Progress is kept on
     this computer only."
   - On its card when the family folder no longer has it: "On %1's
     list, no longer in the shared folder. %1 cannot play it until you
     install it again in your own Steam."
9. **Lists catch up by themselves after an image update.** A system
   unit (proposed `cairn-games-catch-up.service`) runs once after each
   image update, after the login screen is up. It runs a new
   `cairn-family` subcommand (proposed `catch-up-games`) that only root
   may run, without `pkexec`. It takes the Save's lock
   (`/run/lock/cairn-save-games`) and writes the stamp last. Whether
   systemd's `ConditionNeedsUpdate=` works on bootc is unconfirmed. It
   could not be the unit's only test: from slice 10 the unit also has
   work at a start with no update.
10. **The switch.** Family's Look and Save, and provisioning's
    `make_game_tiles`, run kidscan as a throwaway user
    (`guardian/src/CatalogueRefresh.cpp:46-66`;
    `provision/cairn-provision.sh:902`). The command, a proposal for
    review:

    ```
    systemd-run --wait --pipe --quiet --collect \
      --expand-environment=no \
      -p DynamicUser=yes -p PrivateNetwork=yes -p ProtectHome=yes \
      -p PrivateTmp=yes -p RuntimeMaxSec=<limit> -E HOME=/tmp \
      -- /usr/bin/python3 -I -B /usr/libexec/cairn/kidscan.py --cairn \
         --scummvm /usr/bin/scummvm --previous /var/lib/cairn/games.json \
         --library /var/lib/cairn/steam-library
    ```

    K3 ran this on the laptop without `--cairn` and `--previous`, which
    its kidscan does not have yet, and it ended well (Record).
    `--expand-environment=no` was added after K3, as on the launcher's
    line ("How a ScummVM tile starts"). No word of this command holds
    a dollar sign today.

    From this slice the catch-up also runs at a start where the full
    games list was made without ScummVM, whatever the stamp says
    ("Lists catch up by themselves"). Its tests have both: under a
    stamp that names the booted image, a list made with `--no-scummvm`
    starts the catch-up, and a list made by the command above does
    not. A third test cuts such a run off once the full list is
    written, and the next start runs the catch-up again.

    `<limit>` is still to be set. Family's call gets the same limit of
    its own, since `SystemTool` ends any tool after two minutes
    (`guardian/src/SystemTool.cpp:10, 23-30`). `docs/TRY.md` and the
    parent help say which games use Steam, that ScummVM progress is on
    this computer only, that uninstalling a game in a parent's own
    Steam takes it from every child, and what a rollback does to these
    games. `docs/research/network-activity.md` gains what native
    ScummVM can reach on a click (appendix), and
    `docs/research/child-test-02.md` says when a game in ScummVM itself
    reaches the laptop. V1 to V12 run on an image built with slices 2
    to 10.
11. **On the kids' laptop.** With the maintainer's go: first the
    ADR-0057 run that needs a Putt-Putt game to start through Steam.
    Then one more read-only look, like K1's and K3's, with the
    children logged out: it says whether the family folder has gained
    a SCUMM game beyond the 11. For each one, the name of its section
    in Steam's settings is read, in the family folder and in each
    account's copy, as K1 did, and the table gains a row first if
    that name is not ScummVM's id for the game. Then the image with
    slice 10 and its first start, then K4 and K5, with no Look
    pressed. Then this ADR can be accepted, if nothing overturned a
    bullet of the Decision.

## Consequences

**Easier:**

- A ScummVM game starts with no wait for Steam to start, update itself,
  sign in or ask about cloud saves. It starts offline too. None of the
  waits or grown-up lines listed in Context apply to it.
- A new child whose games all start in ScummVM needs no Steam sign-in,
  no copy, no Steam tools and no Steam at login. That keeps about a
  gigabyte of memory free (ADR-0027). On the laptop, each child probably
  also has a storybook game, so none of them gains this yet
  (unconfirmed).
- Each child's progress is their own, even when siblings share a Steam
  account.
- A Steam update of a ScummVM game reaches every child at once. They
  read the family folder, which the Guardian's Steam updates. A child's
  own Steam no longer updates the copy they play. It may still update
  the old copy it keeps, which takes disk space.
- No step for a parent after an update.
- The build now does what DESIGN §8.2 says.
- Cairn owns ScummVM's settings, so it can take keys away that it could
  not before.

**Harder, or given up:**

- **No Steam Cloud for ScummVM progress.** Nothing is kept off the
  computer. A lost disk loses it. Parent documents say so plainly.
- **Steam's family controls do not cover a ScummVM game.** Steam
  Families' allow-list and playtime schedules (DESIGN §8.4) do not see
  it. Cairn's list for each child is the only gate (ADR-0041), as it
  already was for a family that shares one Steam account. Cairn has no
  playtime limit of its own yet. Whether the family uses Steam's limits
  is unconfirmed.
- **A game taken out of the family folder stops playing for every
  child at once.** A parent who uninstalls Putt-Putt in their own Steam
  takes it from every child. A Steam game still played from each
  child's copy. The Games page and parent help say so.
- **Two ways to start a game, and two kinds of failure.** The grown-up
  lines that name Steam's fixes (ADR-0045, ADR-0049) do not apply to a
  ScummVM game; its failures show the plain grown-up screen. Help for
  parents must say which games use Steam.
- **ScummVM updates come from Fedora, with the image.** Fedora 45 has
  2.9.1, and the request for 2026.4.0 is open (Red Hat bug 2430646).
  The Tortoise and the Hare stays on Steam until then, or until an
  entry can name a subfolder (What comes later). A Fedora update
  could change which games ScummVM recognises, and 2026.4.0 can mark a
  SCUMM game as one it asks about. The build check and the VM checks
  catch a missing engine, not every game, so each ScummVM update gets
  V4 and V7 again on one of the 11 SCUMM games.
- **The first copy brings what the Steam copy holds.** Where siblings
  share one Steam account, Steam Cloud may have left a sibling's newest
  save there under the same name. That is what the child last saw, and
  from then on each child's progress stays apart.
- **After a rollback** to an image without this change, every tile is
  still there, and a Save keeps every game on the list, because the
  entries keep their Steam command. A child with a Steam copy plays it
  through Steam, with the progress from before the switch; what they
  saved in native ScummVM is not seen until the image comes forward
  again. What they save in Steam meanwhile is not brought over then,
  because the marker is already there. A child who got the game after
  the switch has no Steam copy, and the tile is expected to end on the
  grown-up screen (V10). A Save there writes plain Steam entries for
  each child it names. The first start after coming forward gives
  them their ScummVM entries back ("Lists catch up by themselves"),
  except for a game whose detection fails just then (Known limits).
  One of them who logs in before that start's catch-up has ended has
  Steam tiles for one more session, and what they save then stays in
  the Steam copy.
- **Each Save and Look takes longer**, by one ScummVM start per game.
  On the laptop that is about a quarter of a minute ("The detection
  runs as a throwaway user").
- What happens when the Guardian's Steam updates a game while a child
  plays it from the family folder is not known.
- More code: `cairn-scummvm` and its small classes, a shared rule for
  the key, the progress copy, the title watch, the boot-time catch-up,
  and kidscan's rules.
- Dependencies: none new. ScummVM is already in the image.

**Known limits:**

- F5 in a SCUMM game still opens ScummVM's menu. Resume, Options,
  About and Help are harmless, and what Options changes is gone at the
  next start. Return to Launcher and Quit end the game.
- **An error while the game runs leaves ScummVM's box up until it is
  pressed.** The box says "Error running game:" and ScummVM's reason,
  which is technical, with an OK button. The title keeps the game's
  name meanwhile, so the launcher cannot tell. Once the child presses
  OK, the launcher ends ScummVM and the grown-up screen shows. This
  falls short of Cairn's rule that a child never sees a technical
  message. V8 records when it shows and its words.
- **ScummVM's own list can show for a short time, and it takes presses
  then.** After Return to Launcher, and after the box of an error
  while the game ran is pressed, a child may see ScummVM's game list
  for a moment before the launcher ends ScummVM. Nobody has timed that
  moment, and V7 writes it down. An error before the game starts shows
  ScummVM's box for the few seconds the launcher waits, and the list
  for the rest of them once the box is pressed. Nothing in this plan
  keeps a child's presses from the list in that time (Context, "What
  ScummVM's own windows reach").
- Every storybook game stays on Steam until it is checked.
- **After a rollback, one detection that fails can leave a game on
  Steam for a child.** It takes three things: a rollback to an image
  with an older Family, a Save there that names the child, and a
  detection that fails or finds nothing for one of the child's games
  in the first run that makes the full games list again after the
  computer comes forward. The Save writes that list without ScummVM
  entries, and the child's list as plain Steam entries ("What a
  rollback would meet"). So that first run cannot tell which games
  were in ScummVM, and the game gets the Steam entry. The child then
  goes on playing their Steam copy of it, and nothing on the screen
  says so. A child with no Steam copy is expected to get the grown-up
  screen. The next Save, Look or image update whose detection works
  puts the game back in ScummVM, with the progress from before the
  rollback. What the child saved in Steam meanwhile stays in the Steam
  copy, as after the rollback itself. A parent who notices can press
  Look for new games.
- **After a rollback, a game that a newer ScummVM names otherwise gets
  a new save folder.** It takes two things: a run that makes the full
  games list in an image from before the switch, as a Save or a Look
  in an older Family does, and a return to a newer image whose ScummVM
  gives a game another id than it had. Such a run writes the list
  without ScummVM entries, so the first run after the computer comes
  forward names each game afresh. Under the new id each child's save
  folder for the game is a new one, and the first start there copies
  the files of their Steam copy again, if they have one. What they
  made under the old id is kept in the old folder but not seen, and
  nothing on the screen says so. A parent cannot mend it from Family.
- **A SCUMM game outside the rename table can start without a child's
  Steam progress.** It takes a game whose section in Steam's settings
  has another name than ScummVM's id, as for five of the family's 11,
  and a child who saved in their Steam copy of it before it moved to
  ScummVM. The game then starts as new, and nothing on the screen says
  why. The old files stay in the Steam copy, and under their old names
  in the save folder. A parent cannot mend it from Family. The game's
  row comes with an image update, whose change must also bring those
  files back ("Progress made in Steam comes along"). A file whose name
  the child has used since stays out of sight. A child who first gets
  the game as a ScummVM game has no Steam copy of it, so they are not
  affected, and slice 11 looks for a game added before the switch.

**Changes to other ADRs:**

- **ADR-0033:** a games entry may carry a `scummvm_game` key beside
  its Steam command, and the launcher makes a ScummVM tile from it. On
  the image kidscan runs ScummVM's detection, as a throwaway user. Its
  open choice is settled for ScummVM, and §8.2 changes in this change.
  The alternative under its "Alternatives considered", "One shared
  copy, with each child's saves sent to their own home", is close to
  this one. Its objections are met: Steam keeps the games ScummVM
  cannot run; leaving Steam Cloud is accepted; and `cairn-scummvm`
  never starts ScummVM until the child's save folder is there, and
  never through `SCUMMVM_SAVEPATH`.
- **ADR-0041:** a ScummVM game is given without a copy; every Save,
  Look and first start after an image update brings each child's list
  up to date. Its known limit about ScummVM's own list is narrowed for
  a game that starts in native ScummVM: the launcher ends ScummVM when
  it leaves the game, and the list can show and take presses for a
  short time first (Known limits). A game Steam starts in its bundled
  ScummVM keeps the whole limit.
- **ADR-0027:** a note. The launcher knows two launch forms now (the
  last bullet of its Consequences says one). Its rule does not change.
- **ADR-0025:** a note. The `systemd-run` line it gives gains
  `--expand-environment=no`, for every tile and for the Terminal's
  `open` ("How a ScummVM tile starts"). Its rule does not change:
  every launch still runs in a scope of its own.
- **ADR-0038:** the image build checks its ScummVM (slice 2, V1). The
  image also installs `cairn-scummvm` in `/usr/libexec/cairn` (slice 3)
  and a system unit, `cairn-games-catch-up.service` (slice 9).
- **ADR-0057** is not changed. On 2026-11-20 the maintainer named the
  laptop runs its acceptance waits on: Arthur's Birthday and Pep's
  Birthday Surprise through Proton, a quick quit of one Putt-Putt game
  the children play, started by Steam, and Harry and the Haunted House
  only if it behaves differently. Arthur's, Pep's and Harry stay on
  Steam under this decision. The Putt-Putt game starts through Steam on
  the laptop only until slice 11, so its run comes first.

## Alternatives considered

- **Steam for every game,** as today. Not chosen: the maintainer's
  decision, and the costs in Context.
- **Native ScummVM running each child's own Steam copy,** with the
  saves left where they are. No progress to copy. But the copy step
  and a Steam sign-in stay for every new child, the launcher would
  build a path into each home, and the storybook copies may have no
  `Saves` folder.
- **ScummVM from Flathub,** 2026.4.0 today, which runs The Tortoise and
  the Hare. Not chosen: it is installed outside the image and updates
  on its own schedule, it may use the network and the whole home
  folder, it needs the family folder added to its sandbox, and it still
  has no engine for D.W. DESIGN §4.2 keeps ScummVM in the image.
- **Cairn building a newer ScummVM itself,** in the build stage or a
  COPR. Cairn would maintain a package of another project.
- **Every game ScummVM recognises, with its question turned off.** A
  child would meet storybook games ScummVM marks unstable, with pages
  that may not work.
- **A switch per game on the Games page, Steam or ScummVM.** It puts
  the troubleshooting on the parent, which is what this decision is
  for removing.
- **ScummVM's own save folder.** It mixes every game's files, and on
  the laptop it is the `~/.scummvm` already in every home ("Where a
  child's progress goes").
- **Moving the saves, or removing the Steam copies.** A move that fails
  part-way can lose progress.
- **Taking the command from the entry's `exec`.** The games file is
  made from files a Guardian's Steam writes. It must never choose a
  program or an option.
- **A ScummVM entry with ScummVM's own command in `exec`,** as kidscan
  writes outside Cairn. After a rollback, an older launcher and Family
  would drop the game, and a Save would take it off the list.
- **Sending a game to Steam when its detection fails or finds
  nothing.** It flips a game between ScummVM and Steam and leaves
  progress behind each time (Decision).
- **Detection as root,** as kidscan runs today with `--no-scummvm`.
  ScummVM would parse game files as root.
- **A Look a parent presses after each update.** A parent from Windows
  or a Mac would not know to.
- **The kiosk taking plain F5 from every program.** With the launcher
  ending ScummVM when it leaves the game, F5's menu leads only to the
  short time in which ScummVM's own list shows and takes presses
  (Known limits), and F5 stays for other programs.

## Checks

### In the cairn-min VM

On an image built with slices 2 to 10, with the test children ada (L1)
and ben (L2), a Guardian, and in the family folder Putt-Putt Joins the
Parade, Putt-Putt Saves the Zoo and one game that stays on Steam.

- **V1.** The image build passes its new check: `/usr/bin/scummvm`
  belongs to the `scummvm` package, is 2.9.1 or later, and
  `--list-engines` names `scumm` and `mohawk`.
- **V2.** A Look as the Guardian: the full games list has ScummVM
  entries for the two Putt-Putt games, each with its Steam command
  still in `exec`, and a Steam entry for the other. No ScummVM process
  runs as root meanwhile, and the journal shows the throwaway unit.
  ben's existing list changes form for the two games and keeps the
  same games. The Look's time is written down, and the SELinux type
  the unit's programs run as. Afterwards the unit has left no folder
  in `/tmp`.
- **V3.** A Save gives ada, whose Steam was never signed in, Joins the
  Parade: no copy runs, the answer is `child ada added 1 removed 0`, and
  the Save's window says the game was given. At her login Steam does
  not start (`systemctl --user is-active cairn-steam` says inactive),
  and the tile shows its picture.
- **V4.** The tile starts ScummVM, and its window fills the screen: the
  labwc rule matches the window Fedora's build opens, or a new rule is
  added. Super+Q brings back the tiles. Ctrl-Alt-Home ends the scope.
- **V5.** A save from the game's own save screen lands in
  `~/.local/share/cairn/saves/puttputt/`, and ScummVM's log shows no
  write error. A new start loads the save.
- **V6.** ben's Steam copies hold a save from the bundled 1.7.0 (Joins
  the Parade) and from 2.0.0 (Saves the Zoo). The first start copies
  them, and each game's own load screen lists and loads them. The
  copies' `Saves` folders have the same checksums as before. A second
  start copies nothing. A file already in the save folder is not
  overwritten. A `Saves` folder that is a link copies nothing. With an
  unreadable file in `Saves`, the tap ends on the grown-up screen and no
  marker is written. In a throwaway copy, a save native ScummVM wrote,
  put by hand into a Steam copy, loads in Steam's version. Neither of
  those two games has its files renamed. So the first start is tried
  once more with Big Thinkers Kindergarten, added to the family folder
  for this check. ben's copy holds a player made in Steam's version.
  After the start, the copied files' names begin with `thinkerk-` and
  not with `thinkerk-us-`, and the game shows that player and their
  progress.
- **V7.** In the game, these do nothing: Ctrl+F5, Ctrl+Alt+D, Ctrl+U,
  Alt+Enter, Ctrl+Alt+S, Ctrl+Alt+A, Ctrl+Alt+F and Ctrl+F; and, with a
  controller passed to the VM, Start and the left shoulder (otherwise
  on the laptop in K4). F5 opens ScummVM's menu. Its Return to Launcher
  ends the game and shows the grown-up screen, and the check writes
  down how long ScummVM's list shows first. Something changed in the
  menu's Options is gone at the next start from the tile.
- **V8.** With the game's folder renamed by root: at ada's next login
  there is no tile for it, and one journal sentence. Renamed during her
  session, her tap ends on the grown-up screen. With one data file of
  Saves the Zoo moved aside, its tap ends on the grown-up screen. If
  ScummVM's error box shows first with the game's name as the title,
  the check writes down its words, that it stays until pressed, and
  whether Super+Q ends it (Known limits).
- **V9.** ben, with one ScummVM game and one Steam game: Steam starts
  at login, and both games start.
- **V10.** After `bootc rollback` to an image without this change,
  every tile is still there. ben's Joins the Parade starts through
  Steam. ada's, who has no Steam copy, ends on the grown-up screen. A
  Save in the older Family that changes ben's games keeps every game
  still ticked on both lists, and writes ben's as plain Steam entries.
  After coming forward again to the same image, with no Save and no
  Look pressed, the first start gives ben's list its ScummVM entries
  back. At a login after its catch-up has ended, both tiles start
  ScummVM with the progress in the save folder.
- **V11.** With one data file of Saves the Zoo moved aside, a Look
  keeps its ScummVM entry, and ben's list is unchanged. (A ScummVM that
  hangs on one game, or on all, is tried with a stand-in in slice 7's
  and slice 10's tests.)
- **V12.** After an image update that changes nothing for games, the
  first start brings no list a change and writes the stamp. After one
  from a build without the switch to one with it, the first start gives
  ben's list its ScummVM entries with no Look. A second start does
  nothing.

### On the kids' laptop

With the maintainer's go, and the children logged out. On 2026-11-20
the laptop runs the image built from 57bd89a. It moves to one built
from 52845f0 or later. K1 to K3 ran on 2026-12-07, when it still had
the image built from 57bd89a. The Record says what they found.

- **K1.** Read-only, before the switch. Which launcher the children's
  sessions run: no `/usr/local/bin/cairn-launcher`, and a list for each
  child in `/var/lib/cairn/games/`. Each child's `Saves` folders in the
  11 SCUMM games, and the family folder's own. The section names in
  each game's `ScummVM_Linux/*.ini`, which must match ScummVM's game
  ids (five do not; Record). Whether `~/.scummvm` is in each home.
- **K2.** A backup: a copy of every child's
  `steamapps/common/*/Saves`, Pep's `SaveGames` and the family
  folder's `Saves`, readable only by root, kept until this ADR is
  accepted.
- **K3.** Read-only: slice 10's `systemd-run` command, run by hand with
  the image's kidscan and ScummVM, printing to the terminal only. Which
  of the 25 games get a ScummVM entry, with which id, and how long the
  run takes.
- **K4.** After the image update, with no Look: with each child, two
  of the 11 SCUMM games they have played show their progress on the
  game's own load screen. At least one of the two is a game whose
  files the copy renames. Their Steam copies' `Saves` are unchanged.
  Putt-Putt Travels Through Time, the one game whose id has capitals,
  starts from the tile of a child who has it. If slice 11's look gave
  a game a row, that game is tried too, with a child who has saved in
  it.
- **K5.** Pep's Birthday Surprise and Arthur's Birthday (Proton) and
  Harry and the Haunted House (ZOOM's bundled ScummVM) still start
  through Steam.

## Record

2026-12-07, the kids' laptop, on the image built from 57bd89a, with the
maintainer's go and the children logged out: K1, K2 and K3. On
2026-12-08 a second pass, made apart from the first, looked at the
laptop again and compared K2's backup with the files it was made from.
No game was started: K3 ran ScummVM's detection only. The checks'
output is kept outside the repository, because it names the children.

K1, what is on the laptop:
- No launcher is left from provisioning, and each of the two children
  has their own list in `/var/lib/cairn/games/`.
- Each child has 12 save files, about 47 KB for each child, in five of
  the 11 SCUMM games: Joins the Parade (3 files), Dog on a Stick (2),
  the Activity Pack (1), Big Thinkers Kindergarten (3) and Big Thinkers
  1st Grade (3). All are in the game's `Saves` folder in the child's
  Steam copy. The other six games have no save. The family folder's
  own `Saves` folders hold 7 save files, in three games.
- A save file's name starts with the name of its game's section in
  Steam's settings (`ScummVM_Linux/*.ini`), then a hyphen. The section
  names are the same in the family folder and in every copy.
- For six games the section is named by ScummVM's id. For four it has
  another name, with ScummVM's id in its `gameid` line. For Travels
  Through Time it is `putttime`, where the image's ScummVM says
  `PuttTime`. The table under "Progress made in Steam comes along" has
  all five.
- Files with three of those five names are on the laptop: 8 of each
  child's 12 files. No save of Balloon-o-Rama or Travels Through Time
  is there, so those two names are known from the settings alone.
- `~/.scummvm` is in every account's home, and holds only a log.

K2, the backup:
- It is on the laptop, in
  `/var/lib/cairn/backups/scummvm-saves-2026-12-07/`, readable only by
  root: one archive, `saves.tar`, of 358,400 bytes, and lists of its
  files and their checksums.
- It holds 56 save folders and the 82 files in them: the `Saves`
  folder of each of the 11 SCUMM games, Pep's `SaveGames` and `Saves`,
  and the `saves` folder of The Berenstain Bears Get in a Fight. Each
  is there four times: from each child's Steam copy, from a test
  account's Steam copy, and from the family folder.
- After K3 the 82 files still had the backup's checksums, and nothing
  in the children's homes or the family folder had changed. On
  2026-12-08 every file in the archive was read back and compared with
  the file it came from: all 82 are the same.
- It does not hold these, which are not in a save folder:
  - The SCUMM games' settings files, `ScummVM_Linux/*.ini`. In one
    account's Steam copy, 7 of the 11 games have one that differs from
    the family folder's. They are Goes to the Moon, Travels Through
    Time, Joins the Circus, the Activity Pack, Dog on a Stick and both
    Big Thinkers games. In a second account's copy it is one game,
    Joins the Circus. In a third's it is two, Joins the Circus and
    Big Thinkers 1st Grade. The files were compared by checksum only,
    so which lines differ is not known.
  - One storybook game's own settings file, `stellaluna.ini`, which
    differs from the family folder's in one account's copy.
  - Three files of about 60 bytes each, `harryhh.ini`, `bearfight.ini`
    and `lilmonster.ini`, beside the game folders in one account's
    Steam copy. Three storybook games keep a settings file of the same
    name inside their own folder. Nobody has read these three.
  - One `win.ini` of 64 bytes, in one account, among the Windows
    folders Proton keeps for Arthur's Reading Race, under
    `users/steamuser/AppData/Local/VirtualStore/Windows`. The 34-byte
    `win.ini` that Proton's folders for a game have in `windows` is
    another file.
  - `scummvm00000.bmp`, by its name a screenshot, in one account's copy
    of Big Thinkers Kindergarten, and a log file in two accounts'
    copies of Pep's Birthday Surprise.
  - Anything outside the games, such as a child's pictures in Tux
    Paint.
- Steam's own cache of cloud saves holds five of the same save files.
  Each has the same content as a file in the backup.
- Nothing in this ADR's slices changes or deletes any of these files.
  But the SCUMM games' settings files matter for this ADR. By 2.9.1's
  source, a SCUMM game can keep values of its own in ScummVM's
  settings (appendix). The progress copy takes only `Saves`, and
  `cairn-scummvm` writes the settings afresh at every start. So a
  value a game kept there would not come along, and would not last.
  Whether any of the 11 games keeps one there is not known (slice 0).
  The storybook games' files matter when one of those games moves
  (What comes later).

K3, the detection:
- The laptop's kidscan is 57bd89a's, which has no `--cairn` and no
  `--previous` yet. Slice 10's command ran without those two, and with
  a limit of 30 minutes. It ended well, in 16.4 s, and in 15.0 s a
  second time.
- One detection took 0.60 to 0.64 s, whatever the game: 16.0 s for the
  25 folders one after the other.
- The image's ScummVM, 2.9.1-5, names one game at the top of each of
  the 11 SCUMM games' folders: `puttputt`, `puttmoon`, `PuttTime`,
  `puttrace`, `puttcircus`, `puttzoo`, `activity`, `balloon`, `dog`,
  `thinkerk` and `thinker1`. No game folder is a link, and
  `steamapps/common` is not one. So by the rules under "Which games
  start in ScummVM" all 11 get a ScummVM entry.
- It names 11 of the 13 storybook games at the top of their folders
  too. Stellaluna and The Berenstain Bears In the Dark get two answers
  each, under one id, the second marked 32-bit. At least four of the
  11 are editions ScummVM marks unstable (Context): Arthur's Reading
  Race, Arthur's Computer Adventure, Maggie's Farmyard Adventure, and
  Just Grandma and Me in its 2.0 edition. The answer for Arthur's
  Birthday does not say which edition it is.
- It names no game at the top of three folders, and exits 0 each time:
  D.W. The Picky Eater, Pep's Birthday Surprise and The Tortoise and
  the Hare. For the last it says the game there is a version it does
  not know. Asked to look inside subfolders too, it names The Tortoise
  and the Hare in the `EnglishUS` subfolder, and still nothing for the
  other two.
- kidscan as it is today has none of Cairn's rules. It gave a ScummVM
  entry to each of the 11 storybook games ScummVM named, and two to
  each of the games with two answers. It also puts `PuttTime` in lower
  case into the `id` of its entry
  (`tools/kidscan/kidscan.py:384-386, 422`), a field a Cairn entry
  fills another way.
- The throwaway user saw no home folder and could not write to the
  games folder. That was read in a hand-written run with the same
  settings, not in kidscan's.

Two more things came out of hand-written runs beside K3, which put a
shell loop where kidscan stands in slice 10's command:
- The loop was one of the words given to `systemd-run`, and systemd
  replaced each `${...}` in it with nothing before the shell saw it.
  That run read no game and is not counted. It was made again with the
  loop given another way. The launcher's line for a tile does not yet
  pass the option that stops this ("How a ScummVM tile starts").
- Each of the two shell runs left its private `/tmp` folder in the
  laptop's `/tmp`. When the run ended, SELinux stopped systemd from
  deleting the files the shell and its ScummVM had made there. The
  shell ran as SELinux type `initrc_t`, and each file and folder that
  systemd was kept from deleting had the type `initrc_tmp_t`. The
  folders held the runs' own output and an empty ScummVM settings
  file, and nothing of a child's. They were removed on 2026-12-08.
  kidscan's two runs left no folder, and SELinux logged nothing for
  them. The type kidscan ran as was not recorded. This touches the
  detection only: a tile's `cairn-scummvm` runs in the child's own
  scope, which has no private `/tmp`.

What the checks changed in this ADR:
- The progress copy renames five games' files ("Progress made in Steam
  comes along", slice 4). Slice 0, V6 and K4 try renamed files.
- A game id keeps its capitals ("What the games file says", slice 7),
  and K4 starts the one game whose id has them.
- The short list of storybook games stays, and K3 shows why ("Which
  games start in ScummVM").
- The launcher's `systemd-run` line gets `--expand-environment=no`,
  for every tile ("How a ScummVM tile starts", slice 5, and a note in
  ADR-0025), and so does slice 10's command.
- V2 looks for a folder left in `/tmp`, and writes down the SELinux
  type the detection's programs run as ("The detection runs as a
  throwaway user").
- The detection's time is known. Its limit is still to be set (the
  same section, slice 10).
- Slice 0 looks at what a SCUMM game keeps in ScummVM's settings, on
  the laptop and in cairn-min, before slices 3 and 4 are built.
- A storybook game's change reads the files K2's backup does not
  hold, and The Tortoise and the Hare has a second way into ScummVM
  ("What comes later").

Not checked yet:
- A renamed save file in the image's ScummVM. The new names follow
  from 2.9.1's source (appendix), and no game was started.
- A save file of Balloon-o-Rama or Travels Through Time from Steam's
  copy. The laptop has none.
- Whether ScummVM finds a save file whose name differs only in
  capitals. That is read in 2.9.1's source, and not tried.
- A start of Putt-Putt Travels Through Time under `PuttTime`, the one
  id with capitals. K4 tries it.
- The name Steam's settings give any SCUMM game other than these 11.
- Which lines differ in the settings files that differ, and whether a
  game put them there. Whether any of the 11 games keeps a value in
  ScummVM's settings at all. Slice 0 looks at both.
- What is in the three small files and in the 64-byte `win.ini`.
- kidscan with `--cairn` and `--previous`, and so everything under "A
  game never goes back to Steam by itself".
- `--expand-environment=no` on the image. On the laptop the
  replacement was seen in a unit the system ran, the kind slice 10's
  command makes. The launcher's line is of another kind: it is run as
  the child, and `systemd-run` itself starts the program. For that
  kind, what "How a ScummVM tile starts" says was seen on the
  development PC only, with systemd 259, and with the option every
  word arrived unchanged. Slice 0 tries it in cairn-min, and slice 5's
  test has the option on the line.
- Why the shell's runs left their folder in `/tmp` and kidscan's did
  not. The SELinux types above are a lead, and V2 writes down the type
  the detection's programs run as.
- A start of any storybook game in the image's ScummVM, and a start of
  The Tortoise and the Hare from its subfolder.
- V1 to V12, K4 and K5.

The ADR stays proposed.

## What comes later

- **Storybook games, one at a time,** each in its own change once a
  start in the VM shows the image's ScummVM runs it cleanly. K3 found
  that it names 11 of the 13 at the top of their folders (Record).
  First the five with ZOOM's Linux build, which also ends #184 for
  them. Stellaluna and The Berenstain Bears In the Dark got two answers
  each from detection, so their change also says how one is chosen.
  Some may need detection inside a subfolder, and the entry would then
  name it. Before a storybook game moves, its change reads the files
  K2's backup does not hold (Record), says what of a child's is in
  them, if anything, and first backs up any that hold something.
- **The Tortoise and the Hare,** when Fedora's ScummVM is 2026.1.0 or
  later, which knows the file at the top of its folder. K3 found that
  2.9.1 already names the game inside its `EnglishUS` subfolder, so a
  change that lets an entry name a subfolder could move it sooner. A
  start from that subfolder is not tried.
- **D.W. The Picky Eater** needs ScummVM's Media Station engine, which
  neither Fedora's build nor Flathub's has. It stays on Steam.
- **A way back to Steam for one game,** if one is ever needed: its id
  joins the stay-on-Steam list, and the same change lifts Family's
  refusal for that id and copies the child's saves back into their
  Steam copy, if V6 shows they load there. For a game whose files the
  progress copy renamed, they go back under their old names.
- **An option upstream in ScummVM to hide Return to Launcher,** offered
  to ScummVM.
- **"Start this game over"** on the Games page.
- **A copy of progress off the computer,** chosen by the parent, with
  no network unless they ask.
- **Levels 3 and 4** (#107).

## Appendix: what ScummVM's source shows

What was read in ScummVM's source for this ADR. Slice 0's research note
takes it over.

### Questions and detection

ScummVM asks "Start anyway / Cancel" before a game it marks unstable,
unless a setting turns the question off (2.9.1
`engines/advancedDetector.cpp:1153-1165`). Its `--detect` lists those
games like any other and prints no support level (2.9.1
`base/commandLine.cpp:1517-1544`). No SCUMM game is marked so today.
For a version of a game it does not know, SCUMM only writes a line to
its log (2026.4.0 `engines/scumm/metaengine.cpp:359-372`). But 2026.4.0
can mark a SCUMM game unstable or testing
(`engines/scumm/detection.cpp:244-247`), though no entry uses it yet.

`--detect` exits 0 when it finds no game (2.9.1
`base/commandLine.cpp:2006-2009`), as K3 saw for three folders. That
happens, for example, while a Guardian's Steam is part-way through
updating a game's folder.

A ScummVM that is started without `--config` and finds no settings
file makes a new, empty one under `$HOME/.config/scummvm`, before it
does what it was asked (2.9.1 `common/config-manager.cpp:81-104`,
`base/main.cpp:452-463, 518`; K3 saw it for `--version`). By that
source a detection does the same. In the detection's unit `HOME` is
`/tmp`, so the file lands in the unit's private `/tmp`.

SCUMM game ids are not all lowercase: `PuttsFunShop`, `BluesBirthday`,
`SoccerMLS` and `Baseball2003` are in 2.9.1's tables
(`engines/scumm/detection_tables.h:86-122`). One of the family's games
is among them: detection names Putt-Putt Travels Through Time
`PuttTime` (K3). 2.9.1 spells that id two ways, `putttime` in its list
of games and `PuttTime` in its table of checksums, and detection
prints the second (`detection_tables.h:123`, `scumm-md5.h`,
`detection_internal.h:343, 394`). ScummVM itself compares ids without
regard to case, so it takes either (`engines/game.cpp:28-36`).

Four SCUMM games have network play: Backyard Football, Backyard
Baseball 2001 and Backyard Football 2002 since 2.8.0, and Moonbase
Commander, whose multiplayer 2.9.1 fixed (release notes). None is
among the family's 25.

### Saves and settings

- The SCUMM games write their own save files (2.9.1
  `engines/scumm/he/script_v60he.cpp:145-154`). ScummVM's own menu
  cannot save in them (HE version 62 and later).
- ScummVM names such a file by the game's section in the settings, a
  hyphen, and the file name the game asks for
  (`script_v60he.cpp:145-157`, `engines/engine.cpp:144`). The section
  is the name given on the command line, letter for letter
  (`base/commandLine.cpp:2069-2077`,
  `common/config-manager.cpp:715-723`). To load, ScummVM looks for that
  name and then for an older form of it, and neither begins with
  another section's name (`script_v60he.cpp:159-188, 206-213`). So, by
  reading, a game started as `dog` does not find a file whose name
  begins with `puttdog-`. This is not tried (slice 0).
- A SCUMM game of HE version 70 or later can keep values of its own in
  ScummVM's settings. One command writes a value into the section of
  the game that is running, and another reads it back (2.9.1
  `engines/scumm/he/script_v70he.cpp:394-458`,
  `script_v72he.cpp:2131-2246`, `common/config-manager.cpp:597-608`).
  Which of the 11 games use these commands was not read, and no game
  was run to see.
- ScummVM keeps its list of a save folder's files without regard to
  the case of their names (2.9.1
  `backends/saves/default/default-saves.h:85`,
  `default-saves.cpp:110-130`). So, by reading, a file whose name
  begins with `putttime-` is found when the game asks for one that
  begins with `PuttTime-`. This is not tried.
- ScummVM's own save states, versions 96, 98 and 121 in
  `engines/scumm/saveload.cpp`, go one way only: an older ScummVM does
  not load a newer one's. These games do not use them.
- If ScummVM's settings already hold a game of the same name, a game
  started from the command line gets the name `<id>-1`, and its old
  saves are not found (2.9.1 `base/commandLine.cpp`,
  `base/plugins.cpp:728-735`).
- `SCUMMVM_SAVEPATH` already wins over a game's own save folder in
  2.9.1: ScummVM puts it in its transient settings, which come before a
  game's section (2.9.1 `backends/saves/posix/posix-saves.cpp:110-120`).
- ScummVM's default save folder is `~/.scummvm` when that folder
  exists, and otherwise `~/.local/share/scummvm/saves` (2.9.1
  `posix-saves.cpp:58-95`). Steam's bundled 1.7.0 left its logs in these
  homes (`shared-steam-library.md:451`). Check K1 found `~/.scummvm` in
  every account's home on the laptop, with only a log in it, so the
  default there is `~/.scummvm`.

### What ScummVM's own windows reach

F5, Ctrl+F5, a controller's Start button and a controller's left
shoulder open ScummVM's menu. Ctrl+F5 and Start are in ScummVM's global
key map (2.9.1 `backends/events/default/default-events.cpp:335-338`).
F5 and the left shoulder are in each game's default key map
(`engines/metaengine.cpp:85-88`). Emptying that key map's setting takes
away the left shoulder but not F5 in a SCUMM game: the SCUMM engine
reads the raw F5 key itself (`engines/scumm/input.cpp:1359-1363`). The
kiosk already keeps Ctrl+F5 from every app, and plain F5 still reaches
the menu (#215, `docs/research/kiosk-containment.md`).

The menu offers Resume, Options (the game's sound, keys and a few game
settings), About, Help, Return to Launcher and Quit (2.9.1
`engines/dialogs.cpp:75-140`, 286-381). No setting removes Return to
Launcher (2026.4.0 `engines/dialogs.cpp:86-91`).

Return to Launcher shows ScummVM's own game list (#215; ADR-0041,
Consequences, "Known limit: the list holds only at L1 and L2"). The
same list comes after ScummVM's box "Error running game" or "Could not
find any engine capable of running the selected game" is closed (2.9.1
`base/main.cpp:818-881`). Each box waits for a press
(`gui/error.cpp:28-39`). ScummVM draws its boxes inside its own window
(`gui/message.h:44`), so no new window opens.

Fedora's build is made with `--enable-cloud --enable-libcurl
--enable-plugins --default-dynamic --enable-text-console`, and needs
`gtk3-devel` to build (Fedora's `scummvm.spec` for f45, lines 26-34 and
97-108). From ScummVM's game list a child can:

- start another game ScummVM knows, or add one with Add Game, which
  opens GTK's file chooser (2.9.1 `gui/browser.cpp:85-100`). Whether
  that chooser reaches network places through GVfs is unconfirmed.
- connect a cloud store under Options, which opens
  `https://cloud.scummvm.org/` in a browser through `xdg-open` (2.9.1
  `gui/cloudconnectionwizard.cpp:614`,
  `backends/platform/sdl/posix/posix.cpp:419-433`). What `xdg-open`
  opens inside the kiosk is unconfirmed.
- press Download Icons or Download Shaders under Options, which fetch
  from scummvm.org inside ScummVM's own window (2.9.1
  `gui/options.cpp:1699-1700, 2728-2729`). The kiosk sees no new window.

ScummVM's LAN file server needs SDL2_net, which is not among the
spec's build dependencies. It is not built: in K3 the image's ScummVM
listed `cloud (servers)` among its features, and 2.9.1 writes
`cloud (servers, local)` when SDL2_net is in
(`base/version.cpp:204-212`).

ScummVM sets the game's name as the window title once the game has
been found, just before the game runs (2.9.1 `base/main.cpp:246-253`).
It sets the title back to its own name, `gScummVMFullVersion`, before
it shows its list (`base/main.cpp:369, 878-880`). So an error while
the game runs keeps the game's name as the title while its box is up,
until it is pressed (`base/main.cpp:311, 822, 878`). An error before
the game's name is set leaves ScummVM's own name as the title
throughout. The launcher already learns each window's title through
foreign-toplevel (`launcher/src/ForeignToplevel.cpp:40-42`), but passes
it on only when the window opens
(`launcher/src/ForeignToplevelList.cpp:32-38`).

## Sources

- ScummVM 2.9.1 source, tag `v2.9.1`:
  https://github.com/scummvm/scummvm/tree/v2.9.1 (files named above).
- ScummVM 2026.4.0 source, for the lines marked 2026.4.0.
- ScummVM 2026.1.0 source, tag `v2026.1.0`, for its entry for the
  Steam edition of The Tortoise and the Hare
  (`engines/mohawk/detection_tables.h:1818-1823`). It names the file,
  checksum and size that 2.9.1 printed in K3 as not known.
- systemd's manual page for `systemd-run`, under
  `--expand-environment=`, read on the development PC (systemd 259).
- Fedora's package: https://packages.fedoraproject.org/pkgs/scummvm/scummvm/
  and its spec, https://src.fedoraproject.org/rpms/scummvm (f45).
- ScummVM's compatibility list: https://www.scummvm.org/compatibility/
  and the list for 2.9.1, https://www.scummvm.org/compatibility/2.9.1/
  (both read on 2026-12-09; the same nine storybook games are on each).
- ScummVM 2.8.0 and 2.9.1 release notes:
  https://downloads.scummvm.org/frs/scummvm/2.8.0/ReleaseNotes.html,
  https://downloads.scummvm.org/frs/scummvm/2.9.1/ReleaseNotes.html
- Red Hat bug 2430646, "scummvm-2026.4.0 is available".
- Steam's store data for each of the 25 games, read on 2026-11-20 for
  the platforms it lists:
  `https://store.steampowered.com/api/appdetails?appids=<appid>`.

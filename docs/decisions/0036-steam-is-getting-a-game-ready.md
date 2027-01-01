# ADR-0036: Wait while Steam's log says it is getting a game ready

**Status:** accepted 2026-11-20. The condition was a tap on a game that
needs an update showing the sentence on the kids' laptop, and the game
taking over from it. A tap there on 2026-10-27 did that while Steam
updated two of its tools for the game, and the maintainer decided that
counts (Record, at the end).
**Date:** 2026-10-20
**Closes:** (none) — amends ADR-0029 and ADR-0030; part of ROADMAP P1-13
**Amended by:** ADR-0037 (Steam updating itself is work too; a tap lost to
its restart is sent again); the section "A Steam that cannot sign in"
below (2026-10-29, #182); the section "Steam stops part-way on a new
child's first Linux game" below (2026-10-30, #206); the section "A
question Steam keeps" below (2026-10-31, #211); ADR-0049 (the
journal's sentence for a refused sign-in says to log the child out and
open Steam for them from your own login, and comes before any other
reason; the grown-up screen adds a line for it); the section "A question
asked offline" below (2026-11-03, #274); the section "What Steam asks, and
a wait that is no question" below (2026-12-24); ADR-0065 (beside the
sentence, the launcher writes one short record of each Steam launch, with
the same reason, for Family to read)

## Context

ADR-0029 waits for a Steam game past the usual 15 s grace on two facts:
the Steam client started at login a short while ago, or Steam's `reaper`
for the game is running. It named the gap this ADR closes: with Steam
up, a game Steam must first download or update has no reaper until that
is done.

On 2026-10-20 the tester account on the kids' laptop pressed Arthur's
Birthday. Steam had held back two updates for days, the Steam Linux
Runtime and Proton Experimental, and the tap made them due. Steam
downloaded them for 40 s with no reaper, then ran the game's install
script under one. At 29 s the grown-up screen said the game did not start;
the game's window came at 60 s and took over (ADR-0030). A child would have
pressed Back, and the game would then have opened on its own over the
tiles.

Steam writes each step of a launch to its own log,
`~/.local/share/Steam/logs/console_log.txt`, as it goes:

```
GameAction [AppID 2471140, ActionID 1] : LaunchApp changed task to DownloadingDepots with ""
GameAction [AppID 2471140, ActionID 1] : LaunchApp changed task to ProcessingInstallScript with ""
GameAction [AppID 2471140, ActionID 1] : LaunchApp changed task to Completed with ""
```

The laptop's logs from 2026-10-07 to 2026-10-20 show three kinds of last
line for a launch that has not finished. A **step**, changed task to
something, ends by itself. A **question**, waiting for user response to
`SynchronizingCloud` "syncfailed", is the offline cloud-sync dialog behind
ADR-0030; 13 launches stopped there. A **refusal**, failed with
`AppError_N` and then Failed, ends the launch. Questions about
`ShowInterstitials`, `CreatingProcess` and `ProcessingShaderCache` are
answered in the same second there. The last can take far longer (the
section of 2026-12-24 below).

The child should not stare at the stones for minutes either. ADR-0028
says motion says something true. If the screen moves for a minute or more,
it should also say why.

## Decision

**While Steam's log says it is working on the game, the launch waits, and
the starting screen says the game is getting ready.** `SteamLaunchLog`
reads the lines Steam has added to its log since the tap, about that app id
only. The last of them decides. A step, or a question already answered,
is work. A question still open, a refusal, or the game's own process
starting (`WaitingGameWindow`, `Completed`) is not work.

When a grace ends with no window of the app up, the launch waits another
grace if Steam's log says it is working, for up to 10 minutes from the
tap. ADR-0029's two facts still count, but their 2-minute limit is now
counted from the last time Steam's log showed work, not from the tap. So a
game whose download ends after 3 minutes, or after 9, still gets 2 minutes
for a Proton game's first window, and the longest wait is about 12
minutes. If no work is ever seen, nothing changes from ADR-0029.

While the wait is held up by work, the starting screen says a second
sentence under "Arthur's Birthday is starting.":

> Getting it ready. This can take a few minutes.

It comes only after the first grace, so a game Steam starts at once never
shows it. It goes when the work does, or when the state leaves Starting.

**A question or a refusal changes nothing yet.** Neither keeps the launch
waiting, so the grown-up screen comes at the end of the grace, as it does
today. The journal says which it was, for the Guardian: "Steam is waiting
for an answer about Arthur's Birthday on a window the kiosk hides." or
"Steam refused to start Arthur's Birthday." Ending the launch sooner once
the log shows a question or a refusal is a separate decision. A second tap
on a game already stuck on a question adds nothing to the log. Telling
that apart needs lines from before the tap, which may belong to an earlier
Steam session.

## Consequences

- A game that needs an update first keeps the starting screen up, with the
  sentence, until its window comes. It no longer passes through the
  grown-up screen, and pressing Back no longer makes the game open on its
  own over the tiles.
- The log is read only when a grace ends, every 15 s, and only the part
  added since the last read, at most 4 MB of it.
- The launcher depends on the wording of Steam's log, which Valve does not
  promise to keep. If Valve changes it, the lines stop matching and the
  launcher waits as ADR-0029 does: a lost feature, not a wrong one. A Steam
  in a Flatpak keeps its log under `~/.var/app`, which the launcher does
  not read; the client today is the system one (ADR-0027).
- A game whose download takes more than 10 minutes, on a slow line or a
  big update, still ends on the grown-up screen, and its window still takes
  over if it comes (ADR-0030).
- Steam updating its own client at login is not a game step. The launcher
  still waits for that only on ADR-0029's 60 s.
- The sentence does not name Steam or what it is downloading. A child has
  no use for either. The Guardian finds them in the same log.
- Tested in C++ with real lines from the laptop. Each kind of line is
  sorted correctly. Only lines after the tap count, and the last line about
  the game decides. A half-written line is read once it is whole. A new log
  is read from its start. Work keeps a launch waiting past the 2-minute
  limit but not past the work limit, and the reaper's limit restarts after
  the last work, also when the work ends just before the work limit. A question or refusal does not keep a launch waiting. An
  `AppLauncher` test runs a download to the game's window. Another has the
  sentence go when the download ends and the game is still starting.
  Others run a download, then a cloud question or a refusal, to the
  grown-up screen, each with its journal line. In QML, the
  sentence shows only while the game is getting ready.

## A Steam that cannot sign in (2026-10-29, #182)

On the kids' laptop on 2026-10-27 a tap came while the tester account's
Steam was starting. Steam's servers turned its saved sign-in down, and the
client waited for a person to sign in on a window the kiosk hides. It never
took the tap. Because it never finished starting, ADR-0037 counted it as
work, and the starting screen said "Getting it ready" for 10 minutes.

Steam writes each try to sign in to `console_log.txt`, and the line it
writes once it has signed in:

```
[2026-10-27 23:12:03] LogonFailure Access Denied
[2026-10-27 23:13:07] LogonFailure No Connection
[2026-10-28 13:14:59] Waiting for compat in post-logon took: 0.096359s
```

Its connection log says which failures it tries again by itself: `No
Connection`, also `Service Unavailable`, `Try another CM`, `Timeout` and a
bare `Failure`. Its first five tries come 8 to 90 s apart, and later ones 2
to 14 minutes apart (development laptop, 2026-10-08 to 2026-10-28). After `Access Denied` it says `Do not
reconnect`, and its later tries, made without an account, all fail with `No
Connection`. Other refusals in Steam's list, such as `Invalid Password` or
`Account Logon Denied`, also need a person.

`SteamSignIn` reads the lines of the client that runs now: those since the
updater last started it and since the client last wrote `Client version:`.
A refusal counts until Steam next signs in. A run of failures Steam tries
again counts as no connection.

**While Steam's log says nothing about the game since the tap:**

- **A refused sign-in ends the wait** at the end of the grace it is seen
  in. The grown-up screen comes, as for any launch that shows nothing.
  The journal says "Steam could not sign in, so Putt-Putt Travels Through
  Time did not start. Steam needs to be signed in again."
- **No connection gets a short wait**, one minute from the tap. This is
  a chosen wait, not a count of Steam's own tries: a Steam offline for a
  while next tries minutes later, and a child should not watch a frozen
  screen that long. Then the grown-up screen comes. The journal says
  "Steam could not reach the internet, so … did not start."
- Neither counts as work, so neither shows "Getting it ready". Neither
  sends the tap again.

Once Steam's log names the game, its sign-in no longer decides, unless
Steam stops getting the game ready part-way (#206, next section). Steam
starts games while it cannot reach its servers, as on 2026-10-28 on the
development laptop, and ADR-0030's offline cloud question still comes as
before.

The grown-up screen still does not say why (ADR-0030). Whether it gets a
short line for the grown-up, such as "Steam needs to be signed in again.",
is left open: the child reads that screen too, and the line could live in
the Guardian tool instead. Signing a child's Steam in again is #131.

Tested in C++ with lines from the kids' laptop and the development laptop.
A refusal counts through the `No Connection` lines after it and ends when
Steam signs in. No connection lasts until Steam signs in. Lines from an
earlier client do not count, nor do a client's old lines while the updater
installs a new one. Each reason is sorted. A refusal ends the wait with
no sentence and no second tap. No connection gets the short wait, ends
sooner if Steam signs in, and never stops a game Steam has in hand. Two
`AppLauncher` tests run to the grown-up screen with the journal line: the
evening of #182, and a Steam with no connection.

## Steam stops part-way on a new child's first Linux game (2026-10-30, #206)

A native Linux game runs in Steam Linux Runtime 1.0, scout (1070560).
Scout itself runs inside Steam Linux Runtime 2.0, soldier (1391110): its
`toolmanifest.vdf` says `"require_tool_appid" "1391110"`. Each account's
Steam fetches its own tools (ADR-0033), so a new child's Steam has neither.

On the test VM on 2026-10-30 a new child tapped Pajama Sam 2 (292780). It
went the same way again after both tools were taken out of the child's
Steam (2 of 2). Steam fetched scout, took the game off its download
schedule, and never asked for soldier. Its launch stayed at
`DownloadingDepots`, and nothing more happened:

```
17:10:08 console  GameAction [AppID 292780, ActionID 1] : LaunchApp changed task to DownloadingDepots with ""
17:10:08 content  AppID 1070560 update started : download 0/75258128, store 0/0, reuse 0/0, delta 0/0, stage 0/223012461
17:10:28 content  AppID 1070560 finished update, 1 mounted depots (BuildID 26115262) : 1070561 (8475493586714137016),
17:10:28 content  AppID 292780 scheduler finished : removed from schedule (result Suspended, state 0xc)
```

`DownloadingDepots` counts as work, so the starting screen said "Getting it
ready" for this ADR's 10 minutes, and then the grown-up screen came. A
second tap was taken by the stuck launch. A launch that works writes the
same "removed from schedule (result Suspended)" line for the game, and its
next step, `RunningInstallScript`, in the same second (2 of 2 on the VM).
A Windows game did not stop: for Arthur's Birthday, Steam scheduled Proton
Experimental (1493710) and the runtime it needs (4183110) together.

Starting only the child's Steam again mends it. By hand on the VM, `steam
-shutdown` ended the `cairn-steam` service after 4 s. Steam was started
again with the launcher's own command from the login, and the tap was sent
again a few seconds after the new client's start line. Steam fetched
soldier from 17:13:00 to 17:13:41, and the game started at 17:13:41, 58 s
after the restart. The launcher, still inside its work limit, handed over
to the game's window by itself.

**When Steam stops this way, the launcher starts the child's Steam again,
once in each tap, and sends the tap again. The child sees "Getting it
ready" throughout.**

`SteamContentLog` reads Steam's `content_log.txt` from the tap, as
`SteamLaunchLog` reads `console_log.txt`, and `SteamStall` decides. At the
end of a grace, the launch has stopped when all three hold:

- The last launch step about the game since the tap is `DownloadingDepots`.
- The last thing Steam did for the launch, in its content log, was taking
  the game off its schedule (`scheduler finished : removed from schedule`),
  whatever the result, and none of the launch's downloads still runs.
- That line is at least a minute old, by its own time.

Only the game and the apps Steam put at the front of its schedule since the
tap (`scheduler update : Priority First`) count: those are the tools the
launch needs. Steam resumes other games' downloads the moment a launch's
apps leave the schedule (dev PC, 2026-10-30), so those do not count. Of
the lines about the launch's apps, only those about the schedule and the
downloads count: `scheduler update`, `scheduler finished`, `update
started`, `update changed`, `finished update` and `update canceled`. A
download ends at `finished update`, at `update canceled`, or at the app's
own `scheduler finished` line, because a shader cache's download never
writes `finished update` (dev PC, 2026-10-30).

A minute is far past the second in which a launch that goes on writes its
next step, even on a slow laptop. The restart took about a minute by hand,
and the restarted Steam gets a 10-minute work limit of its own, so a stall
seen late in the tap's, as after a game update, can still be mended. The
rule does not fire on a slow download, because the game stays on the
schedule until every download for it ends. It does not fire when Steam
updated itself and lost the tap (ADR-0037), because the launch log then
has no step about the game. "Result Suspended" alone does not make a
stall.

Steam is started again only when it has started (`SteamStartup` says it
is ready, ADR-0037), has signed in (#182), and runs no new reaper for the
game. A stall seen while Steam is updating itself, or runs a new reaper
for the game, is waited for as work, and Steam is started again at a
later look once it can be. A stall seen while Steam's sign-in is turned
down, or while it cannot reach its servers, ends the wait at that look by
#182's rules: what Steam still needs must come from its servers, and
#182's minute from the tap has always passed by then. The journal names
the sign-in or the connection, and the grown-up screen adds no line.

To start Steam again, `SteamRestart`:

1. Asks the child's systemd whether `cairn-steam` is active. If it is not,
   it stops nothing. Asked to shut down when it is not running, Steam
   starts instead, and only the client the launcher started at login is
   its to stop. That leaves alone a Steam that a tile started, and the
   dev PC's own Steam.
2. Runs `steam -shutdown`, so Steam saves its state as it quits.
3. Asks again every second, for up to 25 s as `cairn-steam-visit` waits
   for a child's Steam, until the service is `inactive` or `failed`. A
   service started with `--collect` has no process left then, and its
   name is free.
4. Starts Steam with `SteamAtLogin`'s command, as at login.

It never kills Steam. Logging the child out ends it for certain, and that
is what the journal asks for when the restart does not help.

Once Steam runs again, only what the new client writes counts, in both
logs. The tap is sent again by ADR-0037's rule: at the first look at least
3 s after the new client's own start command, once. Until the new client
takes the tap, the launch waits as work, so "Getting it ready" stays, even
while the old client writes that its launch failed as it stopped. A
restarted client that cannot reach its servers gets #182's minute from the
restart, not from the tap.

**If the restart does not help, the wait ends soon.** The launch ends on
the grown-up screen at the next look after any of these:

- Steam could not be started again.
- Steam, started again and ready, has not taken the tap 2 minutes after its
  own start command, or 2 minutes after it was started if it never runs
  that command. Starting or updating itself before that is work, under a
  10-minute limit counted from the restart.
- The stall comes back after the tap sent again. There is no second
  restart in the same tap.

A game that still never comes after a good second tap ends by the 2-minute
rule after the last work, as before, and the journal says that starting
Steam again did not bring it. Steam takes a later tap on a game it keeps
stuck and writes no step for it, only the tap's own line, so that tap ends
at its first look. A game counts as kept stuck from the first look that
sees its stall, also when the tap ends before Steam is started again, until
Steam writes a step for it or is started again. Each of these ends with one
more line on the grown-up screen, under "… did not start.": "Log out and
back in, then try it again." (ADR-0045), unless Steam's logs gave another
reason.

The journal says:

1. "Steam stopped getting Pajama Sam 2 ready; starting Steam again."
2. "Steam is not running as the launcher started it, so it was not started
   again."
3. "Steam did not stop when asked, so it was not started again."
4. "Steam could not be started again."
5. "Steam stopped and was started again."
6. "Steam started again without taking Pajama Sam 2; asking again."
   (ADR-0037)
7. "Steam stopped getting Pajama Sam 2 ready, so Pajama Sam 2 did not
   start. Log the child out and back in, then try it again." This comes
   when the wait ends after a stall, or on a later tap of a game Steam
   keeps stuck, and Steam gave no other reason. When Steam was started
   again, took the tap and went on, and the game still did not come, it
   says instead: "Starting Steam again did not bring Pajama Sam 2. Log the
   child out and back in, then try it again." A refused sign-in, no
   connection, a question or a refusal is named instead of either, as
   before.
8. "Nothing of Pajama Sam 2 came on the screen in time." (ADR-0030)

`systemctl --user restart cairn-steam` would end Steam with a signal, not
with its own shutdown that saves its state. A longer wait would still
never bring soldier.

Consequences:

- On the VM, a first tap that stops this way should bring the game about 3
  minutes after the tap, with "Getting it ready" throughout.
- A tap that Steam is started again for can wait one work limit more than
  before: about 22 minutes at the most, when the stall is seen near the end
  of the tap's 10 minutes and the restarted Steam works for all of its own.
- The rule depends on the wording of two Steam logs. If Valve changes it,
  the stall is not seen and the launcher waits as before: a lost feature,
  not a wrong one.
- Only `cairn-steam` is ever stopped. A Steam that will not stop is left
  for logging out to end.
- Both logs are read only when a grace ends.
- A stall inside a "Steam for" visit is not handled.
- Fetching each child's tools ahead of time (#181) would make the stall
  rare.

Tested in C++ with the VM's log lines. `SteamContentLog` finds the stuck
run's removal, and loses it to every later line that means Steam went on;
other games' downloads, Steam's own ticket, state, space and rate lines
change nothing; a tool still downloading, or a shader cache's download
before its scheduler line, is not the end. `SteamStall` sees the stuck run
after a minute and not a second before, never the working run, nor a
question, a refusal, a started game or no word; asks for one restart in
each tap; waits for a Steam that is starting or updating itself again, and
gives one that has started 2 minutes from its own start command; is stuck
after a failed restart or a second stall; and remembers a stalled game for
a later tap, also when its tap ended before Steam was started again, until
Steam writes a step for it or is started again. `SteamRestart` runs against
stand-ins: a Steam the launcher started stops and starts again with the
login's command, one it did not start is never told to shut down, one that
will not stop is not started again, a service still stopping is waited for,
a failed start says so, and a restart cut short by the launcher ending says
nothing more. `SteamGameWait` restarts once, keeps "Getting it ready" while
Steam stops and starts again, sends the tap again once, and ends the wait
after a second stall or a failed restart; after a restart that went on but
brought no window it still says logging out would help, with its own
journal line; it never restarts a Steam that is updating itself, offline or
running a new reaper, and restarts one once it has finished updating; a
stall seen while Steam cannot reach its servers, or while its sign-in is
turned down, ends the wait on that reason, with its journal line and no
log-out line; a restarted Steam gets its own offline wait, and its own work
limit when the stall came late in the tap's. Three `AppLauncher` tests run
the stuck run to the game's window with one restart and one tap again, a
stall that comes back, and a Steam the launcher did not start; another runs
a restart after which Steam gets the game ready and no window comes, to the
grown-up screen with the line; another runs the working run, which is never
stopped, to the game's window; another has a later tap of the stuck game
end at its first look, and another a refused sign-in after the restart.

Checked on the test VM on 2026-10-30, with scout and soldier taken out of
a child's Steam and this change's build (#206). The first tap on Pajama
Sam 2, at 21:04:00, fetched scout, and Steam took the game off its
schedule at 21:04:28. At 21:05:30, 62 seconds later, the launcher found
the launch stopped and started Steam again, which took 3 seconds. Once the
new client had started, the launcher sent the tap again at 21:06:00, and
Steam fetched soldier in 38 seconds. The game started at 21:06:42, 2
minutes 42 seconds after the tap, with "Getting it ready" on the screen
throughout and no grown-up.

## A question Steam keeps (2026-10-31, #211)

On the test VM on 2026-10-31 a child's Steam lost the network after it had
signed in. A tap on Pajama Sam 2, a game with Steam Cloud saves, met the
cloud question and ended on the grown-up screen, as above. Steam signed in
again within a minute, but it kept the question. Each later tap on the game
made Steam write only the tap's own `ExecCommandLine` line and nothing
more, so the journal said only "Nothing of Pajama Sam 2 came on the screen
in time." Other games still started. Logging the child out and back in
freed the game, and the next tap started it a second later.

**The launcher remembers a question for its game.** `SteamQuestions` keeps
each game whose launch stood at a question when the launcher last looked.
A later tap on that game that Steam takes without writing a step is the
same question. The journal says "Steam is waiting for an answer about
Pajama Sam 2 on a window the kiosk hides." again, and the tap ends at its
first look. Steam's sign-in does not decide the wait then, as for a game
Steam has in hand, because the connection coming back does not free the
game. It decides only whether the grown-up screen adds a line (ADR-0045).
The wait ends the same way whether Steam cannot reach its servers or its
sign-in was turned down: a held game names the question either way, and a
tap on another game still names the sign-in. Logging the child out, which
both need, frees the game, and the next tap names the sign-in if that is
still wrong. Steam writes the same single line for an app id it will not
launch at all, so a tap with no step is a question only for a game Steam
asked one about.

A game is forgotten when Steam writes another step for it, when the launch
log shows a new client starting (its own start command, a tap that started
it, or a new log), or when the launcher has started Steam again, for any
tap. A Steam the launcher could not start again may still be running with
its questions, so they are kept. Logging the child out ends the launcher,
and with it everything it remembered.

Since 2026-10-31, once Steam has signed in again, a later tap on a game
the cloud question holds adds "Log out and back in, then try it again."
to the grown-up screen, and the journal's line says the same (ADR-0045,
"The cloud question, once Steam has signed in again"). For any other
question the screen adds no line.

Tested in C++: a later tap on the questioned game is the question at every
look once Steam has taken the tap, while Steam is still offline and once it
has signed in again; a game never asked about is not, nor another game
while one is held; each game keeps its own question; a step for the game,
each kind of new client, and starting Steam again, for this tap or an
earlier one, each forget it, and a restart that failed does not; and a
question asked again holds the game again. An `AppLauncher` test runs the
VM's case: the first tap and each later one end on the grown-up screen
with the question in the journal; ADR-0045 says which of them also show
its line.

Run on the test VM on 2026-10-31, with #230's launcher laid over `/usr`,
before the grown-up screen had a line for the cloud question.
With ada's Steam signed in and the network taken down, a tap on
Pajama Sam 2 met the cloud question and ended at its first look, 15
seconds after the tap, with the question in the journal. Steam signed in
again a second after the network came back. A tap on Test Game Three,
whose app id Steam will not launch, then logged only "Nothing of Test
Game Three came on the screen in time." The next tap on Pajama Sam 2
ended at its first look, 15 seconds after the tap, on the grown-up screen
with no line, and the journal said "Steam is waiting for an answer about
Pajama Sam 2: Thunder And Lightning Aren't So Frightening on a window the
kiosk hides." Arthur's Birthday then started 5 seconds after its tap.
Once ada had logged out and back in, Pajama Sam 2 started a second after
the tap. There was no AVC denial.

## A question asked offline (2026-11-03, #274)

On the test VM on 2026-11-03 (ADR-0049, "Run on 2026-11-03", check 8) a
child's Steam started with the network down. A tap on Freddi Fish 2, a
game with Steam Cloud saves, was taken, and Steam waited on a question the
kiosk hides. Its sign-in failed with `No Connection` after it had named
the game, so by the rule above the sign-in no longer decided the reason.
The journal said only "Steam is waiting for an answer about … on a window
the kiosk hides." Nothing said the internet was down. Which question it
was is not known yet: the record does not keep Steam's own line.

**The journal names the internet beside the question.** The wait does not
change: once Steam's log names the game, its sign-in still does not decide
it. But when the launch stands at a question and Steam's sign-in says
`No Connection` at the last look, the journal's sentence says both. (So
does any other reason Steam retries by itself, such as `Service
Unavailable` or `Timeout`; the journal's existing "could not reach the
internet" sentence already counts those the same way.) For the cloud
question (`SynchronizingCloud "syncfailed"`) it says "Steam could not
reach the internet to check the cloud saves for …, so the game did not
start. Steam is waiting for an answer about it on a window the kiosk
hides." For any other question it says "Steam could not reach the
internet, and is waiting for an answer about … on a window the kiosk
hides.", since nothing shows the internet caused that one. The same holds
for a later tap on a game a question still holds while Steam is offline.

The grown-up screen does not change: no line, because logging out does
not help while the computer is offline (ADR-0045, ADR-0049 check 8). A
refused sign-in still comes first.

Whether a child can play such a game offline is not decided here (#274).

Tested in C++: both sentences, and that being offline adds nothing when
Steam refused to start the game, or is still working on it; the VM's case, ended by Steam's startup time with
the cloud question and `No Connection`, names the internet; and a held
cloud question while Steam is still offline does too, and so does a held
other question, which names the question alone once Steam signs in again.

## What Steam asks, and a wait that is no question (2026-12-24)

On the kids' laptop on 2026-12-24 a child tapped a game that was new
there. The tap ended on the grown-up screen, and the journal said "Steam
is waiting for an answer about … on a window the kiosk hides." It did not
say what the question was. Opened from the grown-up's login (ADR-0049) and
told to play the game, the child's Steam asked which launch option to use,
the game or its editor. Read in Steam's client, it asks that at every
start until "Always use this option" is ticked. After the question was
answered there, the game started for the child, as the maintainer reported
on 2026-12-27 (ADR-0049, "Seen on the kids' laptop, December 2026").

Steam's log does name the question, and the launcher dropped the name. It
also dropped the number Steam gives when it refuses a launch.

**The journal says what Steam asks.** One sentence follows the one above,
by the step Steam's log names:

| Steam's log: waiting for user response to | The journal adds |
|---|---|
| `SynchronizingCloud "syncfailed"` | It could not check the game's cloud saves. |
| `SynchronizingCloud "cloudconflict"` | It asks which of the game's saves to keep: the ones on this computer or the ones in Steam Cloud. |
| `SynchronizingCloud "pendingcloudsessions"` | It says the save from the last time the game was played is not in Steam Cloud yet. |
| `ShowEula` | It asks someone to accept the game's licence. |
| `ShowLaunchOption` | It asks which of the game's launch options to use. |
| `ShowInterstitials` | It shows a notice about the game first, such as one about game controllers. |
| `KickingOtherSession` | It says the same Steam account is playing on another computer. |
| `RunningInstallScript` | It says a step that sets the game up failed, and asks whether to go on. |

The names are the ones Steam's own client handles, read in its December
2026 build on the development laptop. Of these, saved logs hold only the
first and `ShowInterstitials`; the others are not yet seen in a log. For
any other name the journal says what it said before, so a name Valve
changes loses the words and not the reason. Where the journal names the
internet for the cloud question (#274), that sentence says it already and
does not change.

**The journal says why Steam refused, by its number:** "Steam refused to
start … (Steam error 33). Someone else in the family is playing it." Steam
gave that number on the kids' laptop while another account played the
family's one copy (`docs/research/shared-steam-library.md`). The launcher
has words for 12 (not enough free disk space), 18 (not installed), 33 and
45 (parental controls), whose meaning Steam's own texts give. Any other
number stands alone. Only the number is kept: the text Steam writes after
it can be the path of the game's program, with the child's login in it.

**Preparing a game's shaders is work, not a question.** Before some games
Steam writes `waiting for user response to ProcessingShaderCache`. Its
window shows the progress and offers to skip it, and Steam goes on by
itself when the shaders are ready. The development laptop's log has 20
such waits, from October to December 2026. Sixteen went on by themselves,
eight of them after more than 15 seconds, and two after more than ten
minutes (927 and 1,905 seconds). One was skipped, and after three the game
was launched afresh. The launcher took such a wait for a question, so a
tap ended at the next look, and the journal named an answer Steam did not
need. Now it counts as work: the launch waits, within the ten minutes work
gets, the starting screen says "Getting it ready.", and the game starts
when the shaders are done.

**A wait that ends with Steam still at work says so:** "Steam was still
getting … ready when the launcher stopped waiting for it." That covers a
long download too. The journal gave no reason before.

A later tap on a game whose shaders Steam is still preparing is waited for
as work again, when Steam takes the tap and writes no step for it.
`SteamQuestions` remembers this wait as it does a question. Whether Steam
writes a step for such a tap is not yet seen; if it does, that step
decides. A later tap on a game Steam is still downloading is not
remembered, and ends at its first look as before unless Steam writes a
step.

A game is remembered only until Steam goes on with it or a new client
starts. The launcher reads the log once more when the next tile is
pressed, since the game's window may have come before its next look. A new
client that starts while the old one was preparing the shaders gets the
tap sent again, as after any lost tap (ADR-0037).

The grown-up screen gets no new line. Telling the Guardian in Family what
Steam asks is left for a later change.

Tested in C++. Each name gives its question, and an unknown, cut or empty
one gives the old sentence. The number outlives the line `changed task to
Failed` that follows it, and a refusal with a path beside its number
leaves no path in the journal. A shader wait keeps the launch going over
several looks until the game starts, past the limit gives the new
sentence, and is waited for again at a later tap, but not once the game
has started or a new client has. A question still ends the launch at the
next look. Not run in the VM or on the kids' laptop.

## Record: the kids' laptop, 2026-10-27

The laptop ran the launcher from main at 22062c3 (#160 and #162), built
and installed by hand before it moved to the image. That has this ADR's
wait and sentence, and none of the sections above dated after 2026-10-20.

One of the children logged in at 17:58. Steam first installed an update
of its own client and downloaded another 424 MB (#183). At 18:12 the
child tapped Arthur's Teacher Trouble. Before it could start the game,
Steam had to update two of its tools, Steam Linux Runtime 2.0 (soldier)
and 1.0 (scout). At 18:12:29, when the first grace ended, the launcher
wrote "Steam is getting Arthur's Teacher Trouble ready before it
starts." to the journal. It writes that line in the same step that puts
the sentence on the starting screen. By Steam's own log, read that
evening, the game's process started at 18:14:20, about two minutes
after the tap, and its window took over. The launcher wrote nothing more
about the tap, so no grown-up screen came.

Steam updated its tools, not the game itself. The ADR was written from
such a case (Arthur's Birthday, under Context), and the launcher reads
both the same way: a step in Steam's log about the game. The maintainer
decided on 2026-11-20 that this meets the condition.

Not seen on the laptop: an update to a game itself, and the cases the
later sections handle (#182, #206, #211, #274). The VM runs in those
sections are their record.

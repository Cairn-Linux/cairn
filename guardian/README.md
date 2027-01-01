# guardian

The Guardian's side of Cairn (ROADMAP P1-5). So far it has three pieces:

- **The Guardian tool**, "Family" in a Guardian's application menu
  and in System Settings (ADR-0040, ADR-0043). Its Children page lists
  the family's children with their levels, adds a child, moves a child
  to another level and changes a child's name (ADR-0056) and language
  (ADR-0058). Its Games page chooses the games on each
  child's own list (ADR-0041). Its Your account page changes the
  Guardian's own password and picture (ADR-0043). Its Notices page says
  which Steam games did not start for a child, and what Steam said
  (ADR-0065), and when wrong passwords were typed, and whether an account
  locked (ADR-0054). Its About page says what Cairn Linux is, with a button
  for Cairn's website, what it is built on, with Fedora's notice, and
  where the licences are (ADR-0040).
- **`cairn-family`**, the root command under it that makes a child's
  account, sets a child's level (ADR-0039), name (ADR-0056) and language
  (ADR-0058) and gives
  children their games (ADR-0041). The family's setup on the image runs it too.
- **Steam for a child**, a small window that opens a child's own Steam
  from the Guardian's own Plasma login, to sign the child in, switch the
  account or change Steam's settings (ADR-0032, proposed).

## Family

`/usr/bin/cairn-guardian`, from the "Family" entry in the menu. Like the
Steam window, only the `cairn-guardian` group may run it, and the entry
names it as its `TryExec`, so no one else's menu shows it. It is on the
image only: hand provisioning installs neither it nor `cairn-family`.
The entry's words name every page, "Children, games, your account,
notices and about",
and its keywords include games and Steam, so a search in the menu for
either finds it.

Five buttons above the page, **Children**, **Games**, **Your
account**, **Notices** and **About**, move between its pages. The
window as it opens has room for the five on one line: in the brand font
they need about 645 px of its 672 px row, measured from the font's file
and not yet seen on an image. In a narrower window, the smallest one
too, About goes on to a second line, and the page below has that much
less room. The window opens on Children, with
the keyboard on its button, so Tab and Shift+Tab start there (#242).

System Settings lists it too, as "Family" under System, where Plasma's
Users page was: the image hides that page with KDE Kiosk
(`build_files/hide-users-page.sh` adds `kcm_users=false` to
`/etc/xdg/kdeglobals`), so the family's accounts are changed here and
nowhere else in Plasma (ADR-0043). The entry,
`/usr/share/plasma/systemsettings/externalmodules/cairn-guardian-settings.desktop`,
runs the same wrapper.

The Children page:

1. Lists every child Cairn made, in the order their accounts were made,
   with their name, level and language. A child at level 3 or 4 shows
   that level. A child no language was chosen for shows "Language: the
   computer's own". The page reads the accounts again each time it is
   shown, each time Family comes back to the front, and before each
   change, so a child removed in a terminal while Family was open is
   off the list and no longer holds their name. That read leaves an
   open name field, open languages and the Add a child form as they
   were, puts the keyboard back on the control it was on and keeps
   that control in sight, and does not happen while a change waits
   for its password. A child who is gone from the list takes their
   open name field or languages with them.
   The sentence under the rows, for the last change, stays while each
   child it is about is as the list showed them when it was written,
   whatever else changed in the family. It goes, and the box with it,
   once a read finds one of them gone from the list, back on it, or
   there with another name, level or language. So "Cy can log in now"
   goes when Cy's account is removed in a terminal, and "Cy is not a
   child's account on this computer" goes when Cy is added again. A
   sentence is about the child whose row's button was pressed, or the
   child Add a child made or asked the password to make, and about a
   child it names as having the name already. The read that follows a
   change's answer writes that change's sentence and never takes it
   away. A sentence about no child is taken away by no read: "Type the
   child's name first.", or a name Add a child refuses before any
   password because it holds a colon. A grown-up's name refused, for a
   new child or for a child's new name, stays even when that grown-up's
   account is removed or renamed in a terminal meanwhile; pressing Add
   or Save name again reads the accounts and answers for the family as
   it is. When a terminal has given two children one name, a refusal
   of that name follows the first of them on the list, and goes when
   that one changes, though the other still has the name.
2. **Move to level N** beside each child, for each level the page can
   give, 1 or 2. Up or down, the button and the sentence after it read
   the same (DESIGN §3). The new level starts the next time the child
   logs in, because PAM and the session read the groups at login.
3. **Change name** beside each child, at any level, opens a field under
   the row with the child's name in it, and **Save name** and
   **Cancel**; Enter saves and Escape cancels. A child cannot change
   their own name (ADR-0056), so this is how a name changes. The full
   name the child has already, an empty name, and a name another child
   on the list or a grown-up has, whatever the case of its letters, are
   refused before any password, so two children never share a name and
   no child looks like a grown-up (#212, #292). The refusal names the
   child or grown-up as the list shows them. Once the name is in place: "Ada is called Ada Lovelace now,
   on the login screen and in Family." The child's "Steam for" entry in
   the Guardian's menu takes the new name too. A name a child set for
   themselves before this image stays until it is changed here. Family
   cannot change a child's picture.
4. **Change language** beside each child, at any level, opens a button
   under the row for each language Family offers but the child's own,
   English (US) and English (UK) for now, and **Cancel**; Escape cancels.
   One name or language field is open at a time. Above the buttons:
   "Their screens are in this language from the next time they log in.
   The way to change it is hidden from children." A child's settings
   show no way to change their language (ADR-0058), so a Guardian
   changes it here. A program a child with a terminal starts can still
   be given another, and so can the session of an L3 child who writes
   a start-up script; L4 was not tried. Once it is in place: "Ada's
   language is English (UK) now. It starts the next time Ada logs in."
   A refusal, such as a closed password box, leaves the buttons open
   to try again.
5. **Add a child:** the name for the login tile, and level 1 or 2.
   Levels 3 and 4 show under them with the word "Planned" and a
   sentence each on what they will be: "A desktop with limits, and a
   real terminal." and "The full desktop and terminal, with a
   grown-up's controls still in place." They are words on the page,
   with no card or ring, and cannot be chosen by a tap, a key or a
   screen reader. Tab stops on each, so that a screen reader speaks
   them, and the keyboard's outline shows round one only then; this is
   not yet tried with a real screen reader. A
   name a child on the list already has, whatever the case of its
   letters, is refused before any password: "Cy already has an account
   on this computer. To add another child, give them a different name,
   such as one with an initial." Two children with one name would look
   the same on every screen (#212). A grown-up's name is refused the
   same way (#292). The window makes the account's own
   short name from the name, such as `zoe` from "Zoë", and asks for one
   only when the name has no letters a to z. If an account or a group
   already has it, it uses `zoe2`, `zoe3` and so on, so it never names
   an existing child.
5. Each change runs `cairn-family` through `pkexec`, which asks for the
   Guardian's password every time. Every control waits until the answer
   is in, and one sentence says what happened, or why nothing changed and
   what to do next. A refusal leaves the form, or the new name, as it
   was.
6. An add that failed may have made the account, so the child is on the
   list. Adding the same name again, whatever the case of its letters,
   finishes that add rather than being refused. Family remembers the
   failed add only while it stays open.

The Games page (ADR-0041):

1. Pick a child. The first child is picked when the page opens.
2. A grid shows every game in the shared folder, from
   `/var/lib/cairn/games.json`, with its picture from
   `/var/lib/cairn/game-pictures`, found by its app id as the child's tile
   finds it (ADR-0047), and its title as plain text. The games on that
   child's own list, `/var/lib/cairn/games/<login>.json`, are highlighted
   and marked "On the list". That file is what the child's launcher reads,
   so the highlighted games are the child's game tiles. A game on the
   child's list that the shared folder no longer has still shows, last,
   marked "On the list, no longer shared", with the picture the picture
   step keeps for it. A child with no file has no games, as a new child
   does. A game without a picture says that a child's tile shows its
   name, and what helps: open Steam in your own login, then press **Look
   for new games**, and if it still has none, the journal says why.
3. A tap on a game, or Space or Enter, puts it on the list or takes it
   off. A key held down counts once. Nothing is saved yet: the card says
   "Added, not saved yet" or "Taken off, not saved yet", the child's name
   above says "not saved", and a sentence names every child with changes.
   When that sentence comes or goes above the grid, the page scrolls by
   as much, so the card stays where it was in the window, under the
   pointer (#219). So does a card cut off at the page's edge, or close
   to it. The focus a tap gives it would scroll it into full view, but
   the card turns first, so the page scrolls that back too. Tab, which
   turns nothing, still brings a card into full view. The parent can
   change several children and save once. **Put back as saved** undoes
   the changes for the child picked.
4. **Save** runs `cairn-family save-games` through `pkexec` once, with
   each changed child's whole new list, so one password covers the whole
   Save. It is ready only when there is something to save, and **Put
   back as saved** only when the child picked has a change. Save opens a
   progress window over the whole Family window, so nothing else changes
   meanwhile. It says what the Save is doing, such as "Copying games for
   Ada.", names each game as it is copied, read from the command's lines
   as they come, and while any Save runs says "Do not log out or close
   the lid until this is finished." It also says while Steam's tools are
   taken from the Guardian's own Steam, and copied into a child's Steam
   with their games, usually a few seconds each (ADR-0046). A Save that
   only takes games off copies nothing and takes no lock, but logging out
   would still end it before the lists are written. Then one sentence
   says it was saved, or why nothing was, and one for each child says
   what their list holds now, what held their new games back, which game
   was not given and why, and what their copy did with Steam's tools:
   copied them, may still lack one, or found none to copy. A Save in
   which a tool could not be taken from the Guardian's Steam says that
   once. After a Save or a look, the window names each shared game
   without a picture by its title and says what helps. A game whose
   picture Cairn could not use is named in a sentence of its own. When
   the pictures could not all be copied, it says that instead and names
   no game (ADR-0047). When a sentence about the pictures, the full
   games list or Steam's tools has its reason in the journal, the first
   paragraph ends by pointing there, once. **Close**, or Escape once it
   has ended, puts it away. Close stays in sight at the bottom of the
   window; when the words are taller than the window has room for, they
   scroll beside a thin bar (#218). Once the Save has ended, Close has
   the keyboard, and Up, Down, Page Up and Page Down scroll the words
   (#243). A child's games that could not be given stay chosen, so
   pressing Save again tries them again. A closed password box keeps
   every change. The page reads everything again after each Save.
5. **Look for new games** runs `cairn-family save-games` with no child
   named, which changes no list but makes the full games list, the
   pictures and the tools folder again from the Guardian's own Steam, so
   a game just installed shows. Save does that too. Both run
   `save-games`, and pkexec tells Cairn's actions apart only by the
   command's first argument, so both password boxes say "A grown-up's
   password is needed to look for new games, or to change which games a
   child has." Afterwards the window names each game that was not on the
   page when the look began, such as "New games: Spy Fox 2.", or says
   "No new games." When the full games list could not be made, it opens
   by saying so (#227), and says nothing about new games, since which
   games are new is not known then.
6. **Open Steam for <child>** opens the same window as the "Steam for
   <child>" menu entry, as a program of its own. If it cannot be
   started, the reason is under `-t cairn-guardian`; if it started and
   then stopped, under `-t cairn-steam-for`.
7. With no children, or no games in the shared folder yet, it says what
   to do instead. It reads everything again each time it is shown.
8. A game installed in the Guardian's own Steam library, rather than the
   shared folder, is named, with how to move it in Steam's Settings,
   under Storage. The window looks in the places kidscan looks for Steam
   in the Guardian's home, and in every library that Steam's
   `libraryfolders.vdf` lists, but the shared folder. It leaves out
   Steam's runtimes and Proton by kidscan's rule, and any game the
   shared folder already has.

The Your account page (ADR-0043):

1. The Guardian's name and picture. With no picture, its frame says
   "No picture yet".
2. KDE's own pictures from `/usr/share/plasma/avatars`, its drawings and
   then the photos in its `photos` folder, and **Choose a picture of
   your own**, Qt's file dialog. The image leaves only KDE's pictures
   there: `build_files/kde-pictures.sh` removes the game art Bazzite
   adds. A tap makes the picture a square of at most 256 pixels and
   hands it to AccountsService (`SetIconFile`), with no password;
   Plasma's lock screen shows it. Cairn's login screen draws first
   letters instead.
3. **Password:** the new password twice, then **Change password**.
   Both are checked first: not empty, the same, at most 128 characters,
   no tab or line break. Then `cairn-family set-own-password` runs
   through `pkexec`, with the new password on its standard input, and
   polkit asks for the password in use now (`auth_self`). Once it is
   changed both fields are emptied; after a refusal they stay, so a
   slip is mended without typing both again.
4. **KDE Wallet:** once a new password is in place, a card under its
   sentence offers to change KDE Wallet's password too, as Plasma's
   Users page did. It comes only when kwalletd, asked over D-Bus, says
   KWallet is on and has the wallet `pam_kwallet` opens at login; with
   no such wallet, KWallet off or no kwalletd, nothing is offered and
   nothing is said. **Change the wallet's password** asks kwalletd,
   whose own box asks for the passwords, which Family never sees.
   **Leave it as it is**, a new picture or another password ends the
   offer, and only the next new password brings it back. After either
   button the keyboard is on **Change password**, where a key still
   held down does nothing. In a window too short for the sentence and
   the card, the sentence's top stays in sight, with the card's start
   under it.
5. One sentence under each part says what happened, or why nothing
   changed and what to do next, and the window scrolls to it.

A child who is logged in has their games greyed and blurred under a
card: "Ada is still logged in. Log Ada out, then choose their games."
Their games, Put back and Open Steam wait; the other children and Look
for new games do not. **Log Ada out** warns that anything unsaved in
Ada's games or programs is lost, with focus on **Not now**, then runs
`cairn-family log-out ada` through `pkexec`, with its own password. It
only logs Ada out. The page asks systemd-logind who is logged in, and
asks again when logind says a session came or went, so the card goes as
soon as Ada is out. When a program of Ada's would not close, the card
says to restart the computer. A child who logs in while their changes
wait keeps them, but Save waits, for every child, until they are logged
out, and the page says why; their Put back waits too, so logging them
out is the way on. A child who logs in after the page looked is still held
`logged-in` by `cairn-family`, and the Save's result says so.

The Notices page starts with "Steam games that did not start" (ADR-0065):

1. One card for each game that did not start for a child and has not
   started since, newest first, at most three for each child, with a line
   for how many more there are. It says which game, which child, when,
   what Steam said, and what to do where that was seen to work.
2. The child's launcher writes the records, so anything in the child's
   login could write one. Each is believed only about the account that
   wrote it (`_UID`), only about a game on that child's list, whose title
   Family takes from there, and only as a reason from a fixed list. The
   page says over the cards that a false one is possible.
3. When there are notices about wrong passwords too, a line at the top
   says they are further down.
4. With no card it says which it is: no record of a Steam game at all,
   none waiting for a grown-up, a journal this account may not read, or a
   child whose record or list could not be read.

Under it are the wrong passwords (ADR-0054):

1. "Wrong passwords in the last 30 days": one card for each time wrong
   passwords were typed for an account on this computer, newest first,
   for every account, the Guardian's own, other Guardians', children's
   and accounts outside the family. Tries for one account from one place
   and one login, each within faillock's 15 minutes of the last, are one
   card: "The password of Ben (ben) was typed wrong 3 times with su, from
   the login of Ada (ada), on Wednesday, 4 November 2026, from 16:02 to
   16:05."
2. The places are the login screen, the account's own login (the lock
   screen, or another program run there), sudo, su, a password box and a
   text console. Any other program is named, "by another program
   (sshd-session)", never left out.
3. A lock says so, for how long and until when: "That locked the account
   for 10 minutes, at every password prompt. The right password did not
   work until about 16:15." Tries during a lock may have been the right
   password, so they are counted apart and never called wrong: "It was
   tried twice more while it was locked." Each lock goes on the card of
   the tries that caused it, and a wrong try after it ended starts a new
   card. A lock with fewer wrong passwords than faillock's `deny`, or
   none, such as one from wrong fingers at the lock screen, says that
   tries elsewhere and fingers count too.
   The page works each lock out from the tries with faillock's own rule,
   so a lock pam_faillock 1.7.2 made without writing a word (one that
   starts within 15 minutes of an ended lock) still shows; a lock in the
   journal while the page counted the account locked means someone ran
   `faillock --reset`, and, when a try's process wrote that lock, only as
   many refused tries as it needs become wrong ones. A lock no password
   try explains, such as wrong fingers, leaves refused tries refused. A
   level 1 or 2 child's login at the login screen asks no password, so it
   never counts as the right password. Their kiosk has no lock screen
   and faillock never stops their login, so a lock-screen lock or try
   for one locks nothing that matters and is never shown, real or
   forged. When a person's own journal file cannot be read, a lock
   worked out at their lock screen still shows.
4. A child at level 1 or 2 has no password, so a try on their account
   reads "Someone tried to use the account of Ada (ada) …".
5. A name that is no account on this computer, as a text console's
   login takes it, is never shown: "a login name that is not an account
   on this computer". (su refuses such a name before it asks for a
   password, and sudo asks for its caller's own, so neither makes a try
   for one.)
   Every name on the page is an account's own name, and every word is
   plain text. A full name always has its login name beside it, because
   a child can change their own full name with no password: a child who
   calls themselves "Mum" shows as "Mum (ben)".
6. Under the list, once, how faillock locks, from `faillock.conf`, and
   what to do. When the journal is shorter than 30 days, it says how far
   back it goes; when this account cannot read it (not in `wheel`), or
   journalctl fails, it says so rather than show an empty list.
7. The keyboard reads the page: Tab goes from the Notices button to the
   words over the Steam games, or in their place when there are none, then
   to each card in turn and last to the words under them, scrolling each
   into sight; Down and Up go to the next card and the one before; Page
   Down and Page Up scroll the page; when the card with the keyboard
   leaves the window, even in part, the keyboard goes on to the card ahead
   that shows most, and the page scrolls to show it whole.

It reads the journal each time the page is shown, as the Guardian:
systemd lets `wheel` read every journal file. It takes only the audit
records of failed password checks and faillock's locks, which a child
cannot write, and faillock's line from the lock screen, believed only
from the lock screen's program running as root or as the account it
names. Family keeps no copy, and nothing leaves the computer. Children
never see the page.

The About page (ADR-0040, "The About page"):

1. Says what Cairn Linux is, in two sentences: the system on this
   computer, made for children, with a grown-up in charge. Under them,
   a button, "Open cairnlinux.com in your web browser".
2. Shows "Version: " and Cairn's own version when the image's
   `/usr/lib/os-release` has `IMAGE_VERSION` and its `ID` is `cairn`.
   The image's build writes that key when it is given a version
   (since 2026-11-15); a computer whose image has none reads "This
   copy of Cairn Linux does not say which version it is." Fedora's
   number is never shown as Cairn's version. Under a version is a
   button, "Copy the version" (since 2026-12-09, #327). A press puts
   the version alone on the desktop's clipboard, to paste into a
   message, and one sentence under the button says that it is copied,
   or that it could not be.
3. Under "What it is built on": that Cairn Linux is built on Bazzite, a
   Universal Blue image derived from Fedora® Linux, and is not
   affiliated with, endorsed by, or supported by Bazzite, Universal
   Blue, Red Hat or the Fedora Project. Then Fedora's notice in the
   README's words, with https://fedoraproject.org/ written out. Then
   "This copy is derived from Fedora Linux 45.", with `VERSION_ID` from
   the same file, when `ID` is `cairn` and the value is 1 to 4 digits.
   Then Fedora's attribution statement.
4. Under "Licences": the licence sentences, after the README's. Then
   the folder with the full texts, `/usr/share/licenses/cairn`, and what
   each of its four files is, when all four are there as plain files;
   otherwise "The full texts could not be found on this computer." Then
   that the rest of the system is other projects' software, with its
   packages' licences in `/usr/share/licenses`.
5. Has three buttons that open something. "Open cairnlinux.com in
   your web browser" asks
   the desktop to open https://cairnlinux.com/, Cairn's own website, in
   the parent's own browser; the site has no documentation section yet,
   so it is the home page. "Open fedoraproject.org in your web browser"
   asks it to open Fedora's address the same way. "Open the folder with
   the full texts" asks it to open the licence folder, and shows only
   when the folder was found. Each does so only when a parent presses
   it, and the two web addresses are fixed in the program. When Qt answers
   that it could start nothing, one sentence under that button says so,
   and the window scrolls to it. Under Wayland, which the image uses,
   Qt answers yes whatever happened, so on the image that sentence is
   not expected to show (ADR-0040, "The web addresses, and the three
   buttons").
6. The keyboard reads it: Tab stops on each block of words and each
   button from top to bottom, scrolling each into sight, and Up, Down,
   Page Up and Page Down scroll the page from any of them.

It reads `os-release` and looks at the licence folder once, when Family
starts; neither changes until the computer starts another image. Nothing
is looked up, fetched or checked before a button is pressed, not even
whether a web browser is installed, and Family itself makes no network
call. Every block is plain text, and the version, the number, Fedora's
address and the path are put into their sentences by the program, so
nothing read from a file is ever markup. Children never see the page.
It is tested, and not yet seen on the VM or on an image. The copy
button was pressed once outside the tests, under Wayland in a headless
labwc on the dev PC (2026-12-09): another program could paste the
version while Family ran, and not after it was closed. It has not been
tried under Plasma.

The window's notes and the error output of `cairn-family`'s tools go to
the journal:

```sh
journalctl -t cairn-guardian -t cairn-family --since today
```

## Steam for a child

Provisioning puts a "Steam for <child>" entry in the application menu for
each child. Only a Guardian's menu shows them: the entry names
`/usr/local/bin/cairn-steam-for` (`/usr/bin/cairn-steam-for` in the
image, ADR-0038) as its `TryExec`, which only the
`cairn-guardian` group may run, and Plasma's menu leaves out an entry whose
program the account cannot run. The window:

1. Says what opening the child's Steam means, that the child cannot log in
   until Done, and, when the Guardian's own Steam is running, that it
   closes first, with any game or download in it.
2. On **Open**, closes the Guardian's own Steam (`steam -shutdown`), then
   starts the root helper through `pkexec`, and Plasma asks for the
   Guardian's password.
3. While the child's Steam is open in its own window, says to press
   **Done** when finished, rather than the close button on Steam's window,
   and before logging out, restarting or shutting down. It also says that
   Steam's window never needs the computer password, and to sign in there
   only with the child's Steam account (ADR-0065).
4. On Done, on the screen lock, or when its own close button is pressed,
   closes the child's Steam and waits until it has. Then it starts the
   Guardian's own Steam again (`bazzite-steam -silent`, as Bazzite's
   autostart does) and says so.

If the visit does not open, the window says why in one sentence and offers
**Try again**.
When the Guardian's own Steam has not closed after 30 seconds, it says to
right-click the Steam icon near the clock, choose Exit Steam, and try
again once the icon has gone. That Steam is not started again while it
still runs, and nothing says it is. Once it has gone, quit by hand or
closed late, it starts again when the next **Try again** ends, whether or
not the visit opened, or when the window is closed (#217). If a program of the child's would not end, it says to
restart the computer before the child logs in again, and stays open until
the Guardian has read it.

The window's size follows its words. It grows or shrinks with each new
message (#172), up to the free height Qt gives, less three heading sizes
(84 pixels at the usual text size): room for KWin's title bar, and for
Plasma's panel, which Qt under Wayland counts as free. When the words are
taller than that, such as at 200% on a small screen, they scroll beside a
thin bar, and the buttons stay in sight under them (#231). Up, Down, Page
Up and Page Down scroll the words while a button has the keyboard (#243). If
KWin gives it any other height, such as the height it had for the last
message as the password box closes, the window puts its own height back.
Each step with a button to press, such as "did not open", asks to bring
the window to the front, in case another window, such as Steam updating
itself, came over it. KWin decides whether it does; it may only highlight
the window in the taskbar. While the password box is up, the window has
no button and leaves the box in front.

## cairn-family

```sh
cairn-family create-child LOGIN LEVEL [--full-name NAME]
cairn-family set-level LOGIN LEVEL
cairn-family set-name LOGIN NAME
cairn-family set-language LOGIN LOCALE
cairn-family save-games LOGIN=APPID,APPID... [LOGIN=...]
cairn-family log-out LOGIN
cairn-family set-own-password    # the new password on standard input
```

It is installed as `/usr/libexec/cairn/cairn-family` and runs as root:
through `pkexec`, behind a polkit action for each subcommand
(`com.cairnlinux.family.create-child`, `.set-level`, `.set-name`,
`.set-language`, `.save-games`, `.log-out`), each of which asks for an administrator's password for
every change, and `.set-own-password`, which asks for the caller's own
password every time (ADR-0043), or
with `sudo` from `../provision/cairn-family-setup.sh`. Started by
`pkexec`, it checks again that the account that started it is an
administrator.

- LEVEL is 1 or 2. L3 and L4 have no child session yet. `set-name` and
  `set-language` take no level, and change a child at any level.
- `create-child` makes a new account with its level group and a locked
  password, with NAME as its full name. Run again for a child Cairn made,
  it locks the password if needed, sets the full name and the level, and
  otherwise changes nothing.
- `set-level` changes an existing child's level: the new group first,
  then the old one goes (#100).
  It also locks the child's password if it is not locked.
- `set-name` changes an existing child's full name to NAME, with the
  same rule as create-child's, and only that (ADR-0056). The journal
  gets `set-name LOGIN`, not the name.
- `set-language` gives an existing child LOCALE, `en_US.UTF-8` or
  `en_GB.UTF-8`, the table in `src/ChildLanguage.cpp`; any other is
  `bad-language` (ADR-0058). It writes
  `/var/lib/cairn/locale/LOGIN/plasma-localerc`, root's and 0644, with
  `LANG`, every `LC_*` and `LANGUAGE` locked with `[$i]`, renamed into
  place in folders that must be root's alone and never links, and
  labels it. `cairn-session` reads it at the child's next login
  (`../session/`). Nothing is written in the child's home, and
  AccountsService is not told. `create-child` removes an old account's
  file of the same login first.
- An account Cairn did not make is refused, never made a child: an
  administrator, a Guardian, a system account, or one in no level group.
- `create-child`, `set-level` and `set-name` write the child's "Steam
  for <child>" entry in `/usr/local/share/applications`, as provisioning
  does, and relabel it.
- All four take `/run/lock/cairn-family-accounts` before they read the
  account and keep it until the change is made, so two grown-ups'
  changes at once go one after the other, and the second reads the
  groups the first left (#255). Without that, two level changes could
  each drop the group the other had just added, and leave the child in
  none. A change waits up to 15 minutes for one already under way, then
  answers `busy` and changes nothing, and Family says another change was
  still under way. A lock that cannot be made at all is `failed`.

It answers in one line: `done`, or `refused` and one of `not-root`,
`not-a-grown-up`, `usage`, `bad-name`, `bad-full-name`, `bad-level`,
`bad-language`, `taken`, `not-a-child`, `busy` or `failed`.

`save-games` gives children their games, and `log-out` logs a child out
first (ADR-0041); the Games page runs both. Each argument is one
child's whole new list, so `ben=` means no games, and a child not named
is left alone. With no child named it only makes the pictures, the full
games list and the tools folder again: the page's Look for new games.

- It checks the caller, every value and that every name is a child
  Cairn made before anything changes, and holds a lock for the whole
  Save, so a second Save at once is refused with `busy`.
- It remakes the pictures from the Guardian's own Steam, reading the home
  of the account pkexec names from the account database. Under `sudo`
  there is no Guardian, and the pictures stay. The picture step reads
  every child's list in the folder the Save writes them in, and keeps the
  picture of a game still on one (ADR-0047).
- It remakes `/var/lib/cairn/games.json` with kidscan, as provisioning
  does, naming no picture, and keeps the old one when kidscan fails. When
  the picture step went to its end, it then names each game in that list
  whose tile shows its name for want of a picture.
- Before any copy starts, it writes every child's
  `/var/lib/cairn/games/<login>.json` with the games taken off gone, so
  a Save cut off mid-copy leaves no child a game the parent took off.
- Then it fills the tools folder, `/var/lib/cairn/steam-tools`, with
  Steam's tools from the Guardian's own Steam, by running
  `cairn-share-tools` as a system job as that Guardian (`systemd-run
  --uid`), which systemd stops after five minutes (ADR-0046). Under
  `sudo` there is no Guardian, and the folder stays as it is. The tools
  step goes to its end, or it does not (it is refused, fails, never
  starts or is stopped at its time limit); every build in the folder is
  whole either way, though a step stopped part-way may already have
  changed some. The Save goes on either way.
- For each child it copies the games newly ticked with
  `cairn-steam-visit --copy-games CHILD APPID...`, run as a system job
  with `systemd-run`, outside the Guardian's session, and waited for with
  no time limit. The job runs the helper inside `systemd-inhibit
  --what=sleep:handle-lid-switch --mode=block`, so closing the lid does
  not suspend the computer mid-copy; shutting down stays allowed. A
  child who is logged in is held. A Guardian who logs out mid-copy ends
  this command and not the copy, but then the child's list is not
  written, which the progress window warns about.
- The copy then copies, as the child, each of Steam's tools the child's
  library lacks from the tools folder, and never writes over one they
  have. A tool never holds a child's games back.
- It then writes that child's file again, the launcher's games file,
  with the games still ticked that the child had and the ones the copy
  gave them. A game taken off goes even when the copy is held, for
  instance because the child is logged in.

It answers line by line as it goes, with fixed words, checked logins and
appids: `looking` (the password was accepted and the work starts),
`pictures made|kept`, `catalogue made|kept`,
`picture-missing|picture-refused APPID`, `tools made|kept`,
`tool-not-shared APPID REASON`, `copying LOGIN`, `waiting LOGIN`,
`copied|have LOGIN APPID`, `skipped LOGIN APPID REASON`,
`copying-tools LOGIN`, `tool-copied|tool-have|tool-missing LOGIN APPID`,
`tool-skipped LOGIN APPID REASON`, `no-tools LOGIN`,
`tools-unreadable LOGIN`, then `child LOGIN added N removed N`, with
`held WORD` when the child's new games could not all be given. It ends
with `done`, or `refused` and a word, which means nothing changed: the
words above, `bad-appid` or `busy`.

`log-out LOGIN` checks the caller and that the login is a child Cairn
made, then runs `cairn-steam-visit --log-out CHILD` as a system job. It
says `logging-out LOGIN` and `logged-out LOGIN`, or `held LOGIN WORD`
(`stuck`, `logged-in`, `stopped`, `busy`, `copying`, `logging-out`,
`not-set-up`, `not-started` or `failed`) when the child is not logged out, then
`done`; `refused WORD` means it was not tried.

`set-own-password` changes the password of the grown-up pkexec names,
and no one else's: it takes no login, and under `sudo` it is refused
with `not-a-grown-up`. It reads one line from standard input, checks it
with the same rule as the window (`NewPassword`), and hands
`LOGIN:PASSWORD` to `/usr/sbin/chpasswd` on its standard input, which
makes the hash with `login.defs`'s method. The password is never an
argument and never in the journal, which gets `set-own-password LOGIN`
and the answer: `done`, or `refused` and a caller's word, `usage`,
`bad-password` (an input the rule does not take) or `failed` (chpasswd
failed).

`create-child` removes a new child's old games file first.
ADR-0041, ADR-0046 and ADR-0047 list every word but the copy step's and
the tools step's reasons, which `provision/cairn-copy-games.py` and
`provision/cairn-share-tools.py` list and `cairn-family` passes on.

It writes to the journal. For the picture step that is `pictures made` or
`pictures kept`, then the step's lines but `finished`, each after
`picture step:`; for the full list, `catalogue made`, or `catalogue kept`
and `catalogue step: failed`, `not-a-games-list` or `not-written`; for
the tools step, `tools made` or `tools kept`, then the step's lines but
`tool-had` and `finished`, each after `tools step:`. When the picture or
tools step did not finish and did not say why, its last word is
`no-answer` (it said no line: it could not start, or its time limit came
first) or `stopped` (it said some lines, then stopped), and the picture
step's is `no-home` when there was no Guardian's home to read:

```sh
journalctl -t cairn-family --since today
```

## How it is built

QML draws, C++ decides (ADR-0002):

| File | What |
|---|---|
| `src/SteamVisit` | Runs `pkexec` with the root helper, `session/bin/cairn-steam-visit`, as a direct child, so polkit can find the Guardian's session through it. Reads the helper's lines (`waiting`, `open`, `closing`, `closed`, `stuck`, `refused REASON`) and writes `done`. |
| `src/OwnSteam` | The Guardian's own Steam: whether it runs (from `/proc`), closing it before a visit, starting it after. |
| `src/ScreenLockWatch` | KWin's `org.freedesktop.ScreenSaver` `ActiveChanged` signal on the session bus, through Qt D-Bus. |
| `src/SteamForChild` | The steps the window shows, and what Done, the screen lock and the close button do at each one. |
| `qml/Main.qml` | The Steam window. |
| `qml/SteamForWords.qml` | The Steam window's words for each step. |
| `src/LoginName` | The account's login name, made from the name a parent types, and the first free one when it is taken. |
| `src/ChildList` | The family's children among the accounts, in the order they were made, each with their name and level, as maps for the pages' QML; the rule for when two names are one, whatever the case of their letters; and when the Children page shows two children the same. |
| `src/FamilyChange` | Runs `pkexec` with `cairn-family`, one change at a time, and reads its one-line answer, or pkexec's own exit code. |
| `src/ChildrenPage` | What the Children page shows and what its buttons do: the list and when it is read again, the checks before a change, and why a change was refused. Its account database is in its `Setup`, so a test can replace it. |
| `src/UnfinishedAdd` | The Children page's memory of an add that may have made the account before it stopped, so adding that name again finishes it. |
| `src/OutcomeChildren` | The children the Children page's sentence for the last change is about, each as the list showed them when it was written, and whether a later read finds one of them gone, back or changed, which is when the page takes the sentence away. |
| `src/GamesPage` | What the Games page shows and does: the children, the one picked, the games with each marked when it is on that child's list as saved and as wanted, turning a game, Save, a logged-in child's greyed games, and opening a child's Steam window. Its files, accounts, commands, program start and logind reader are in its `Setup`, so a test can replace them. |
| `src/LoginSessions` | Who is logged in, from systemd-logind's `ListSessions` on the system bus through Qt D-Bus, without root, counted by the visit helper's own rule. |
| `src/LoginWatch` | Keeps who is logged in up to date, reading again on logind's `SessionNew` and `SessionRemoved`. |
| `src/ChildLogOut` | "Log Ada out": the warning, the password box, `cairn-family log-out` through `pkexec`, and why the child is not logged out, as values the page's QML puts into a sentence. |
| `src/SteamWindowStart` | Starts a child's Steam window as a program of its own, and notes in the journal when it cannot. |
| `src/SaveResults` | How far a Save has got, why nothing was saved, one child's result from a Save, as the map the page's QML reads, whether every child got every new game, and which games a look found. |
| `src/GameShelf` | Every shared game from the full games list, each marked when it is on one child's own list, and whether that list could be read. |
| `src/GameChoices` | The changes to each child's list not saved yet, and `save-games`'s arguments for them. |
| `src/GamesSaving` | One Save as the page shows it: the password box, how far it has got, each game copied so far, each child's result, the games a look found, or why nothing was saved, each as a value the page's QML puts into a sentence. |
| `src/SaveRun` | Runs `pkexec` with `cairn-family save-games` or `log-out`, and passes on each line as it arrives, then the answer, pkexec's own exit code, or `not-started` when nothing could be started. |
| `src/SaveReport` | Reads `save-games`'s lines into how far it has got, each game copied, each child's counts, held word, games left out and tools, whether a tool was left out of the tools folder, and the games without a picture, taking only its fixed words and the children the Save named. |
| `src/PkexecAnswer` | pkexec's own two exit codes, for both runners of `cairn-family`. |
| `src/AccountPage` | What the Your account page shows and does: the Guardian's name and picture, KDE's pictures, a new picture, and a new password, checked first and sent to `cairn-family set-own-password` on standard input, and after a new password the wallet's offer (`WalletPassword`). Its commands, account database and both buses (AccountsService's system bus, kwalletd's session bus) are in its `Setup`, so a test can replace them. |
| `src/AccountPicture` | The Guardian's own picture through AccountsService on the system bus, with Qt D-Bus: reading `IconFile`, and `SetIconFile`, waited for without blocking the window. |
| `src/WalletPassword` | KDE Wallet's password after the Guardian's own has changed: whether to offer the change, from kwalletd's answers on the session bus (`isEnabled`, `localWallet`, `wallets`), each waited for without blocking the window, and kwalletd's `changePassword`, whose own box asks for the passwords. |
| `src/PictureFile` | A chosen picture made ready for AccountsService: a square from its middle, turned as the camera meant, at most 256 pixels, as PNG. |
| `src/NewPassword` | The one rule for a new password, which the window and `cairn-family` both check. |
| `qml/AccountView.qml`, `qml/PictureSection.qml`, `qml/PasswordForm.qml`, `qml/PasswordAnswers.qml`, `qml/PictureTile.qml`, `qml/OutcomeBox.qml`, `qml/WalletOffer.qml` | The Your account page, the picture section with its file dialog, the password form, the sentence about a password change with the wallet's card under it, one of Plasma's pictures to tap, the box a sentence goes in, and the card that offers to change KDE Wallet's password. |
| `src/JournalTries` | The Notices page's trust boundary: one line of `journalctl -o json` into a wrong password (an audit `USER_AUTH` record that failed), a right one (a whole PAM check's `USER_AUTH`, or `USER_ACCT`, that succeeded) or a lock (faillock's audit record, or its line from the lock screen's `kscreenlocker_worker` or `kscreenlocker_greet`, by full path, under the uid rule, never about a level 1 or 2 child, whose kiosk has no lock screen and whose login faillock never stops), with the place each program stands for and every name looked up on this computer. No files, no clock. |
| `src/PasswordTry` | A wrong password and a lock as plain values, and the places a password is typed. |
| `src/FaillockTally` | One account's count of wrong passwords as pam_faillock 1.7.2 keeps it, faults and all: when a try is refused, when it locks, and whether faillock said so. |
| `src/HeldLocks` | One account's locks from the journal, in time order: the lock a try's own process wrote, the lock screen's lock just after a try, and the ones no try came after. |
| `src/TryEpisodes` | The notices made from tries, and the one still open for each account, place and login. |
| `src/TryNotices` | Puts each account's tries through `FaillockTally`, so tries refused during a lock are counted apart and a lock faillock never wrote down still shows, attaches each lock to the tries that caused it, and counts rather than keeps the tries. |
| `src/NoticeList` | The page's list: the notices made from tries, each lock no try took beside its tries or as a notice of its own, newest first, and the newest 200. |
| `src/NoticeWords` | The page's sentences: whose password, where, from whose login, the lock, and the words under the list, with faillock's numbers. |
| `src/NoticeTime` | How many times and when, in the page's words, with the locale's own dates, times and numbers. |
| `src/JournalFields` | One entry of `journalctl -o json`: a field as text or as a number, so that a field given twice, or as bytes, counts as none. |
| `src/JournalFolder` | Whether this account can read the system's journal, and which accounts' own files it cannot. |
| `src/ShownName` | A name as a notice shows it: without control and direction characters, and with the login name beside it. |
| `src/JournalRun` | One run of journalctl, read line by line while it runs, with a clean environment and a two-minute limit; a line too long to be an entry is skipped. |
| `src/TryReader` | Checks that this account can read the system journal, then runs journalctl three times: the oldest entry, the lock screen's locks from every file (each user's own too, which `wheel` reads through systemd's default ACL), the audit records of password checks and locks. |
| `src/NoticesPage` | What the Notices page shows: its state, the sentences, how far back the record goes, and the words under the list. Its journalctl, folders, accounts, time zone and clock are in its `Setup`, so a test can replace them. |
| `src/SteamRecordRules` | The trust boundary for Steam's notices: one journal entry into a `SteamRecord`, only for the account that wrote it and only for a line the launcher can write. |
| `src/SteamNoticeList` | One child's records down to the games that have not started since, for the games on the child's list, the newest three. |
| `src/SteamNoticeReader` | Runs journalctl once for each child, one after another, for the newest 200 of that child's records. |
| `src/SteamNoticeWords` | The sentences about each game: why it did not start and what to do. |
| `src/SteamNoticesPage` | What the page's first part shows. |
| `qml/NoticesView.qml`, `qml/SteamNoticesView.qml`, `qml/NoticeCard.qml`, `qml/NoticeHeading.qml`, `qml/NoticeWords.qml` | The Notices page, its first part, and the pieces both parts are drawn with. |
| `src/OsRelease` | The `KEY=value` lines of an os-release file as plain values: bare, single-quoted and double-quoted values, nothing expanded, and the last line for a key wins. Nothing for a file that is missing, not a plain file or over 64 KiB, and no value with a control character, a quote that never closes or more than 200 characters, because values go on screen. It knows nothing about Cairn. |
| `src/AboutPage` | What the About page shows: Cairn's version from `IMAGE_VERSION` and Fedora's release from `VERSION_ID`, each only when `ID` is `cairn` and the value is plain; the licence folder when it holds all four files; Cairn's and Fedora's fixed web addresses; what each button asks the desktop to open, and which press the opener answered opened nothing; and the version it gives the clipboard when its button asks, with the clipboard's answer. Its os-release, folder, opener and clipboard are in its `Setup`, so a test can replace them, and with no opener nothing opens and with no clipboard nothing is copied. |
| `qml/AboutView.qml`, `qml/AboutHeading.qml`, `qml/AboutWords.qml` | The About page; one of its headings, which is marked as a heading for a screen reader; and one of its blocks of words, plain text that Tab stops on. |
| `src/GamePicture` | A game's picture by its app id, with the launcher's rule: `<folder>/<appid>.jpg` when it is a plain file, not a link. The Games page and `cairn-family` both use it. |
| `qml/FamilyWindow.qml`, `qml/ChildrenView.qml`, `qml/ChildrenOutcome.qml`, `qml/GamesView.qml` | The Guardian tool's window with its switch between pages, its Children page, the box there with the sentence for every answer, and its Games page. |
| `qml/ChildChoice.qml`, `qml/GameCard.qml`, `qml/SaveOutcome.qml`, `qml/SaveResultWords.qml` | A child to pick on the Games page, one game in its grid, the sentences for a Save, and its words for what each child got. |
| `qml/ChildGames.qml`, `qml/LoggedInCover.qml`, `qml/SaveProgress.qml` | The picked child's Steam, list and games, greyed and blurred while they are logged in; the card over them; and the Save's progress window, with the lid warning and Close. |
| `qml/ChildRow.qml`, `qml/RowKeyboard.qml`, `qml/NameChange.qml`, `qml/AddChildForm.qml`, `qml/LabelledField.qml`, `qml/LevelChoice.qml`, `qml/PlannedLevel.qml` | A child on the list, where the keyboard was among the rows while the list is made again, the field for a child's new name, the Add form, a text field with its label, one level to pick, and one level shown as planned, which cannot be picked. |
| `qml/TextButton.qml`, `qml/ScrollMark.qml`, `qml/ScrollKeys.qml` | The button both windows use; the thin bar beside a part that scrolls, which shows where it is; and the arrow and page keys a button under that part passes on to it. |
| `src/FamilyCommand` | `cairn-family create-child` and `set-level`: which accounts it may change, and the steps for each. Everything it reads from or does to the machine is in its `Setup`, so a test can replace it. |
| `src/Caller` | Who started `cairn-family`: root, and through pkexec an administrator, with their home from the account database. |
| `src/GamesSave` | `cairn-family save-games`: the checks, the lock, the pictures and full list, the games taken off, the tools folder, then each child in turn. Its `Setup` holds everything it reads from or does to the machine. |
| `src/GamesRequest` | Each child's new list, read from the arguments and checked before anything looks at an account. |
| `src/CatalogueRefresh` | Runs the picture step and reads its lines for the journal, runs kidscan and writes its list into `/var/lib/cairn/games.json`, then names each game in it without a picture. |
| `src/ToolsRefresh` | Runs the tools step as the Guardian, as a system job with a time limit, and reads its lines: whether it finished, the tools left out, and its lines for the journal, with `no-answer` or `stopped` when it did not finish and did not say why. |
| `src/GameCatalogue` | A games file: reading it, each game by its appid with the launcher's rule, and writing one. `cairn-family` and the Games page both use it. |
| `src/ChildGameList` | The rule for a child's new list, with nothing read or written. |
| `src/ChildGamesFile` | A child's own games file: reading it, and writing it into place in a folder only root may change. |
| `src/ReadableFile` | Writes a file every account may read, renamed into place. |
| `src/SystemJob` | Runs a helper as a transient system service with `systemd-run --wait --pipe`, with a clean environment, as root or as the account it names (`--uid`) and with a time limit when asked, and hands back its lines. |
| `src/CopyJob` | Runs a child's copy as a system job inside `systemd-inhibit`'s lock on sleep and the lid, and passes on only the helper's own lines, its lines about Steam's tools among them. |
| `src/LogOutCommand` | `cairn-family log-out`: the checks, then the helper's logout as a system job, and its lines. |
| `src/ChildSave` | One child's part of a Save: their file without the games taken off, then the copy, their file again and their line. |
| `src/RootFolder` | A folder only root may change and every account may read, and its small files, checked without following a link. |
| `src/FamilyRequest` | The subcommand and its values, read from the arguments and checked before anything looks at an account. |
| `src/OwnPasswordCommand` | `cairn-family set-own-password`: the caller, then one line from standard input, checked, to chpasswd's standard input. Everything it reads from or does to the machine is in its `Setup`. |
| `src/Refusal` | Why the command made no change, and the word for each. |
| `src/SystemTool` | Runs `useradd`, `passwd`, `gpasswd`, `usermod`, `restorecon`, `chpasswd`, the picture step or kidscan by absolute path, without a shell, with a small environment of its own and a two-minute limit, for `chpasswd` with its input on standard input, and for the picture step handing back its whole lines. |
| `src/PasswordLock` | Whether a child's password is locked, from the shadow database. |
| `src/SteamEntry` | A child's "Steam for <child>" menu entry: its text, the same as provisioning's, and writing it into place. |

The child's name the window shows, and the rule for whose account is a
child's, come from `../accounts/`.

The window's notes and the helper's trace go to the journal as
`cairn-steam-for`, and the helper writes one line when a visit opens and
one when it closes as `cairn-steam-visit`:

```sh
journalctl -t cairn-steam-for -t cairn-steam-visit --since today
```

## Tests

CTest runs fifty here, among them `steamvisit`, `ownsteam`,
`screenlockwatch`,
`steamforchild`, `steamwindow` (the real window in Qt Quick Test),
`familycommand`, `steamentry`, and for the Guardian tool `loginname`,
`childlist`, `familychange`, `saverun`, `savereport`, `loginwatch`,
`childlogout`, `gamechoices`, `outcomechildren`,
`childrenpage`, `gamepicture`, `gameshelf`, `gamespage` and
`familywindow` (the real window in Qt Quick Test, all five pages and
the switch), and for a grown-up's own password and picture
`newpassword`, `ownpasswordcommand`, `picturefile`, `accountpage`,
`walletpassword`, `hideuserspage` and `kdepictures`, and for the
Notices page `journalfields`, `shownname`, `steamrecordrules` (every record
the launcher can write, and forged ones), `steamnoticelist`,
`steamnoticewords`, `steamnoticereader`, `journaltries` (forged lines from a child's account, names
with markup, line breaks and bidi controls, fields as bytes), `faillocktally` (faillock's rule, its silent lock and its early
announcement), `trynotices`
(grouping, locks, tries during a lock, locks faillock did not write
down, `faillock --reset` out of sight, a lock-screen file not read, a
flood of 100,000 tries),
`noticewords` and `tryreader`, with a stand-in journalctl each test
writes, a journal or a user's file this account cannot read and a flood with an
over-long line, and for the About page `osrelease` (the fourteen lines
the image writes, quotes and comments, a file that is missing, a folder
or too large, and values that cannot go on screen) and `aboutpage`
(Cairn's version only from Cairn's own file, Fedora's number only as
Fedora's, the four licence files, an opener that is called only
when a button asks, with the one address that button has: Cairn's
website, Fedora's or the folder, and a clipboard that is given the
version alone, only when its button asks). They use stand-ins
in `tests/fixtures/` for `pkexec` with the helper behind it, which takes
a scenario where the helper's path goes, and for the Guardian's Steam
client, over a stand-in process list. `pkexec-family` stands in for
`pkexec` as the Guardian tool uses it: like pkexec, it refuses a command
that is not there with 127, and otherwise runs it. Behind it, the
stand-in `cairn-family`
answers as `CAIRN_TEST_SCENARIO` says: each of the command's refusal
words, pkexec's own 126 and 127, answers that cannot be read, or waiting
like an open password box, and writes down the arguments it was given.
Its `save-*` scenarios answer `save-games` in many lines, as the real
command does: every game given, a child held by a word, games left out,
a copy still running, a Save or a look cut off before `done`, Steam's
tools taken, left out, copied, missing or still being copied, the
pictures kept, a game without one, or two games without one, with the
full list kept, or only the full list kept; `save-done` also writes
each child's list into the folder `CAIRN_TEST_GAMES` names. Its
`log-out-*` scenarios answer `log-out`: done, which empties the file
`CAIRN_TEST_LOGGED_IN` names, held by a word, or still running.
The Guardian tool's tests give the page a table of accounts in place of
the system's, so they cover the order, who is left out, the login names,
every check before a change, one change at a time, trying an add again
after it failed, a missing command, and the sentence and the keyboard
focus after each answer, with no root and no real account. When the
window opens, the keyboard must be on the Children button, and Tab and
Shift+Tab must go on from it (#242).
The Games page's tests write their own full games list, children's
lists and stand-in pictures into a temporary folder, and replace the
start of the Steam window with one that writes down what it was asked.
They cover turning games for two children and saving once, the exact
arguments pkexec is given, a child held or a game left out, every
refusal keeping the changes, every control waiting while a Save runs,
with the keyboard kept in the Save's box, a logged-in child's games
greyed, the logout and why it did not finish, and the progress window,
with Close in sight under a long result in the smallest window, the
arrow and page keys scrolling that result from Close, a line or a page
at a time as the box draws its words (#243), and the games a look found,
which they add to the full list after the page has read it. They also
check that a card turned on a page scrolled down to the games stays
where it was in the window, and so does a card without the focus tapped
at the page's edge, cut off or close to it. Tab still brings such a card
into full view. `heldKey` sends the repeats of a key held down, which
TestCase cannot, so the tests check that a game card, a button, a child,
a level and a picture each count it once, and that a held Down goes on
scrolling the Save's words.
`screenReader` asks a control what a screen reader may do with it, and
presses or toggles it that way, which no key or tap in a test does. The
tests check that Add a child shows four levels, that a planned one is
on the screen and not faded, that it offers a screen reader nothing to
press, that no click, touch, key or such press or toggle picks it, and
that Tab stops on it on the way from level 2 to Add.
The About page's tests give the page an os-release and a licence
folder in the test's temporary folder, an opener that writes down
the address it was asked for and opens nothing, and a clipboard that
writes down the words it was given and copies nothing. They check every
sentence against its English words, the lineage, Fedora's notice and
the attribution character for character; that the first "Fedora" on the
page has its ®; that the notice is as large and as dark as the first
paragraph; the version line with and without `IMAGE_VERSION`, and
neither it nor Fedora's number from a file that is not Cairn's; that
the button that copies the version shows only with a version, that a
click, Return, Enter and Space each give the clipboard the version
alone, once, and a held key once, with the sentence under the button
for a clipboard that took it and for one that did not, and in sight
again after a later press; that
showing the page asks for nothing, that a click, Return, Enter and
Space on each of the three buttons each ask for its one address once,
and a held key once; the sentence under a button whose press opened
nothing, in sight in the smallest window; the page without the licence
folder; every Tab stop from top to bottom in the smallest window, the
button for Cairn's website second; and that at the smallest width all
five page buttons are inside the window, with About on a second line,
and every part of the About page, its three buttons too, is inside the
page.
`loginsessions` checks the rule for a login, and asks the test machine's
own logind when it has one;
`loginwatch` sends logind's signals on a bus of its own.
Setting `CAIRN_SCREENSHOT=/path/family.png` when running
`tst_familywindow` saves pictures of both pages beside that path.
`steamwindow` shows every message the Steam window can give, each
reason it did not open with and without the Guardian's own Steam
coming back, and checks that every word and button is inside the
window, that the window is no taller than they are, and that it fits a
1280 by 800 screen without scrolling. On a screen 400 pixels tall, as Qt
under Wayland gives the same screen at 200%, it checks that the window
leaves three heading sizes free for its title bar and the panel, that the
wheel scrolls the words beside a thin bar, and that Open and Done show
whole under them and work (#231). On a screen 320 pixels tall, where the
words are several pages long whatever font stands in for the brand's,
the arrow and page keys must scroll them a line or a page at a time from
Open, Cancel and Done, with Tab and Enter as before. Where the words'
part is less than a line tall, Page Up and Page Down must still move
them a line (#243). It also checks that the window grows again after the
password box closes, puts its height back when it is resized from
outside to an old height, and comes to the front when the visit did not
open. `CAIRN_SCREENSHOT=/path/steam-for.png` saves a picture of each of
those steps beside that path. These tests run offscreen, so they check
the window's own layout and its answer to a resize, not what KWin does.
They also run by hand with `QT_QPA_PLATFORM=wayland` inside a nested
`kwin_wayland --virtual --no-lockscreen`, started under its own
`dbus-run-session`, with `__EGL_VENDOR_LIBRARY_FILENAMES` set to Mesa's
file on a laptop with an Nvidia card. There, without the window putting
its height back, the stale-resize test fails: the window keeps the old
height and cuts off its buttons.

`familycommand` runs `cairn-family`'s steps with `system-tool`, one
stand-in linked under each account tool's name that writes down what it
was asked, and a table of accounts in place of the system's, so no test
needs root or touches a real account. It covers every refusal, the
order of the group changes, a second run, the tools' environment, a
tool that fails, and a new child's old games file removed first.
`gamessave`, `toolsrefresh` and `copyjob` run `save-games` with
stand-ins for `systemd-run`, `systemd-inhibit`, Python and the visit
helper's copy (the tools step's stand-ins in a folder of their own, so
its calls stay apart from the copies'), and
`logoutcommand` runs `log-out` with a stand-in for the helper's logout. `ownpasswordcommand` runs `set-own-password` with a stand-in input and
tool: every caller refused before the input is read, every input the
rule refuses, the exact line chpasswd gets, and nothing of the password
in what goes to the journal; then the real tool runner with
`read-input`, a stand-in for chpasswd that writes down its standard
input. `accountpage` runs the page against a stand-in AccountsService
on a session bus of its own (in a thread of its own, so the page's
waiting calls get their answer) and the pkexec stand-ins, whose
`cairn-family` writes what came on its standard input to the file
`CAIRN_TEST_INPUT` names: the checks before any password box, the
password on standard input and never in the arguments, every answer,
one change at a time, a picture taken, refused or unreadable, and
KDE's photos listed after its drawings, and no other folder's pictures.
With the stand-in kwalletd in `tests/StandInWallet`, it also checks that
only a password that changed brings the wallet's offer, and that
anything else the page says ends it: while kwalletd is still asked,
while the offer shows, and while kwalletd's box asks. `walletpassword`
runs the offer itself against that stand-in: each of kwalletd's answers,
an error or an answer of the wrong type at each question, no kwalletd,
the order of the questions, a check withdrawn before kwalletd answered,
and what `changePassword` is handed. `familywindow` has it too, for the
card's words, buttons and focus, a key held down on its buttons, and
what stays in sight in the smallest window. These three run on
`tests/fixtures/session-bus.conf`, a session bus that starts no service
from the computer's own service files, so no test wakes the real
kwalletd, and a kwalletd a test leaves out is absent, as on a computer
without KDE.
`hideuserspage` runs the Kiosk script on Bazzite's own `kdeglobals`, on
none, and twice, and reads the result with `kreadconfig6` when it is
there. `kdepictures` runs the image's picture step on a folder of
empty files, with a stand-in rpm that answers as the VM's did: KDE's
pictures stay, Bazzite's links and copies and the Steam Deck look's
folders go, a dry run removes nothing, and a second run changes
nothing. It stops rather than remove a KDE picture in a folder that is
not KDE's, and before anything goes when rpm cannot answer.
`steamentry` checks the entry's text against
provisioning's own `steam_entry`. The screen-lock tests and the Steam
window's tests run on a session bus of their own under
`dbus-run-session`, which the build needs, and so do `loginwatch`,
`accountpage`, `walletpassword` and `familywindow`; the Guardian tool's
other tests need no bus.

What the stand-ins cannot show was run in the VM (`docs/research/steam-visit.md`).

Add a child was checked in the cairn-iso VM on 2026-10-31 (#212). Beside
two children named Cy, it refused "Cy" and " cy " before any password
box. After the password, it made "Cy B", with the login `cyb`.

## Not yet

- Logging out, restarting or shutting down during a visit still stops the
  child's Steam without its shutdown: Plasma asks every window to close
  at once, and cage closes with the rest. The window holds them until the
  visit has closed, but Steam has lost its window by then, so the window
  says to press Done first. The close button on Steam's own window ends
  cage at once in the same way.
- The Guardian's own Steam, started again by the window, runs in the
  window's own systemd unit, which then stays until Steam ends.
- Whether Plasma's own lid handling honours the copy's inhibitor lock is
  to be checked in the VM (ADR-0041, step 6).
- The Guardian tool cannot reset a child, set a PIN, or make an existing
  account a child or a Guardian (#113).
- A failed add is forgotten when Family closes. Opened again, Family
  lists the child the add made and refuses their name. Moving that child
  to another level runs the steps the add may not have finished: the
  lock on the password and their "Steam for <child>" entry (#212).
- After **Leave it as it is**, what a program that needs the wallet
  shows has not been tried. In the VM the wallet stayed shut at the next
  login, and no box came by itself (ADR-0043).
- KRunner still lists "Users - System Settings", which opens System
  Settings without the page (ADR-0043).
- While a Save runs, its words scroll with the wheel or a drag only: the
  keys scroll them from Close, which comes when the Save has ended
  (#243).
- The Steam window's cap uses the free height of all screens together,
  so on a short screen beside a taller one it can still run past the
  bottom.

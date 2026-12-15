// SPDX-License-Identifier: Apache-2.0
import QtQuick
import QtTest
import Cairn.Brand
import Cairn.Launcher

TestCase {
    id: testCase

    name: "LauncherNavigation"
    when: windowShown
    property Window launcher
    property GridView grid
    property AppLauncher appLauncher
    property Item grownUp

    Component {
        id: launcherComponent

        Main {}
    }

    Component {
        id: tileComponent

        Tile {}
    }

    Component {
        id: startingComponent

        StartingScreen {}
    }

    Component {
        id: grownUpComponent

        GrownUpScreen {}
    }

    Component {
        id: signalSpyComponent

        SignalSpy {}
    }

    // Counts state changes so a launch test cannot pass by never launching.
    SignalSpy {
        id: stateSpy

        target: testCase.appLauncher
        signalName: "stateChanged"
    }

    function init() {
        launcher = createTemporaryObject(launcherComponent, testCase, {
            "manifestPath": Qt.resolvedUrl("fixtures/manifest.json")
        });
        verify(launcher !== null);
        grid = findChild(launcher, "tileGrid");
        verify(grid !== null);
        appLauncher = findChild(launcher, "launcher");
        verify(appLauncher !== null);
        appLauncher.settleMilliseconds = 2000;
        appLauncher.launchGraceMilliseconds = 200;
        appLauncher.steadyMilliseconds = 0;
        grownUp = findChild(launcher, "grownUpScreen");
        verify(grownUp !== null);
        stateSpy.clear();
        launcher.requestActivate();
        tryCompare(launcher, "active", true);
        tryCompare(grid, "count", 6);
        tryVerify(() => grid.currentItem !== null);
        compare(grid.currentIndex, 0);
        tryCompare(grid.currentItem, "activeFocus", true);
    }

    function focusTile(index) {
        grid.currentIndex = index;
        tryVerify(() => grid.currentItem !== null);
        grid.currentItem.forceActiveFocus();
        tryCompare(grid.currentItem, "activeFocus", true);
    }

    function test_navigation_data() {
        return [
            {
                tag: "right",
                start: 0,
                key: Qt.Key_Right,
                modifiers: Qt.NoModifier,
                expected: 1
            },
            {
                tag: "down",
                start: 0,
                key: Qt.Key_Down,
                modifiers: Qt.NoModifier,
                expected: 3
            },
            {
                tag: "left",
                start: 1,
                key: Qt.Key_Left,
                modifiers: Qt.NoModifier,
                expected: 0
            },
            {
                tag: "up",
                start: 3,
                key: Qt.Key_Up,
                modifiers: Qt.NoModifier,
                expected: 0
            },
            {
                tag: "right-wrap",
                start: 5,
                key: Qt.Key_Right,
                modifiers: Qt.NoModifier,
                expected: 0
            },
            {
                tag: "left-wrap",
                start: 0,
                key: Qt.Key_Left,
                modifiers: Qt.NoModifier,
                expected: 5
            },
            {
                tag: "down-wrap",
                start: 3,
                key: Qt.Key_Down,
                modifiers: Qt.NoModifier,
                expected: 0
            },
            {
                tag: "up-wrap",
                start: 0,
                key: Qt.Key_Up,
                modifiers: Qt.NoModifier,
                expected: 5
            },
            {
                tag: "tab-wrap",
                start: 5,
                key: Qt.Key_Tab,
                modifiers: Qt.NoModifier,
                expected: 0
            },
            {
                tag: "backtab-wrap",
                start: 0,
                key: Qt.Key_Tab,
                modifiers: Qt.ShiftModifier,
                expected: 5
            },
            {
                tag: "backtab-key-wrap",
                start: 0,
                key: Qt.Key_Backtab,
                modifiers: Qt.ShiftModifier,
                expected: 5
            }
        ];
    }

    function test_navigation(data) {
        focusTile(data.start);
        keyClick(data.key, data.modifiers);
        tryCompare(grid, "currentIndex", data.expected);
        tryCompare(grid.currentItem, "activeFocus", true);
    }

    // A click focuses the tile and launches it; tile 4 quits cleanly and opens
    // no window, so when the grace ends the grown-up screen says it did not
    // start (ADR-0030). Back returns to the clicked tile.
    function test_mouseFocusAndLaunch() {
        const tile = grid.itemAtIndex(4);
        verify(tile !== null);
        mouseClick(tile);
        tryCompare(grid, "currentIndex", 4);
        compare(tile.Accessible.role, Accessible.Button);
        verify(tile.Accessible.name.length > 0);
        compare(tile.Accessible.focusable, true);
        verify(stateSpy.count > 0);
        tryCompare(appLauncher, "state", AppLauncher.Failed);
        compare(grownUp.visible, true);
        keyClick(Qt.Key_Escape);
        tryCompare(grownUp, "visible", false);
        tryCompare(tile, "activeFocus", true);
    }

    // Tile 0 quits with an error at once: the grown-up screen appears and takes focus.
    function test_failedLaunchShowsGrownUpScreen_data() {
        return [
            {
                tag: "return",
                key: Qt.Key_Return
            },
            {
                tag: "enter",
                key: Qt.Key_Enter
            },
            {
                tag: "space",
                key: Qt.Key_Space
            }
        ];
    }

    function test_failedLaunchShowsGrownUpScreen(data) {
        focusTile(0);
        keyClick(data.key);
        tryCompare(appLauncher, "state", AppLauncher.Failed);
        tryCompare(grownUp, "visible", true);
        compare(grownUp.appTitle, "Quits badly");
        compare(grid.visible, false);
        const back = findChild(grownUp, "backTile");
        verify(back !== null);
        tryCompare(back, "activeFocus", true);
        verify(back.Accessible.name.length > 0);
    }

    // A tile with nothing set up yet says it is coming soon, with a Back, and
    // asks for no grown-up.
    function test_aTileWithNothingSetUpIsComingSoon() {
        focusTile(3);
        keyClick(Qt.Key_Return);
        tryCompare(appLauncher, "state", AppLauncher.ComingSoon);
        tryCompare(grownUp, "visible", true);
        compare(grownUp.comingSoon, true);
        compare(grownUp.Accessible.name, "Nothing set up is coming soon.");
        compare(appLauncher.needsGrownUp, false);
        const back = findChild(grownUp, "backTile");
        tryCompare(back, "activeFocus", true);
        keyClick(Qt.Key_Escape);
        tryCompare(grownUp, "visible", false);
        compare(appLauncher.state, AppLauncher.Idle);
        tryCompare(grid.currentItem, "activeFocus", true);
    }

    // A child holding a key down opens the tile once. Each repeat of the
    // held key used to press Back and then the tile again, so the screen
    // flashed about ten times a second until the key came up.
    function test_aHeldKeyOpensATileOnce_data() {
        return [
            {
                tag: "return",
                key: Qt.Key_Return
            },
            {
                tag: "enter",
                key: Qt.Key_Enter
            },
            {
                tag: "space",
                key: Qt.Key_Space
            }
        ];
    }

    function test_aHeldKeyOpensATileOnce(data) {
        focusTile(3);
        keyPress(data.key);
        tryCompare(grownUp, "visible", true);
        const back = findChild(grownUp, "backTile");
        tryCompare(back, "activeFocus", true);
        for (let i = 0; i < 5; ++i) {
            heldKey.repeat(launcher, data.key);
            wait(20);
        }
        keyRelease(data.key);
        compare(grownUp.visible, true);
        compare(appLauncher.state, AppLauncher.ComingSoon);
        compare(back.activeFocus, true);
    }

    function test_missingProgramShowsGrownUpScreen() {
        focusTile(2);
        keyClick(Qt.Key_Return);
        tryCompare(grownUp, "visible", true);
        compare(grownUp.appTitle, "Missing program");
    }

    function test_nothingSetUpShowsGrownUpScreen() {
        const tile = grid.itemAtIndex(3);
        verify(tile !== null);
        mouseClick(tile);
        tryCompare(grownUp, "visible", true);
        compare(grownUp.appTitle, "Nothing set up");
    }

    // A clean launch that opens no window shows the grown-up screen when the
    // grace ends, naming the tile, and Back returns to that tile.
    function test_aLaunchWithNoWindowNeedsAGrownUp() {
        focusTile(1);
        keyClick(Qt.Key_Return);
        compare(appLauncher.title, "Quits cleanly");
        tryCompare(grownUp, "visible", true);
        compare(appLauncher.state, AppLauncher.Failed);
        compare(grownUp.appTitle, "Quits cleanly");
        compare(grownUp.openedOnItsOwn, false);
        // A launch that is not a Steam game gets no line (ADR-0045).
        compare(appLauncher.grownUpStep, AppLauncher.None);
        compare(findChild(grownUp, "grownUpStep").visible, false);
        compare(grownUp.Accessible.description, "Quits cleanly did not start.");
        const back = findChild(grownUp, "backTile");
        tryCompare(back, "activeFocus", true);
        keyClick(Qt.Key_Escape);
        tryCompare(grownUp, "visible", false);
        compare(appLauncher.state, AppLauncher.Idle);
        compare(grid.currentIndex, 1);
        tryCompare(grid.currentItem, "activeFocus", true);
    }

    // A game that comes after the grown-up screen takes over from it.
    function test_aLateWindowTakesOverFromTheGrownUpScreen() {
        focusTile(1);
        keyClick(Qt.Key_Return);
        tryCompare(grownUp, "visible", true);
        appLauncher.windowOpened("g1", "scummvm", "Putt-Putt Joins the Parade");
        compare(appLauncher.state, AppLauncher.Running);
        compare(grownUp.visible, false);
        appLauncher.windowClosed("g1");
        compare(appLauncher.state, AppLauncher.Idle);
        tryCompare(grid.currentItem, "activeFocus", true);
    }

    function test_backReturnsFocusToTheTile_data() {
        return [
            {
                tag: "escape",
                key: Qt.Key_Escape
            },
            {
                tag: "return-on-back",
                key: Qt.Key_Return
            }
        ];
    }

    function test_backReturnsFocusToTheTile(data) {
        focusTile(0);
        keyClick(Qt.Key_Return);
        tryCompare(grownUp, "visible", true);
        keyClick(data.key);
        tryCompare(grownUp, "visible", false);
        compare(appLauncher.state, AppLauncher.Idle);
        compare(grid.currentIndex, 0);
        tryCompare(grid.currentItem, "activeFocus", true);
    }

    // A window that opened on its own, reported as the compositor would report
    // it: the grown-up screen appears with no Back tile and only the window
    // closing ends it.
    function test_windowOnItsOwnShowsGrownUpScreenWithoutBack() {
        appLauncher.windowOpened("w1", "steam", "Steam");
        tryCompare(grownUp, "visible", true);
        compare(appLauncher.state, AppLauncher.Interrupted);
        compare(grownUp.appTitle, "Steam");
        compare(grid.visible, false);
        const back = findChild(grownUp, "backTile");
        verify(back !== null);
        tryCompare(back, "visible", false);
        tryCompare(grownUp, "activeFocus", true);
        keyClick(Qt.Key_Escape);
        compare(grownUp.visible, true);
        appLauncher.windowClosed("w1");
        tryCompare(grownUp, "visible", false);
        compare(appLauncher.state, AppLauncher.Idle);
        tryCompare(grid.currentItem, "activeFocus", true);
    }

    // A window that opens after a launch is the app, not an interruption: the
    // grown-up screen stays away and the launcher returns to the tiles only
    // when that window closes (issue #42).
    function test_aLaunchedWindowIsNotAnInterruption() {
        appLauncher.launchGraceMilliseconds = 5000;
        // Tile 1 exits at once, as steam -applaunch does; the launcher waits
        // for the window rather than returning to the tiles.
        focusTile(1);
        keyClick(Qt.Key_Return);
        tryCompare(appLauncher, "state", AppLauncher.Starting);
        appLauncher.windowOpened("g1", "scummvm", "Putt-Putt Joins the Parade");
        compare(appLauncher.state, AppLauncher.Running);
        compare(grownUp.visible, false);
        compare(grid.visible, true);
        appLauncher.windowClosed("g1");
        compare(appLauncher.state, AppLauncher.Idle);
        wait(300); // let the launching process be reaped.
    }

    // A pressed tile says at once that it is starting (ADR-0028, #129): the
    // mark builds from the bottom stone up and the sentence names the tile,
    // until the app's window is up. Nothing else can be pressed meanwhile.
    function test_aStartingTileSaysSoUntilItsWindowIsUp() {
        appLauncher.launchGraceMilliseconds = 5000;
        const starting = findChild(launcher, "startingScreen");
        verify(starting !== null);
        compare(starting.visible, false);
        focusTile(1);
        keyClick(Qt.Key_Return);
        tryCompare(appLauncher, "state", AppLauncher.Starting);
        compare(starting.visible, true);
        compare(grid.visible, false);
        compare(starting.Accessible.name, "Quits cleanly is starting.");
        tryCompare(starting, "activeFocus", true);
        compare(starting.stonesUp, 1);
        tryCompare(starting, "stonesUp", 2);
        const changes = stateSpy.count;
        keyClick(Qt.Key_Return);
        compare(stateSpy.count, changes);
        // A splash that comes and goes keeps the screen up; the app's window
        // takes it away once it has stayed up for the steady wait.
        appLauncher.steadyMilliseconds = 300;
        appLauncher.windowOpened("s1", "steam_app_1", "");
        appLauncher.windowClosed("s1");
        compare(starting.visible, true);
        compare(grid.visible, false);
        appLauncher.windowOpened("g1", "scummvm", "Putt-Putt Joins the Parade");
        compare(starting.visible, true);
        tryCompare(appLauncher, "state", AppLauncher.Running);
        compare(starting.visible, false);
        compare(grid.visible, true);
        appLauncher.windowClosed("g1");
        compare(appLauncher.state, AppLauncher.Idle);
        compare(grid.currentIndex, 1);
        tryCompare(grid.currentItem, "activeFocus", true);
        wait(300); // let the launching process be reaped.
    }

    // A start that never opens a window ends on the grown-up screen, not on
    // a screen that keeps building.
    function test_aStartWithNoWindowGivesWayToTheGrownUpScreen() {
        const starting = findChild(launcher, "startingScreen");
        verify(starting !== null);
        focusTile(1);
        keyClick(Qt.Key_Return);
        compare(starting.visible, true);
        tryCompare(grownUp, "visible", true);
        compare(starting.visible, false);
    }

    function test_ownWindowDoesNotInterrupt() {
        appLauncher.ownAppId = "cairn-launcher";
        appLauncher.windowOpened("w1", "cairn-launcher", "Cairn");
        compare(appLauncher.state, AppLauncher.Idle);
        compare(grownUp.visible, false);
    }

    // The Terminal tile opens the shell inside the window; exit closes it.
    function test_terminalTileOpensTheShellAndExitCloses() {
        const terminal = findChild(launcher, "terminalScreen");
        verify(terminal !== null);
        const input = findChild(launcher, "terminalInput");
        verify(input !== null);
        const tile = grid.itemAtIndex(5);
        verify(tile !== null);
        compare(tile.title, "Terminal");
        focusTile(5);
        keyClick(Qt.Key_Return);
        tryCompare(terminal, "visible", true);
        compare(grid.visible, false);
        tryCompare(input, "activeFocus", true);
        input.text = "exit";
        keyClick(Qt.Key_Return);
        tryCompare(terminal, "visible", false);
        compare(grid.visible, true);
        tryCompare(grid.currentItem, "activeFocus", true);
        compare(stateSpy.count, 0);
    }

    function test_escapeLeavesTheTerminal() {
        const terminal = findChild(launcher, "terminalScreen");
        focusTile(5);
        keyClick(Qt.Key_Return);
        tryCompare(terminal, "visible", true);
        keyClick(Qt.Key_Escape);
        tryCompare(terminal, "visible", false);
        tryCompare(grid.currentItem, "activeFocus", true);
    }

    // In the kiosk the launcher is fullscreen, and a close request (the leave
    // key, ADR-0019) is one step back that never closes it.
    function enterKiosk() {
        launcher.visibility = Window.FullScreen;
        tryCompare(launcher, "visibility", Window.FullScreen);
        launcher.requestActivate();
        tryCompare(launcher, "active", true);
    }

    function test_closeInTheKioskKeepsTheTilesUp() {
        enterKiosk();
        focusTile(4);
        compare(launcher.close(), false);
        compare(launcher.visible, true);
        compare(grid.visible, true);
        compare(grid.currentIndex, 4);
        tryCompare(grid.currentItem, "activeFocus", true);
    }

    function test_closeInTheKioskExitsTheTerminal() {
        enterKiosk();
        const terminal = findChild(launcher, "terminalScreen");
        focusTile(5);
        keyClick(Qt.Key_Return);
        tryCompare(terminal, "visible", true);
        compare(launcher.close(), false);
        tryCompare(terminal, "visible", false);
        compare(launcher.visible, true);
        tryCompare(grid.currentItem, "activeFocus", true);
    }

    function test_closeInTheKioskDismissesAFailedLaunch() {
        enterKiosk();
        focusTile(0);
        keyClick(Qt.Key_Return);
        tryCompare(grownUp, "visible", true);
        compare(launcher.close(), false);
        tryCompare(grownUp, "visible", false);
        compare(appLauncher.state, AppLauncher.Idle);
        tryCompare(grid.currentItem, "activeFocus", true);
    }

    function test_closeInTheKioskKeepsTheGrownUpScreenForAWindowOnItsOwn() {
        enterKiosk();
        appLauncher.windowOpened("w1", "steam", "Steam");
        tryCompare(grownUp, "visible", true);
        compare(launcher.close(), false);
        compare(grownUp.visible, true);
        compare(appLauncher.state, AppLauncher.Interrupted);
        appLauncher.windowClosed("w1");
        tryCompare(grownUp, "visible", false);
    }

    // ---- Log out (ADR-0021) ----

    function giveLogOut(program) {
        launcher.logOutProgram = program;
        tryVerify(() => findChild(launcher, "logOutTile").visible);
    }

    function fixturePath(name) {
        return Qt.resolvedUrl("fixtures/" + name).toString().replace("file://", "");
    }

    // A launcher run without --log-out, as under Plasma, has no Log out, and
    // Up from the top row still wraps as it always did.
    function test_noProgramNoLogOut() {
        compare(findChild(launcher, "logOutTile").visible, false);
        keyClick(Qt.Key_Up);
        verify(grid.currentIndex !== 0);
        tryCompare(grid.currentItem, "activeFocus", true);
    }

    function test_upFromTheTopRowReachesLogOutAndDownComesBack() {
        giveLogOut(fixturePath("log-out"));
        const logOutTile = findChild(launcher, "logOutTile");
        focusTile(1);
        keyClick(Qt.Key_Up);
        tryCompare(logOutTile, "activeFocus", true);
        keyClick(Qt.Key_Down);
        tryCompare(grid.currentItem, "activeFocus", true);
        compare(grid.currentIndex, 1);
        // From the second row, Up is an ordinary move within the tiles.
        focusTile(4);
        keyClick(Qt.Key_Up);
        compare(grid.currentIndex, 1);
        tryCompare(grid.currentItem, "activeFocus", true);
    }

    // Log out asks first, and Back is where the focus starts, so Enter
    // pressed twice by accident keeps the child where they were.
    function test_logOutAsksFirstAndBackStays() {
        giveLogOut(fixturePath("log-out"));
        const logOutTile = findChild(launcher, "logOutTile");
        const screen = findChild(launcher, "logOutScreen");
        mouseClick(logOutTile);
        tryCompare(screen, "visible", true);
        compare(grid.visible, false);
        tryCompare(findChild(screen, "stayTile"), "activeFocus", true);
        keyClick(Qt.Key_Return);
        tryCompare(screen, "visible", false);
        compare(launcher.logOutAsked, false);
        tryCompare(logOutTile, "activeFocus", true);
    }

    // Held down on Log out, Enter asks once and leaves the question up.
    function test_aHeldKeyAsksOnce() {
        giveLogOut(fixturePath("log-out"));
        const logOutTile = findChild(launcher, "logOutTile");
        const screen = findChild(launcher, "logOutScreen");
        const logOut = findChild(launcher, "logOut");
        keyClick(Qt.Key_Up);
        tryCompare(logOutTile, "activeFocus", true);
        keyPress(Qt.Key_Return);
        tryCompare(screen, "visible", true);
        const stay = findChild(screen, "stayTile");
        tryCompare(stay, "activeFocus", true);
        for (let i = 0; i < 5; ++i) {
            heldKey.repeat(launcher, Qt.Key_Return);
            wait(20);
        }
        keyRelease(Qt.Key_Return);
        compare(screen.visible, true);
        compare(stay.activeFocus, true);
        compare(launcher.logOutAsked, true);
        compare(logOut.state, LogOut.Idle);
    }

    function test_escapeStays() {
        giveLogOut(fixturePath("log-out"));
        const screen = findChild(launcher, "logOutScreen");
        mouseClick(findChild(launcher, "logOutTile"));
        tryCompare(screen, "visible", true);
        keyClick(Qt.Key_Escape);
        tryCompare(screen, "visible", false);
        compare(grid.visible, true);
    }

    function test_closeInTheKioskStays() {
        enterKiosk();
        giveLogOut(fixturePath("log-out"));
        const screen = findChild(launcher, "logOutScreen");
        mouseClick(findChild(launcher, "logOutTile"));
        tryCompare(screen, "visible", true);
        compare(launcher.close(), false);
        tryCompare(screen, "visible", false);
        compare(launcher.visible, true);
    }

    // Confirming starts the program; the session ends from there, so the
    // screen stays up until it does and says it is logging out.
    function test_confirmStartsTheProgram() {
        giveLogOut(fixturePath("log-out"));
        const screen = findChild(launcher, "logOutScreen");
        const logOut = findChild(launcher, "logOut");
        mouseClick(findChild(launcher, "logOutTile"));
        tryCompare(screen, "visible", true);
        keyClick(Qt.Key_Right);
        tryCompare(findChild(screen, "confirmLogOutTile"), "activeFocus", true);
        keyClick(Qt.Key_Return);
        compare(logOut.state, LogOut.Leaving);
        compare(launcher.logOutAsked, true);
        compare(screen.visible, true);
        compare(findChild(screen, "logOutHeading").text, "Logging out.");
        compare(findChild(screen, "logOutSentence").text, "This takes a few seconds.");
        // Nothing left to press, and the focus on the screen that says so.
        compare(findChild(screen, "stayTile").visible, false);
        compare(findChild(screen, "confirmLogOutTile").visible, false);
        tryCompare(screen, "activeFocus", true);
    }

    // A child pressed Log out again and again on the laptop (2026-10-18).
    // Once it is under way, more presses ask nothing more.
    function test_aSecondPressDoesNothingMore() {
        giveLogOut(fixturePath("log-out"));
        const screen = findChild(launcher, "logOutScreen");
        const logOut = findChild(launcher, "logOut");
        const confirmTile = findChild(screen, "confirmLogOutTile");
        const confirmed = createTemporaryObject(signalSpyComponent, testCase, {
            "target": screen,
            "signalName": "confirmed"
        });
        const changed = createTemporaryObject(signalSpyComponent, testCase, {
            "target": logOut,
            "signalName": "stateChanged"
        });
        mouseClick(findChild(launcher, "logOutTile"));
        tryCompare(screen, "visible", true);
        mouseClick(confirmTile);
        compare(confirmed.count, 1);
        compare(changed.count, 1);
        compare(logOut.state, LogOut.Leaving);
        keyClick(Qt.Key_Return);
        keyClick(Qt.Key_Space);
        mouseClick(screen);
        compare(confirmed.count, 1);
        compare(changed.count, 1);
        compare(logOut.state, LogOut.Leaving);
        compare(screen.visible, true);
    }

    // While the session ends there is nothing to go back to: no key, and no
    // close request, brings the tiles back.
    function test_nothingLeavesWhileLoggingOut() {
        enterKiosk();
        giveLogOut(fixturePath("log-out"));
        const screen = findChild(launcher, "logOutScreen");
        mouseClick(findChild(launcher, "logOutTile"));
        tryCompare(screen, "visible", true);
        mouseClick(findChild(screen, "confirmLogOutTile"));
        tryCompare(screen, "activeFocus", true);
        for (const key of [Qt.Key_Escape, Qt.Key_Back, Qt.Key_Return, Qt.Key_Left, Qt.Key_Up, Qt.Key_Down, Qt.Key_Tab]) {
            keyClick(key);
            compare(launcher.logOutAsked, true);
            compare(screen.visible, true);
        }
        compare(launcher.close(), false);
        compare(launcher.visible, true);
        compare(launcher.logOutAsked, true);
        compare(screen.visible, true);
        compare(grid.visible, false);
        compare(findChild(launcher, "logOutTile").visible, false);
    }

    // When the session is still here after the wait, the child is not left
    // on "Logging out." for ever: the question is back, with what to do next,
    // and the focus on Back. Log out again is a new try.
    function test_whenTheWaitRunsOutTheChildCanChooseAgain() {
        giveLogOut(fixturePath("log-out"));
        const screen = findChild(launcher, "logOutScreen");
        const logOut = findChild(launcher, "logOut");
        const heading = findChild(screen, "logOutHeading");
        const stayTile = findChild(screen, "stayTile");
        logOut.waitMilliseconds = 200;
        mouseClick(findChild(launcher, "logOutTile"));
        tryCompare(screen, "visible", true);
        mouseClick(findChild(screen, "confirmLogOutTile"));
        compare(logOut.state, LogOut.Leaving);
        tryCompare(logOut, "state", LogOut.DidNotFinish);
        compare(screen.visible, true);
        compare(heading.text, "Log out did not finish.");
        compare(findChild(screen, "logOutSentence").text, "Try again, or ask a grown-up.");
        compare(stayTile.visible, true);
        tryCompare(stayTile, "activeFocus", true);
        // Log out again: a new try, and the wait again.
        keyClick(Qt.Key_Right);
        tryCompare(findChild(screen, "confirmLogOutTile"), "activeFocus", true);
        keyClick(Qt.Key_Return);
        compare(logOut.state, LogOut.Leaving);
        compare(heading.text, "Logging out.");
        tryCompare(logOut, "state", LogOut.DidNotFinish);
        tryCompare(stayTile, "activeFocus", true);
        // Back goes back to the tiles, and the next question is asked afresh.
        keyClick(Qt.Key_Return);
        tryCompare(screen, "visible", false);
        compare(logOut.state, LogOut.Idle);
        tryCompare(findChild(launcher, "logOutTile"), "activeFocus", true);
        keyClick(Qt.Key_Return);
        tryCompare(screen, "visible", true);
        compare(heading.text, "Log out now?");
    }

    // A program that cannot start does not leave the child on a question
    // that does nothing.
    function test_aProgramThatCannotStartGoesBack() {
        giveLogOut("/nonexistent/cairn-log-out");
        const screen = findChild(launcher, "logOutScreen");
        mouseClick(findChild(launcher, "logOutTile"));
        tryCompare(screen, "visible", true);
        mouseClick(findChild(screen, "confirmLogOutTile"));
        tryCompare(screen, "visible", false);
        compare(launcher.logOutAsked, false);
        tryCompare(findChild(launcher, "logOutTile"), "activeFocus", true);
    }

    // Under Plasma the launcher is an ordinary window, and closing it closes it.
    function test_closeWhenWindowedClosesTheWindow() {
        compare(launcher.visibility, Window.Windowed);
        compare(launcher.close(), true);
        compare(launcher.visible, false);
    }

    // open from the shell goes through the same launcher; a bad launch shows
    // the grown-up screen and Back returns to the terminal, not the tiles.
    function test_openFromTheTerminalLaunchesThroughTheLauncher() {
        const terminal = findChild(launcher, "terminalScreen");
        const input = findChild(launcher, "terminalInput");
        const session = findChild(launcher, "terminalSession");
        verify(session !== null);
        focusTile(5);
        keyClick(Qt.Key_Return);
        tryCompare(terminal, "visible", true);
        input.text = "cd make";
        keyClick(Qt.Key_Return);
        tryCompare(session, "location", "/make");
        input.text = "open quits-badly";
        keyClick(Qt.Key_Return);
        tryCompare(appLauncher, "state", AppLauncher.Failed);
        tryCompare(grownUp, "visible", true);
        compare(grownUp.appTitle, "Quits badly");
        compare(terminal.visible, false);
        keyClick(Qt.Key_Escape);
        tryCompare(grownUp, "visible", false);
        tryCompare(terminal, "visible", true);
        tryCompare(input, "activeFocus", true);
        compare(session.location, "/make");
    }

    // Fourteen tiles plus the Terminal: five rows, two showing. The window
    // slides by whole rows and the focused tile is never off screen.
    function openManyTiles() {
        launcher.destroy();
        launcher = createTemporaryObject(launcherComponent, testCase, {
            "manifestPath": Qt.resolvedUrl("fixtures/manifest-many.json")
        });
        verify(launcher !== null);
        grid = findChild(launcher, "tileGrid");
        appLauncher = findChild(launcher, "launcher");
        grownUp = findChild(launcher, "grownUpScreen");
        launcher.requestActivate();
        tryCompare(launcher, "active", true);
        tryCompare(grid, "count", 15);
        tryVerify(() => grid.currentItem !== null);
        tryCompare(grid.currentItem, "activeFocus", true);
    }

    function test_manyTilesScrollByRowWithTheKeys() {
        openManyTiles();
        const scroller = findChild(launcher, "gridScroller");
        const tileWindow = findChild(launcher, "tileWindow");
        verify(scroller !== null && tileWindow !== null);
        compare(scroller.rows, 5);
        compare(scroller.scrolls, true);
        // The third row peeks: cells are shorter than half the window.
        verify(grid.cellHeight < grid.windowHeight / 2);
        verify(grid.cellHeight * 2.5 <= grid.windowHeight + 1);
        keyClick(Qt.Key_Down);
        compare(scroller.firstRow, 0);
        keyClick(Qt.Key_Down);
        tryCompare(grid, "currentIndex", 6);
        compare(scroller.firstRow, 1);
        tryCompare(grid, "y", tileWindow.ring - grid.cellHeight);
        tryCompare(grid.currentItem, "activeFocus", true);
        // The focused tile is inside the window.
        const tileTop = grid.currentItem.y + grid.y;
        verify(tileTop >= 0 && tileTop + grid.currentItem.height <= tileWindow.height);
        keyClick(Qt.Key_Up);
        keyClick(Qt.Key_Up);
        tryCompare(grid, "currentIndex", 0);
        tryCompare(grid, "y", tileWindow.ring);
    }

    function test_wheelMovesTheFocusOneRow() {
        openManyTiles();
        const scroller = findChild(launcher, "gridScroller");
        mouseWheel(grid, grid.width / 2, grid.height / 4, 0, -120);
        tryCompare(grid, "currentIndex", 3);
        mouseWheel(grid, grid.width / 2, grid.height / 4, 0, -120);
        tryCompare(grid, "currentIndex", 6);
        tryCompare(scroller, "firstRow", 1);
        mouseWheel(grid, grid.width / 2, grid.height / 4, 0, 120);
        tryCompare(grid, "currentIndex", 3);
        compare(scroller.firstRow, 1);
    }

    // Under labwc, Qt on Wayland says every wheel event comes from a
    // touchpad, a mouse wheel's too. A notch still moves the focus one row.
    function test_aWheelOnWaylandMovesTheFocusOneRow() {
        openManyTiles();
        const scroller = findChild(launcher, "gridScroller");
        const point = grid.mapToItem(null, grid.width / 2, grid.height / 4);
        wayland.wheel(launcher, point.x, point.y, -120);
        tryCompare(grid, "currentIndex", 3);
        wayland.wheel(launcher, point.x, point.y, -120);
        tryCompare(grid, "currentIndex", 6);
        tryCompare(scroller, "firstRow", 1);
        wayland.wheel(launcher, point.x, point.y, 120);
        tryCompare(grid, "currentIndex", 3);
    }

    // Two fingers on a touchpad send many small moves. The focus moves a row
    // for each 100 px they go, not a row for each move, and the count starts
    // afresh when they lift.
    function test_twoFingersMoveTheFocusARowForEachRowOfDistance() {
        openManyTiles();
        const scroller = findChild(launcher, "gridScroller");
        const point = grid.mapToItem(null, grid.width / 2, grid.height / 4);
        for (let step = 0; step < 9; ++step)
            wayland.fingers(launcher, point.x, point.y, -10, Qt.ScrollUpdate);
        compare(grid.currentIndex, 0);
        wayland.fingers(launcher, point.x, point.y, -10, Qt.ScrollUpdate);
        tryCompare(grid, "currentIndex", 3);
        for (let step = 0; step < 10; ++step)
            wayland.fingers(launcher, point.x, point.y, -10, Qt.ScrollUpdate);
        tryCompare(grid, "currentIndex", 6);
        tryCompare(scroller, "firstRow", 1);
        wayland.fingers(launcher, point.x, point.y, -60, Qt.ScrollUpdate);
        wayland.fingers(launcher, point.x, point.y, 0, Qt.ScrollEnd);
        wayland.fingers(launcher, point.x, point.y, -60, Qt.ScrollUpdate);
        compare(grid.currentIndex, 6);
        wayland.fingers(launcher, point.x, point.y, 50, Qt.ScrollUpdate);
        wayland.fingers(launcher, point.x, point.y, 50, Qt.ScrollUpdate);
        tryCompare(grid, "currentIndex", 3);
        wayland.fingers(launcher, point.x, point.y, 0, Qt.ScrollEnd);
        tryCompare(grid.currentItem, "activeFocus", true);
    }

    // Two fingers go `pixels` at (x, y) in the window, ten at a time, from
    // the start of the gesture to the lift. Down is negative.
    function swipe(x, y, pixels) {
        const step = pixels < 0 ? -10 : 10;
        wayland.fingers(launcher, x, y, 0, Qt.ScrollBegin);
        for (let moved = 0; moved !== pixels; moved += step)
            wayland.fingers(launcher, x, y, step, Qt.ScrollUpdate);
        wayland.fingers(launcher, x, y, 0, Qt.ScrollEnd);
    }

    // A child on a touchpad is not pointing at anything, and the pointer
    // may rest on the bar above the tiles or in a margin around them. Two
    // fingers scroll the tiles from anywhere on the screen.
    function test_twoFingersScrollTheTilesFromAnywhereOnTheScreen() {
        openManyTiles();
        giveLogOut(fixturePath("log-out"));
        const header = findChild(launcher, "header");
        const logOutTile = findChild(launcher, "logOutTile");
        const places = [logOutTile.mapToItem(null, logOutTile.width / 2, logOutTile.height / 2), header.mapToItem(null, header.width / 4, header.height / 2), Qt.point(launcher.width / 2, 2), Qt.point(2, launcher.height / 2), Qt.point(launcher.width - 2, launcher.height / 2), Qt.point(launcher.width / 2, launcher.height - 2)];
        for (const place of places) {
            swipe(place.x, place.y, -100);
            tryCompare(grid, "currentIndex", 3);
            swipe(place.x, place.y, 100);
            tryCompare(grid, "currentIndex", 0);
        }
    }

    // After Log out and then Stay the focus is on Log out. Two fingers that
    // move the focus a row bring it back to the tiles, as Down does.
    function test_aSwipeBringsTheFocusBackFromLogOut() {
        openManyTiles();
        giveLogOut(fixturePath("log-out"));
        const logOutTile = findChild(launcher, "logOutTile");
        const screen = findChild(launcher, "logOutScreen");
        mouseClick(logOutTile);
        tryCompare(screen, "visible", true);
        keyClick(Qt.Key_Return);
        tryCompare(logOutTile, "activeFocus", true);
        const point = grid.mapToItem(null, grid.width / 2, grid.height / 4);
        // Up from the top row goes nowhere, and Log out keeps the focus.
        swipe(point.x, point.y, 100);
        compare(grid.currentIndex, 0);
        compare(logOutTile.activeFocus, true);
        swipe(point.x, point.y, -100);
        tryCompare(grid, "currentIndex", 3);
        tryCompare(grid.currentItem, "activeFocus", true);
        compare(logOutTile.activeFocus, false);
    }

    // While another screen is up, two fingers leave the tiles behind it
    // alone, and the focus where it is: Enter on the question still stays.
    function test_twoFingersDoNothingBehindAnotherScreen() {
        giveLogOut(fixturePath("log-out"));
        const screen = findChild(launcher, "logOutScreen");
        mouseClick(findChild(launcher, "logOutTile"));
        tryCompare(screen, "visible", true);
        const stay = findChild(screen, "stayTile");
        tryCompare(stay, "activeFocus", true);
        swipe(launcher.width / 2, launcher.height / 2, -100);
        compare(grid.currentIndex, 0);
        compare(stay.activeFocus, true);
        keyClick(Qt.Key_Return);
        tryCompare(screen, "visible", false);
        // The Terminal, from its tile at the end of the second row.
        const terminal = findChild(launcher, "terminalScreen");
        const input = findChild(launcher, "terminalInput");
        focusTile(5);
        keyClick(Qt.Key_Return);
        tryCompare(terminal, "visible", true);
        tryCompare(input, "activeFocus", true);
        swipe(launcher.width / 2, launcher.height / 2, 100);
        compare(grid.currentIndex, 5);
        compare(input.activeFocus, true);
    }

    function test_sixTilesFillTwoRowsAndDoNotScroll() {
        const scroller = findChild(launcher, "gridScroller");
        const tileWindow = findChild(launcher, "tileWindow");
        compare(scroller.scrolls, false);
        compare(grid.cellHeight, grid.windowHeight / 2);
        focusTile(5);
        compare(grid.y, tileWindow.ring);
        mouseWheel(grid, grid.width / 2, grid.height / 4, 0, -120);
        compare(grid.currentIndex, 5);
    }

    // Steam's full names ran into the next tile on the first laptop
    // (2026-10-07), and the first fix cut Log out, a tile one line tall.
    function test_aTitleStaysInsideItsTile_data() {
        return [
            {
                tag: "one-line-tile",
                title: "Log out",
                width: 192,
                height: 56,
                wraps: false,
                truncated: false
            },
            {
                tag: "wraps",
                title: "Putt-Putt and Fatty Bear's Activity Pack",
                width: 480,
                height: 200,
                wraps: true,
                truncated: false
            },
            {
                tag: "ends-in-an-ellipsis",
                title: "Putt-Putt and Fatty Bear's Activity Pack and Pep's Balloon-o-Rama and Pep's Dog on a Stick",
                width: 360,
                height: 200,
                wraps: true,
                truncated: true
            }
        ];
    }

    function test_aTitleStaysInsideItsTile(data) {
        const tile = createTemporaryObject(tileComponent, testCase, {
            "title": data.title,
            "kind": TileModel.Games,
            "accessibleName": data.title,
            "width": data.width,
            "height": data.height
        });
        verify(tile !== null);
        const label = findChild(tile, "tileTitle");
        verify(label !== null);
        verify(label.lineCount >= 1);
        compare(label.lineCount > 1, data.wraps);
        compare(label.truncated, data.truncated);
        verify(label.contentWidth <= label.width);
        verify(label.x > 0 && label.x + label.width < tile.width);
        verify(label.y >= 0 && label.y + label.contentHeight <= tile.height);
    }

    // While Steam is still working on a game after the first wait, the
    // starting screen says it is getting ready (ADR-0036); before that, and
    // for every other tile, it names the tile and nothing more.
    function test_aGameSteamIsGettingReadySaysSo_data() {
        return [
            {
                tag: "starting",
                gettingReady: false,
                name: "Arthur's Birthday is starting."
            },
            {
                tag: "getting ready",
                gettingReady: true,
                name: "Arthur's Birthday is starting. Getting it ready. This can take a few minutes."
            }
        ];
    }

    function test_aGameSteamIsGettingReadySaysSo(data) {
        // Inside the launcher's window, which is on the screen, so the
        // sentence's visibility is its own.
        const starting = createTemporaryObject(startingComponent, launcher.contentItem, {
            "appTitle": "Arthur's Birthday",
            "gettingReady": data.gettingReady,
            "width": 800,
            "height": 600
        });
        verify(starting !== null);
        const ready = findChild(starting, "gettingReadySentence");
        verify(ready !== null);
        compare(ready.visible, data.gettingReady);
        compare(starting.Accessible.name, data.name);
    }

    // When the launcher knows what will help, the grown-up screen says it in
    // one line under the sentence, at the sentence's size, and a screen
    // reader hears it with the screen (ADR-0045, ADR-0049). Otherwise there
    // is no line.
    function test_theGrownUpScreenSaysWhatWillHelp_data() {
        return [
            {
                tag: "nothing to add",
                step: AppLauncher.None,
                shown: false,
                text: "",
                description: "Pajama Sam 2 did not start."
            },
            {
                tag: "log out and back in",
                step: AppLauncher.LogOutAndBackIn,
                shown: true,
                text: "Log out and back in, then try it again.",
                description: "Pajama Sam 2 did not start. Log out and back in, then try it again."
            },
            {
                tag: "log out for a grown-up",
                step: AppLauncher.LogOutForAGrownUp,
                shown: true,
                text: "Log out, then a grown-up can fix it from their own login.",
                description: "Pajama Sam 2 did not start. Log out, then a grown-up can fix it from their own login."
            }
        ];
    }

    function test_theGrownUpScreenSaysWhatWillHelp(data) {
        // Inside the launcher's window, which is on the screen, so the
        // line's visibility is its own.
        const screen = createTemporaryObject(grownUpComponent, launcher.contentItem, {
            "appTitle": "Pajama Sam 2",
            "openedOnItsOwn": false,
            "comingSoon": false,
            "grownUpStep": data.step,
            "width": 800,
            "height": 600
        });
        verify(screen !== null);
        const step = findChild(screen, "grownUpStep");
        verify(step !== null);
        compare(step.visible, data.shown);
        compare(screen.Accessible.description, data.description);
        if (!data.shown)
            return;
        compare(step.text, data.text);
        compare(step.Accessible.name, step.text);
        verify(step.font.pixelSize >= Tokens.minChild);
        compare(step.font.pixelSize, findChild(screen, "grownUpSentence").font.pixelSize);
        verify(step.y > findChild(screen, "grownUpSentence").y);
        verify(step.y < findChild(screen, "backTile").y);
    }

    // In the launcher's smallest window, with a game's title long enough to
    // take two lines, the screen still fits with either line: nothing above
    // the top, and Back whole at the bottom.
    function test_theGrownUpScreenFitsTheSmallestWindow_data() {
        return [
            {
                tag: "log out and back in",
                step: AppLauncher.LogOutAndBackIn
            },
            {
                tag: "log out for a grown-up",
                step: AppLauncher.LogOutForAGrownUp
            }
        ];
    }

    function test_theGrownUpScreenFitsTheSmallestWindow(data) {
        const screen = createTemporaryObject(grownUpComponent, launcher.contentItem, {
            "appTitle": "Pajama Sam 2: Thunder And Lightning Aren't So Frightening",
            "openedOnItsOwn": false,
            "comingSoon": false,
            "grownUpStep": data.step,
            "width": launcher.minimumWidth,
            "height": launcher.minimumHeight
        });
        verify(screen !== null);
        const heading = findChild(screen, "grownUpHeading");
        const backTile = findChild(screen, "backTile");
        waitForRendering(screen);
        verify(findChild(screen, "grownUpSentence").lineCount >= 2);
        verify(heading.mapToItem(screen, 0, 0).y >= 0);
        verify(backTile.mapToItem(screen, 0, backTile.height).y <= screen.height);
    }
}

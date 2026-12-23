// SPDX-License-Identifier: Apache-2.0
import QtQuick
import QtQuick.Window
import QtTest
import Cairn.Brand
import Cairn.Greeter

// The real theme from greeter/theme with a stand-in for SDDM. Accounts: Ada
// (L1), Ben (L3) and Test Guardian (a Guardian, named as on the test VM),
// shown in that order.
TestCase {
    id: testCase

    name: "LoginScreen"
    when: windowShown

    property Item screen
    property ListView tiles
    property Item passwordRow
    property Item message
    property Item power
    // Some time on some day; the wrong tries are counted from here.
    readonly property real now: 1800000000

    // A TestCase is never visible itself, so the screen gets a window, the
    // size of the smallest laptop screen the design targets.
    Window {
        id: host

        width: 1280
        height: 800
        visible: true
    }

    SignalSpy {
        id: logins

        target: sddm
        signalName: "loggedIn"
    }

    // A family with no one in it.
    Component {
        id: emptyFamily

        FamilyModel {
            sourceModel: ListModel {}
        }
    }

    function init() {
        const component = Qt.createComponent(Qt.resolvedUrl("../theme/Main.qml"));
        compare(component.status, Component.Ready, component.errorString());
        screen = createTemporaryObject(component, host.contentItem, {
            "family": testFamily,
            "width": host.width,
            "height": host.height
        });
        verify(screen !== null);
        // No one on a visit, whatever the machine running the tests has in
        // /run/cairn.
        screen.failedLogin.visitsFile = Qt.resolvedUrl("fixtures/no-visits");
        // No wrong tries, whatever the machine running the tests has in
        // /var/lib/faillock, and a clock that holds still.
        faillock.reset();
        faillock.setSettings("deny = 3\nunlock_time = 600\n");
        screen.accountLock.settingsFile = faillock.settingsFile;
        screen.accountLock.fixedTime = at(now);
        tiles = findChild(screen, "familyTiles");
        passwordRow = findChild(screen, "passwordRow");
        message = findChild(screen, "message");
        verify(tiles !== null && passwordRow !== null && message !== null);
        power = findChild(screen, "power");
        verify(power !== null);
        sddm.resetPower();
        logins.clear();
        host.requestActivate();
        tryVerify(() => host.active);
        tiles.forceActiveFocus();
        waitForRendering(screen);
    }

    function at(seconds) {
        return new Date(seconds * 1000);
    }

    function powerItem(name) {
        const item = findChild(power, name);
        verify(item !== null, name);
        return item;
    }

    // Whether two items come within half the screen's spacing of each
    // other.
    function crowd(a, b) {
        const gap = Tokens.headingSize / 2;
        const p = a.mapToItem(screen, 0, 0);
        const q = b.mapToItem(screen, 0, 0);
        return p.x < q.x + b.width + gap && q.x < p.x + a.width + gap && p.y < q.y + b.height + gap && q.y < p.y + a.height + gap;
    }

    function wrongTries(loginName, count, time) {
        for (let i = 0; i < count; ++i)
            faillock.addFailure(loginName, time);
    }

    // Opens the Guardian's password row and sends a password.
    function tryAPassword() {
        mouseClick(tiles.itemAtIndex(2));
        keyClick(Qt.Key_X);
        keyClick(Qt.Key_Return);
    }

    function test_familyInOrder() {
        compare(tiles.count, 3);
        compare(tiles.itemAtIndex(0).displayName, "Ada");
        compare(tiles.itemAtIndex(1).displayName, "Ben");
        compare(tiles.itemAtIndex(2).displayName, "Test Guardian");
        compare(tiles.itemAtIndex(0).Accessible.name, "Ada");
    }

    function test_aYoungChildLogsInWithOnePress() {
        compare(tiles.currentIndex, 0);
        keyClick(Qt.Key_Return);
        compare(logins.count, 1);
        compare(sddm.lastUser, "ada");
        compare(sddm.lastPassword, "");
        verify(!passwordRow.visible);
    }

    function test_aClickWorksToo() {
        mouseClick(tiles.itemAtIndex(0));
        compare(logins.count, 1);
        compare(sddm.lastUser, "ada");
    }

    // On the test VM the grown-up's tile read "Test Gua…". A first and last
    // name wrap onto two lines, whole, and the tile still fits its row.
    function test_aLongNameWrapsToTwoLines() {
        const tile = tiles.itemAtIndex(2);
        const name = findChild(tile, "tileName");
        compare(name.text, "Test Guardian");
        compare(name.lineCount, 2);
        verify(!name.truncated);
        verify(name.contentWidth <= name.width);
        verify(tile.height <= tiles.height);
    }

    // A name breaks only between words. "Christopher" is wider than the
    // tile. Split at any letter, it read "Christophe" over "r", which is
    // hard for an early reader to recognise. Now it stays on one line and
    // ends in an ellipsis inside the tile.
    function test_aLongWordIsNeverSplit() {
        const tile = tiles.itemAtIndex(0);
        tile.displayName = "Christopher";
        const name = findChild(tile, "tileName");
        compare(name.lineCount, 1);
        verify(name.truncated);
        verify(name.contentWidth <= name.width);
    }

    // A name too long for the password box in any font ends in an ellipsis
    // inside the box, rather than being cut off mid-letter at its edge.
    function test_aLongNameStaysInsideThePasswordBox() {
        mouseClick(tiles.itemAtIndex(2));
        passwordRow.displayName = "Alexandra Montgomery-Smith";
        const field = findChild(passwordRow, "passwordField");
        const placeholder = findChild(passwordRow, "passwordPlaceholder");
        verify(placeholder.visible);
        verify(placeholder.truncated);
        verify(placeholder.contentWidth <= field.width);
    }

    // The Guardian's tile never logs in by itself: it opens the password row.
    function test_aGuardianIsAskedForAPassword() {
        keyClick(Qt.Key_Right);
        keyClick(Qt.Key_Right);
        compare(tiles.currentIndex, 2);
        keyClick(Qt.Key_Return);
        compare(logins.count, 0);
        verify(passwordRow.visible);
        const field = findChild(passwordRow, "passwordField");
        verify(field.activeFocus);
        keyClick(Qt.Key_S);
        keyClick(Qt.Key_E);
        keyClick(Qt.Key_Return);
        compare(logins.count, 1);
        compare(sddm.lastUser, "guardian");
        compare(sddm.lastPassword, "se");
    }

    // Enter on an empty field sends nothing, so it never counts towards the
    // lockout.
    function test_anEmptyPasswordIsNotATry() {
        mouseClick(tiles.itemAtIndex(2));
        keyClick(Qt.Key_Return);
        mouseClick(findChild(passwordRow, "logInButton"));
        compare(logins.count, 0);
        verify(passwordRow.visible);
    }

    function test_anOlderChildIsAskedForAPassword() {
        keyClick(Qt.Key_Right);
        keyClick(Qt.Key_Return);
        compare(logins.count, 0);
        verify(passwordRow.visible);
    }

    function test_escapeGoesBackToTheTiles() {
        keyClick(Qt.Key_Left);
        compare(tiles.currentIndex, 2);
        keyClick(Qt.Key_Return);
        verify(passwordRow.visible);
        keyClick(Qt.Key_Escape);
        verify(!passwordRow.visible);
        verify(tiles.activeFocus);
        compare(logins.count, 0);
    }

    function test_aWrongPasswordSaysSoAndClears() {
        mouseClick(tiles.itemAtIndex(2));
        keyClick(Qt.Key_X);
        keyClick(Qt.Key_Return);
        compare(logins.count, 1);
        sddm.fail();
        verify(passwordRow.visible);
        verify(message.visible);
        verify(message.text.indexOf("did not work") >= 0);
        compare(findChild(passwordRow, "passwordField").text, "");
        verify(findChild(passwordRow, "passwordField").activeFocus);
    }

    // A child's login that fails is not the child's fault, and says so the
    // same way the launcher does.
    function test_aChildsFailedLoginNeedsAGrownUp() {
        keyClick(Qt.Key_Return);
        sddm.fail();
        compare(message.text, "Something needs a grown-up.");
        verify(!passwordRow.visible);
    }

    // A grown-up has the child's Steam open from their own login, so PAM
    // says no, and the screen says why without blame (ADR-0032).
    function test_aChildOnASteamVisitIsToldToTryAgainSoon() {
        screen.failedLogin.visitsFile = Qt.resolvedUrl("fixtures/steam-visits-ada");
        keyClick(Qt.Key_Return);
        sddm.fail();
        compare(message.text, "A grown-up is setting something up for you. Try again soon.");
        verify(!passwordRow.visible);
        verify(tiles.activeFocus);
    }

    // An older child's password was right; the visit is still why.
    function test_anOlderChildOnAVisitIsNotToldThePasswordWasWrong() {
        screen.failedLogin.visitsFile = Qt.resolvedUrl("fixtures/steam-visits-ben");
        keyClick(Qt.Key_Right);
        keyClick(Qt.Key_Return);
        keyClick(Qt.Key_X);
        keyClick(Qt.Key_Return);
        compare(logins.count, 1);
        sddm.fail();
        compare(message.text, "A grown-up is setting something up for you. Try again soon.");
        verify(!passwordRow.visible);
        verify(tiles.activeFocus);
    }

    // Another child's visit changes nothing for this one.
    function test_anotherChildsVisitIsNotThisChildsReason() {
        screen.failedLogin.visitsFile = Qt.resolvedUrl("fixtures/steam-visits-ben");
        keyClick(Qt.Key_Return);
        sddm.fail();
        compare(message.text, "Something needs a grown-up.");
    }

    // While SDDM is answering, a second press does nothing.
    function test_oneLoginAtATime() {
        keyClick(Qt.Key_Return);
        mouseClick(tiles.itemAtIndex(0));
        keyClick(Qt.Key_Return);
        compare(logins.count, 1);
    }

    // The login screen is Ink, so every focus ring on it is the one for Ink.
    // The ring for Sand and Paper is Fjord, 1.97:1 on Ink (#216).
    function test_theRingsAreTheOnesForInk() {
        const ring = findChild(tiles.itemAtIndex(0), "focusRing");
        verify(ring.visible);
        compare(ring.border.color, Tokens.focusOnInk);
        mouseClick(tiles.itemAtIndex(2));
        const box = findChild(passwordRow, "passwordBox");
        verify(findChild(passwordRow, "passwordField").activeFocus);
        compare(box.border.color, Tokens.focusOnInk);
        const back = findChild(passwordRow, "backButton");
        back.forceActiveFocus();
        verify(back.border.width > 0);
        compare(back.border.color, Tokens.focusOnInk);
    }

    // With two or more tries left, no count: a number on every try is noise.
    function test_aWrongPasswordWithTriesLeftSaysTryAgain() {
        tryAPassword();
        wrongTries("guardian", 1, now);
        sddm.fail();
        compare(message.text, "That password did not work. Try again.");
    }

    // The issue's sentence, with the real numbers, drawn as written.
    function test_beforeTheLastTryItWarns() {
        wrongTries("guardian", 1, now - 30);
        tryAPassword();
        wrongTries("guardian", 1, now);
        sddm.fail();
        compare(message.text, "That password did not work. One more wrong try locks this account for 10 minutes.");
        compare(findChild(passwordRow, "passwordField").text, "");
        verify(findChild(passwordRow, "passwordField").activeFocus);
    }

    // The third wrong try says the lock at once, and SDDM's second
    // loginFailed gives the same words.
    function test_theTryThatLocksSaysSo() {
        wrongTries("guardian", 2, now - 30);
        tryAPassword();
        wrongTries("guardian", 1, now);
        sddm.fail();
        const locked = "This account is locked after too many wrong passwords. Try again in 10 minutes.";
        compare(message.text, locked);
        sddm.fail();
        compare(message.text, locked);
        verify(passwordRow.visible);
    }

    // The right password while locked is refused by PAM; the screen never
    // calls it wrong, and the row stays open, since PAM is the gate.
    function test_aTryWhileLockedIsNotCalledWrong() {
        wrongTries("guardian", 3, now - 120);
        tryAPassword();
        sddm.fail();
        compare(message.text, "This account is locked after too many wrong passwords. Try again in 8 minutes.");
        verify(message.text.indexOf("did not work") < 0);
        verify(passwordRow.visible);
        verify(findChild(passwordRow, "passwordField").activeFocus);
    }

    // A lock from sudo or the lock screen shows as soon as the tile is
    // chosen, before anyone types.
    function test_aLockedTileSaysSoBeforeTyping() {
        wrongTries("guardian", 3, now - 60);
        mouseClick(tiles.itemAtIndex(2));
        compare(logins.count, 0);
        compare(message.text, "This account is locked after too many wrong passwords. Try again in 9 minutes.");
        compare(message.Accessible.name, message.text);
        verify(passwordRow.visible);
        verify(findChild(passwordRow, "passwordField").activeFocus);
    }

    function test_itCountsDownByTheMinute() {
        wrongTries("guardian", 3, now);
        mouseClick(tiles.itemAtIndex(2));
        screen.accountLock.fixedTime = at(now + 59);
        compare(message.text, "This account is locked after too many wrong passwords. Try again in 10 minutes.");
        screen.accountLock.fixedTime = at(now + 539);
        compare(message.text, "This account is locked after too many wrong passwords. Try again in 2 minutes.");
        screen.accountLock.fixedTime = at(now + 540);
        compare(message.text, "This account is locked after too many wrong passwords. Try again in less than a minute.");
        // faillock still refuses at exactly ten minutes.
        screen.accountLock.fixedTime = at(now + 600);
        compare(message.text, "This account is locked after too many wrong passwords. Try again in less than a minute.");
        // Focus elsewhere, so the end of the lock has to bring it back.
        findChild(passwordRow, "backButton").forceActiveFocus();
        screen.accountLock.fixedTime = at(now + 601);
        compare(message.text, "You can try again now.");
        compare(message.Accessible.name, "You can try again now.");
        verify(findChild(passwordRow, "passwordField").activeFocus);
        // A wrong password now gets the short words. faillock forgets the
        // old tries once the lock has run out.
        keyClick(Qt.Key_X);
        keyClick(Qt.Key_Return);
        faillock.reset();
        wrongTries("guardian", 1, now + 601);
        sddm.fail();
        compare(message.text, "That password did not work. Try again.");
    }

    // A try sent in the last seconds of a lock is refused for the lock,
    // and PAM answers after the lock has run out. The password was never
    // checked, so it is not called wrong.
    function test_aTryAsTheLockEndsIsNotCalledWrong() {
        wrongTries("guardian", 3, now);
        screen.accountLock.fixedTime = at(now + 599);
        tryAPassword();
        screen.accountLock.fixedTime = at(now + 601);
        sddm.fail();
        compare(message.text, "You can try again now.");
        verify(passwordRow.visible);
    }

    function test_aLockUntilResetSaysAGrownUpCanUnlockIt() {
        faillock.setSettings("deny = 3\nunlock_time = never\n");
        wrongTries("guardian", 3, now - 86400);
        mouseClick(tiles.itemAtIndex(2));
        compare(message.text, "This account is locked after too many wrong passwords. A grown-up can unlock it.");
    }

    // The record's newest try is later than the clock.
    function test_aClockSetBackSaysTryAgainLater() {
        wrongTries("guardian", 3, now);
        screen.accountLock.fixedTime = at(now - 3600);
        mouseClick(tiles.itemAtIndex(2));
        compare(message.text, "This account is locked after too many wrong passwords. Try again later.");
    }

    function test_beforeTheLastTryOfALockUntilResetItWarns() {
        faillock.setSettings("deny = 3\nunlock_time = never\n");
        wrongTries("guardian", 1, now - 30);
        tryAPassword();
        wrongTries("guardian", 1, now);
        sddm.fail();
        compare(message.text, "That password did not work. One more wrong try locks this account.");
    }

    // A lock sentence that can no longer be worked out does not stay up.
    function test_aLockThatBecomesUnclearTakesItsWordsAway() {
        wrongTries("guardian", 3, now);
        mouseClick(tiles.itemAtIndex(2));
        verify(message.text.indexOf("locked") >= 0);
        faillock.setSettings("admin_group = wheel\n");
        screen.accountLock.fixedTime = at(now + 1);
        compare(screen.accountLock.state, AccountLock.Unknown);
        compare(message.text, "");
    }

    // A grown-up's faillock --reset shows without anyone touching the screen.
    function test_aResetShowsByItself() {
        wrongTries("guardian", 3, now);
        mouseClick(tiles.itemAtIndex(2));
        verify(message.text.indexOf("locked") >= 0);
        faillock.reset();
        tryCompare(message, "text", "You can try again now.");
    }

    function test_backLeavesTheLockWords() {
        wrongTries("guardian", 3, now);
        mouseClick(tiles.itemAtIndex(2));
        keyClick(Qt.Key_Escape);
        compare(message.text, "");
        compare(screen.accountLock.loginName, "");
        verify(tiles.activeFocus);
    }

    // When the lock cannot be worked out, the old words stay, and nothing
    // claims a lock.
    function test_aLockThatCannotBeWorkedOutKeepsThePlainWords() {
        faillock.setSettings("admin_group = wheel\n");
        wrongTries("guardian", 3, now);
        mouseClick(tiles.itemAtIndex(2));
        compare(message.text, "");
        keyClick(Qt.Key_X);
        keyClick(Qt.Key_Return);
        sddm.fail();
        compare(message.text, "That password did not work. After a few wrong tries, the account waits a few minutes before it lets anyone try again.");
    }

    // L1 and L2 children are let in before faillock, so a stray record
    // changes nothing for them.
    function test_aYoungChildWithAStrayRecordStillLogsInAtOnce() {
        wrongTries("ada", 3, now);
        keyClick(Qt.Key_Return);
        compare(logins.count, 1);
        compare(sddm.lastUser, "ada");
        compare(message.text, "");
    }

    // Restart and Power off (ADR-0063). Anyone may press them; each asks
    // once, starting on Back, before it acts.

    function test_powerButtonsShowWhatSddmOffers() {
        verify(powerItem("restartButton").visible);
        verify(powerItem("powerOffButton").visible);
        sddm.canReboot = false;
        verify(!powerItem("restartButton").visible);
        verify(powerItem("powerOffButton").visible);
        sddm.canPowerOff = false;
        verify(!powerItem("powerOffButton").visible);
        sddm.canReboot = true;
        verify(powerItem("restartButton").visible);
    }

    // The tiles stay where they were.
    function test_powerButtonsSitBelowTheTiles() {
        const row = powerItem("powerButtons");
        const tilesBottom = tiles.mapToItem(screen, 0, tiles.height).y;
        verify(row.mapToItem(screen, 0, 0).y >= tilesBottom);
        sddm.canReboot = false;
        sddm.canPowerOff = false;
        const before = tiles.mapToItem(screen, 0, 0).y;
        sddm.canReboot = true;
        sddm.canPowerOff = true;
        compare(tiles.mapToItem(screen, 0, 0).y, before);
    }

    // The rows along the bottom keep clear of the password row and of the
    // longest words under it, on the smallest screens the design targets
    // and the kids' laptop's. Without the clear band, 768 px left 7 px.
    // The question keeps to the left of the buttons that opened it, so a
    // double tap never reaches it.
    function test_theBottomRowsKeepClear_data() {
        return [
            {
                tag: "1024x768",
                width: 1024,
                height: 768
            },
            {
                tag: "1280x800",
                width: 1280,
                height: 800
            },
            {
                tag: "1366x768",
                width: 1366,
                height: 768
            }
        ];
    }

    function test_theBottomRowsKeepClear(data) {
        const before = Qt.size(host.width, host.height);
        try {
            host.width = data.width;
            host.height = data.height;
            screen.width = data.width;
            screen.height = data.height;
            faillock.setSettings("admin_group = wheel\n");
            tryAPassword();
            sddm.fail();
            compare(message.text, "That password did not work. After a few wrong tries, the account waits a few minutes before it lets anyone try again.");
            waitForRendering(screen);
            const buttons = powerItem("powerButtons");
            verify(!crowd(buttons, message), "the buttons and the words");
            verify(!crowd(buttons, passwordRow), "the buttons and the password row");
            mouseClick(powerItem("powerOffButton"));
            waitForRendering(screen);
            const question = powerItem("powerQuestion");
            verify(question.visible);
            verify(!crowd(question, message), "the question and the words");
            verify(!crowd(question, passwordRow), "the question and the password row");
            verify(question.mapToItem(screen, question.width, 0).x < buttons.mapToItem(screen, 0, 0).x);
        } finally {
            host.width = before.width;
            host.height = before.height;
        }
    }

    function test_powerOffAsksFirst() {
        mouseClick(powerItem("powerOffButton"));
        compare(sddm.powerOffs, 0);
        compare(sddm.reboots, 0);
        verify(powerItem("powerQuestion").visible);
        compare(powerItem("powerQuestionText").text, "Power off the computer?");
        compare(powerItem("powerConfirmButton").text, "Power off");
        verify(!powerItem("powerButtons").visible);
    }

    function test_restartAsksFirst() {
        mouseClick(powerItem("restartButton"));
        compare(sddm.reboots, 0);
        compare(powerItem("powerQuestionText").text, "Restart the computer?");
        compare(powerItem("powerConfirmButton").text, "Restart");
        // A screen reader's press on the hidden Power off asks nothing new,
        // and Back still gives the focus back to the tiles.
        powerItem("powerOffButton").Accessible.pressAction();
        compare(powerItem("powerQuestionText").text, "Restart the computer?");
        mouseClick(powerItem("powerBackButton"));
        verify(tiles.activeFocus);
    }

    // A stray Enter or Space answers Back. The focus goes back where it
    // was: to the tiles after a tap, to the button after a key.
    function test_theQuestionStartsOnBack() {
        mouseClick(powerItem("powerOffButton"));
        verify(powerItem("powerBackButton").activeFocus);
        keyClick(Qt.Key_Return);
        compare(sddm.powerOffs, 0);
        verify(!powerItem("powerQuestion").visible);
        verify(tiles.activeFocus);
        powerItem("restartButton").forceActiveFocus();
        keyClick(Qt.Key_Return);
        verify(powerItem("powerBackButton").activeFocus);
        keyClick(Qt.Key_Space);
        compare(sddm.reboots, 0);
        verify(!powerItem("powerQuestion").visible);
        verify(powerItem("restartButton").activeFocus);
    }

    // A tap on Power off leaves the focus where it was, so after Back the
    // next letter typed goes into the password field.
    function test_backGivesThePasswordFieldItsFocusBack() {
        mouseClick(tiles.itemAtIndex(2));
        const field = findChild(passwordRow, "passwordField");
        mouseClick(powerItem("powerOffButton"));
        verify(powerItem("powerBackButton").activeFocus);
        mouseClick(powerItem("powerBackButton"));
        verify(field.activeFocus);
        keyClick(Qt.Key_S);
        compare(field.text, "s");
        compare(sddm.powerOffs, 0);
    }

    function test_confirmingPowersOffOnce() {
        mouseClick(powerItem("powerOffButton"));
        mouseClick(powerItem("powerConfirmButton"));
        compare(sddm.powerOffs, 1);
        compare(sddm.reboots, 0);
        verify(!powerItem("powerQuestion").visible);
    }

    function test_confirmingRestartsOnce() {
        powerItem("restartButton").forceActiveFocus();
        keyClick(Qt.Key_Return);
        keyClick(Qt.Key_Tab);
        verify(powerItem("powerConfirmButton").activeFocus);
        keyClick(Qt.Key_Return);
        compare(sddm.reboots, 1);
        compare(sddm.powerOffs, 0);
        compare(logins.count, 0);
    }

    function test_backDoesNothing() {
        mouseClick(powerItem("powerOffButton"));
        mouseClick(powerItem("powerBackButton"));
        compare(sddm.powerOffs, 0);
        verify(!powerItem("powerQuestion").visible);
        verify(powerItem("powerButtons").visible);
    }

    function test_escapeDoesNothing() {
        mouseClick(powerItem("restartButton"));
        keyClick(Qt.Key_Escape);
        compare(sddm.reboots, 0);
        verify(!powerItem("powerQuestion").visible);
        verify(tiles.activeFocus);
    }

    // Escape on the confirm button cancels too.
    function test_escapeFromTheActionButtonDoesNothing() {
        mouseClick(powerItem("powerOffButton"));
        powerItem("powerConfirmButton").forceActiveFocus();
        keyClick(Qt.Key_Escape);
        compare(sddm.powerOffs, 0);
        verify(!powerItem("powerQuestion").visible);
    }

    // The question closes once the focus goes elsewhere, so it never waits
    // beside the tiles. Its action then calls nothing.
    function test_tabOutOfTheQuestionClosesIt() {
        powerItem("powerOffButton").forceActiveFocus();
        keyClick(Qt.Key_Return);
        keyClick(Qt.Key_Tab);
        verify(powerItem("powerConfirmButton").activeFocus);
        verify(powerItem("powerQuestion").visible);
        keyClick(Qt.Key_Tab);
        verify(tiles.activeFocus);
        verify(!powerItem("powerQuestion").visible);
        verify(powerItem("powerButtons").visible);
        powerItem("powerConfirmButton").Accessible.pressAction();
        powerItem("restartButton").forceActiveFocus();
        keyClick(Qt.Key_Return);
        keyClick(Qt.Key_Backtab);
        verify(tiles.activeFocus);
        verify(!powerItem("powerQuestion").visible);
        compare(sddm.powerOffs, 0);
        compare(sddm.reboots, 0);
    }

    // A tap on a tile closes the question, and the tile does what it
    // always does.
    function test_aTapOnATileClosesTheQuestion() {
        mouseClick(powerItem("powerOffButton"));
        mouseClick(tiles.itemAtIndex(2));
        verify(!powerItem("powerQuestion").visible);
        verify(passwordRow.visible);
        verify(findChild(passwordRow, "passwordField").activeFocus);
        keyClick(Qt.Key_Escape);
        waitForRendering(screen);
        mouseClick(powerItem("restartButton"));
        mouseClick(tiles.itemAtIndex(0));
        verify(!powerItem("powerQuestion").visible);
        compare(logins.count, 1);
        compare(sddm.lastUser, "ada");
        powerItem("powerConfirmButton").Accessible.pressAction();
        compare(sddm.reboots, 0);
        compare(sddm.powerOffs, 0);
    }

    // Log in takes no focus when tapped, so the start of a login closes
    // the question itself.
    function test_aLoginClosesTheQuestion() {
        mouseClick(tiles.itemAtIndex(2));
        keyClick(Qt.Key_X);
        // The column lays itself out again before a frame; until then a
        // tap at Log in would land where it was.
        waitForRendering(screen);
        mouseClick(powerItem("powerOffButton"));
        verify(powerItem("powerQuestion").visible);
        mouseClick(findChild(passwordRow, "logInButton"));
        compare(logins.count, 1);
        verify(screen.busy);
        verify(!powerItem("powerQuestion").visible);
        sddm.fail();
        verify(message.text.indexOf("did not work") >= 0);
        verify(!powerItem("powerQuestion").visible);
        compare(sddm.powerOffs, 0);
    }

    // A screen reader's press does not check `enabled`, so the buttons and
    // tiles check it themselves.
    function test_aScreenReaderPressDoesWhatAClickWould() {
        mouseClick(tiles.itemAtIndex(2));
        tiles.itemAtIndex(0).Accessible.pressAction();
        compare(logins.count, 0);
        keyClick(Qt.Key_X);
        keyClick(Qt.Key_Return);
        verify(screen.busy);
        powerItem("powerOffButton").Accessible.pressAction();
        verify(!powerItem("powerQuestion").visible);
        powerItem("powerConfirmButton").Accessible.pressAction();
        findChild(passwordRow, "logInButton").Accessible.pressAction();
        compare(sddm.powerOffs, 0);
        compare(sddm.reboots, 0);
        compare(logins.count, 1);
    }

    // After the yes the screen says so and has nothing left to press: a
    // screen that stays the same reads as a press that did nothing (#155).
    function test_afterTheYesNothingIsLeftToPress_data() {
        return [
            {
                tag: "restart",
                button: "restartButton",
                words: "Restarting.",
                restart: true
            },
            {
                tag: "powerOff",
                button: "powerOffButton",
                words: "Powering off.",
                restart: false
            }
        ];
    }

    function test_afterTheYesNothingIsLeftToPress(data) {
        const button = powerItem(data.button);
        const buttonAt = button.mapToItem(screen, button.width / 2, button.height / 2);
        const tile = tiles.itemAtIndex(0);
        const tileAt = tile.mapToItem(screen, tile.width / 2, tile.height / 2);
        mouseClick(button);
        const action = powerItem("powerConfirmButton");
        const actionAt = action.mapToItem(screen, action.width / 2, action.height / 2);
        mouseClick(action);
        compare(sddm.reboots, data.restart ? 1 : 0);
        compare(sddm.powerOffs, data.restart ? 0 : 1);
        const going = powerItem("powerGoing");
        verify(going.visible);
        compare(going.text, data.words);
        compare(going.Accessible.name, data.words);
        verify(going.font.pixelSize >= Tokens.minChild);
        verify(going.activeFocus);
        verify(!tiles.visible);
        verify(!powerItem("powerButtons").visible);
        verify(!powerItem("powerQuestion").visible);
        for (const key of [Qt.Key_Return, Qt.Key_Space, Qt.Key_Escape, Qt.Key_Tab])
            keyClick(key);
        mouseClick(screen, buttonAt.x, buttonAt.y);
        mouseClick(screen, actionAt.x, actionAt.y);
        mouseClick(screen, tileAt.x, tileAt.y);
        // Nor does a screen reader's press on a hidden button.
        button.Accessible.pressAction();
        action.Accessible.pressAction();
        verify(!powerItem("powerQuestion").visible);
        compare(sddm.reboots + sddm.powerOffs, 1);
        compare(logins.count, 0);
        verify(going.visible);
        verify(going.activeFocus);
    }

    // SDDM sends no answer. If the screen is still here when the wait runs
    // out, the computer did not go: the tiles come back, with what to do
    // next. A password typed before the yes is gone.
    function test_whenTheComputerDoesNotGoTheTilesComeBack_data() {
        return [
            {
                tag: "restart",
                button: "restartButton",
                words: "Restart did not finish. Try again, or ask a grown-up."
            },
            {
                tag: "powerOff",
                button: "powerOffButton",
                words: "Power off did not finish. Try again, or ask a grown-up."
            }
        ];
    }

    function test_whenTheComputerDoesNotGoTheTilesComeBack(data) {
        power.waitMilliseconds = 50;
        mouseClick(tiles.itemAtIndex(2));
        keyClick(Qt.Key_X);
        mouseClick(powerItem(data.button));
        mouseClick(powerItem("powerConfirmButton"));
        verify(!tiles.visible);
        tryVerify(() => tiles.visible);
        verify(!powerItem("powerGoing").visible);
        compare(message.text, data.words);
        compare(message.Accessible.name, data.words);
        verify(!passwordRow.visible);
        compare(findChild(passwordRow, "passwordField").text, "");
        compare(screen.accountLock.loginName, "");
        verify(tiles.activeFocus);
        verify(powerItem("powerButtons").visible);
        // It can be tried again.
        mouseClick(powerItem(data.button));
        mouseClick(powerItem("powerConfirmButton"));
        compare(sddm.reboots + sddm.powerOffs, 2);
    }

    // By the time SDDM is called the screen has nothing left to press, so
    // this holds even if the call one day takes a while.
    function test_sddmIsCalledWithNothingLeftToPress() {
        let seen = null;
        const look = () => {
            seen = {
                question: findChild(power, "powerQuestion").visible,
                buttons: findChild(power, "powerButtons").visible,
                tiles: tiles.visible,
                going: findChild(power, "powerGoing").visible
            };
        };
        sddm.poweredOff.connect(look);
        try {
            mouseClick(powerItem("powerOffButton"));
            mouseClick(powerItem("powerConfirmButton"));
        } finally {
            sddm.poweredOff.disconnect(look);
        }
        verify(seen !== null);
        verify(!seen.question);
        verify(!seen.buttons);
        verify(!seen.tiles);
        verify(seen.going);
    }

    // A held key repeats. Only the first press counts, so a held Enter or
    // Space asks once and stays on Back, rather than swapping the question
    // and the buttons many times a second.
    function test_aHeldKeyAsksOnce_data() {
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

    function test_aHeldKeyAsksOnce(data) {
        powerItem("powerOffButton").forceActiveFocus();
        keyPress(data.key);
        for (let i = 0; i < 5; ++i) {
            verify(powerItem("powerQuestion").visible, "repeat " + i);
            verify(powerItem("powerBackButton").activeFocus, "repeat " + i);
            heldKey.repeat(host, data.key);
        }
        keyRelease(data.key);
        verify(powerItem("powerQuestion").visible);
        verify(powerItem("powerBackButton").activeFocus);
        compare(sddm.powerOffs, 0);
    }

    // Back gives the focus back to the tile that had it, and a key held on
    // Back does not go on to log that child in.
    function test_aKeyHeldOnBackLogsNoOneIn() {
        mouseClick(powerItem("powerOffButton"));
        keyPress(Qt.Key_Return);
        verify(!powerItem("powerQuestion").visible);
        verify(tiles.activeFocus);
        for (let i = 0; i < 5; ++i)
            heldKey.repeat(host, Qt.Key_Return);
        keyRelease(Qt.Key_Return);
        compare(logins.count, 0);
        verify(powerItem("powerButtons").visible);
    }

    // Back gives the focus back to the password field too, and a key held on
    // Back does not go on to send the password, add to it or close the row.
    // The same key pressed afresh does what it always does.
    function test_aKeyHeldOnBackLeavesThePasswordAlone_data() {
        return [
            {
                tag: "return",
                key: Qt.Key_Return,
                types: "",
                then: "logs in"
            },
            {
                tag: "enter",
                key: Qt.Key_Enter,
                types: "",
                then: "logs in"
            },
            {
                tag: "space",
                key: Qt.Key_Space,
                types: " ",
                then: "types"
            },
            {
                tag: "escape",
                key: Qt.Key_Escape,
                types: "",
                then: "closes"
            }
        ];
    }

    function test_aKeyHeldOnBackLeavesThePasswordAlone(data) {
        mouseClick(tiles.itemAtIndex(2));
        const field = findChild(passwordRow, "passwordField");
        keyClick(Qt.Key_X);
        // Pressed in the field before: that press is over, and does not
        // make the key held on Back the field's own.
        keyClick(Qt.Key_Space);
        mouseClick(powerItem("powerOffButton"));
        verify(powerItem("powerBackButton").activeFocus);
        keyPress(data.key);
        verify(!powerItem("powerQuestion").visible);
        verify(field.activeFocus);
        for (let i = 0; i < 5; ++i)
            heldKey.repeat(host, data.key, data.types);
        keyClick(Qt.Key_Shift);
        heldKey.repeat(host, data.key, data.types);
        keyRelease(data.key);
        compare(logins.count, 0);
        verify(passwordRow.visible);
        verify(field.activeFocus);
        compare(field.text, "x ");
        keyClick(data.key);
        compare(logins.count, data.then === "logs in" ? 1 : 0);
        compare(passwordRow.visible, data.then !== "closes");
        compare(field.text, data.then === "types" ? "x  " : data.then === "closes" ? "" : "x ");
    }

    // A Space held on a tile opens the password row, and types nothing into
    // it: a space nobody meant would make the password wrong.
    function test_aKeyHeldOnATileTypesNothing() {
        tiles.currentIndex = 2;
        keyPress(Qt.Key_Space);
        const field = findChild(passwordRow, "passwordField");
        verify(field.activeFocus);
        for (let i = 0; i < 5; ++i)
            heldKey.repeat(host, Qt.Key_Space, " ");
        keyRelease(Qt.Key_Space);
        compare(field.text, "");
    }

    // A key pressed in the field repeats there, as in any other: a held
    // Backspace empties it, and a touch of Shift does not stop it.
    function test_aKeyHeldInTheFieldRepeats() {
        mouseClick(tiles.itemAtIndex(2));
        const field = findChild(passwordRow, "passwordField");
        keyPress(Qt.Key_S);
        heldKey.repeat(host, Qt.Key_S, "s");
        heldKey.repeat(host, Qt.Key_S, "s");
        keyRelease(Qt.Key_S);
        compare(field.text, "sss");
        keyPress(Qt.Key_Backspace);
        heldKey.repeat(host, Qt.Key_Backspace);
        keyClick(Qt.Key_Shift);
        heldKey.repeat(host, Qt.Key_Backspace);
        keyRelease(Qt.Key_Backspace);
        compare(field.text, "");
    }

    // A held Tab goes on past the password field, and a held Shift+Tab back
    // past it.
    function test_aHeldTabGoesPastThePasswordField() {
        mouseClick(tiles.itemAtIndex(2));
        powerItem("powerOffButton").forceActiveFocus();
        keyPress(Qt.Key_Tab);
        verify(findChild(passwordRow, "passwordField").activeFocus);
        heldKey.repeat(host, Qt.Key_Tab, "\t");
        verify(findChild(passwordRow, "backButton").activeFocus);
        keyRelease(Qt.Key_Tab);
        keyPress(Qt.Key_Backtab);
        verify(findChild(passwordRow, "passwordField").activeFocus);
        heldKey.repeat(host, Qt.Key_Backtab, "\t");
        verify(powerItem("powerOffButton").activeFocus);
        keyRelease(Qt.Key_Backtab);
    }

    // A held Enter on the action button acts once.
    function test_aHeldKeyActsOnce() {
        mouseClick(powerItem("powerOffButton"));
        powerItem("powerConfirmButton").forceActiveFocus();
        keyPress(Qt.Key_Return);
        for (let i = 0; i < 5; ++i)
            heldKey.repeat(host, Qt.Key_Return);
        keyRelease(Qt.Key_Return);
        compare(sddm.powerOffs, 1);
    }

    // A double tap on a button asks; the second tap lands on bare ground.
    function test_aDoubleTapOnlyAsks() {
        const button = powerItem("powerOffButton");
        mouseDoubleClickSequence(button);
        compare(sddm.powerOffs, 0);
        verify(powerItem("powerQuestion").visible);
        const restart = powerItem("restartButton");
        mouseClick(powerItem("powerBackButton"));
        mouseDoubleClickSequence(restart);
        compare(sddm.reboots, 0);
        verify(powerItem("powerQuestion").visible);
    }

    // A double tap on the action button acts once.
    function test_aDoubleTapOnTheActionActsOnce() {
        mouseClick(powerItem("restartButton"));
        mouseDoubleClickSequence(powerItem("powerConfirmButton"));
        compare(sddm.reboots, 1);
    }

    // While SDDM answers a login, nothing here can cut it short.
    function test_powerButtonsAreOffWhileLoggingIn() {
        mouseClick(tiles.itemAtIndex(2));
        keyClick(Qt.Key_X);
        keyClick(Qt.Key_Return);
        verify(screen.busy);
        verify(!powerItem("powerOffButton").enabled);
        verify(!powerItem("restartButton").enabled);
        mouseClick(powerItem("powerOffButton"));
        mouseClick(powerItem("restartButton"));
        verify(!powerItem("powerQuestion").visible);
        compare(sddm.powerOffs, 0);
        compare(sddm.reboots, 0);
        sddm.fail();
        verify(powerItem("powerOffButton").enabled);
    }

    function test_powerButtonsHaveNames() {
        compare(powerItem("restartButton").Accessible.name, "Restart");
        compare(powerItem("restartButton").Accessible.role, Accessible.Button);
        compare(powerItem("powerOffButton").Accessible.name, "Power off");
        mouseClick(powerItem("powerOffButton"));
        compare(powerItem("powerQuestion").Accessible.role, Accessible.Dialog);
        compare(powerItem("powerQuestion").Accessible.name, "Power off the computer?");
        compare(powerItem("powerQuestionText").Accessible.name, "Power off the computer?");
        // Not just "Back", which the password row has too.
        compare(powerItem("powerBackButton").Accessible.name, "Back, do not power off");
        compare(powerItem("powerConfirmButton").Accessible.name, "Power off");
        verify(powerItem("powerQuestionText").font.pixelSize >= Tokens.minChild);
        keyClick(Qt.Key_Escape);
        mouseClick(powerItem("restartButton"));
        compare(powerItem("powerBackButton").Accessible.name, "Back, do not restart");
    }

    // Tab goes from the tiles to Restart, Power off, and round again.
    function test_tabReachesThePowerButtons() {
        verify(tiles.activeFocus);
        keyClick(Qt.Key_Tab);
        verify(powerItem("restartButton").activeFocus);
        keyClick(Qt.Key_Tab);
        verify(powerItem("powerOffButton").activeFocus);
        keyClick(Qt.Key_Tab);
        verify(tiles.activeFocus);
        keyClick(Qt.Key_Backtab);
        verify(powerItem("powerOffButton").activeFocus);
    }

    // With the password row open, Tab goes round the field, its two
    // buttons, Restart and Power off.
    function test_tabGoesRoundThePasswordRow() {
        mouseClick(tiles.itemAtIndex(2));
        const field = findChild(passwordRow, "passwordField");
        verify(field.activeFocus);
        for (const item of [findChild(passwordRow, "backButton"), findChild(passwordRow, "logInButton"), powerItem("restartButton"), powerItem("powerOffButton"), field]) {
            keyClick(Qt.Key_Tab);
            verify(item.activeFocus, item.objectName);
        }
        keyClick(Qt.Key_Backtab);
        verify(powerItem("powerOffButton").activeFocus);
    }

    // An empty list has nothing to show the focus on, so Tab passes it by.
    // The focus moves first: Qt keeps the item that has it in the Tab order.
    function test_anEmptyListIsNotInTheTabOrder() {
        powerItem("restartButton").forceActiveFocus();
        screen.family = createTemporaryObject(emptyFamily, testCase);
        compare(tiles.count, 0);
        keyClick(Qt.Key_Tab);
        verify(powerItem("powerOffButton").activeFocus);
        keyClick(Qt.Key_Tab);
        verify(powerItem("restartButton").activeFocus);
    }

    function test_powerRingsAreTheOnesForInk() {
        const button = powerItem("powerOffButton");
        button.forceActiveFocus();
        verify(button.border.width > 0);
        compare(button.border.color, Tokens.focusOnInk);
        keyClick(Qt.Key_Return);
        const back = powerItem("powerBackButton");
        verify(back.border.width > 0);
        compare(back.border.color, Tokens.focusOnInk);
    }

    // After the yes the tiles are hidden, and turned off too: a screen
    // reader can press a hidden tile, and a child at level 1 or 2 needs no
    // password, so the press would start a login behind "Powering off.".
    function test_afterTheYesAScreenReaderCannotPressAHiddenTile() {
        mouseClick(powerItem("powerOffButton"));
        mouseClick(powerItem("powerConfirmButton"));
        verify(!tiles.visible);
        tiles.itemAtIndex(0).Accessible.pressAction();
        compare(logins.count, 0, "a login started behind Powering off.");
    }

    // The password row's Back is hidden after the yes too. Pressed by a
    // screen reader, it must not hand the focus to a hidden tile that the
    // next Enter would log in.
    function test_afterTheYesTheHiddenBackLeavesNothingToLogIn() {
        mouseClick(powerItem("powerOffButton"));
        mouseClick(powerItem("powerConfirmButton"));
        findChild(passwordRow, "backButton").Accessible.pressAction();
        keyClick(Qt.Key_Return);
        compare(logins.count, 0, "a login started behind Powering off.");
    }
}

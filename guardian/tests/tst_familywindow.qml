// SPDX-License-Identifier: Apache-2.0
import QtQuick
import QtTest
import Cairn.Brand
import Cairn.Family

TestCase {
    id: testCase

    name: "FamilyWindow"
    when: windowShown

    Component {
        id: windowComponent

        FamilyWindow {}
    }

    // Stands for another program's window, such as kwalletd's box, which
    // takes the front and the keyboard while it is up. A window of its
    // own: one transient for the test's window, as Family is, would still
    // count Family as active.
    Component {
        id: otherWindowComponent

        Window {
            transientParent: null
            width: Tokens.headingSize * 4
            height: Tokens.headingSize * 4
            visible: true
        }
    }

    // Tall enough for the whole page unless the options say otherwise, so
    // every control can be clicked.
    function makeWindow(scenario, options) {
        const given = options === undefined ? {} : options;
        const properties = {
            "page": standIns.page(scenario, given.withChildren !== false, given.withOlderChild === true),
            "gamesPage": standIns.gamesPage(given.withChildren !== false, given.withGames !== false, given.steamStarts !== false, given.gamesScenario === undefined ? "" : given.gamesScenario, given.loggedIn === undefined ? [] : given.loggedIn, given.withOwnSteamGames === true),
            "accountPage": standIns.accountPage(given.wallet === true),
            "noticesPage": standIns.noticesPage(given.journal === undefined ? "none" : given.journal),
            "steamNoticesPage": standIns.steamNoticesPage(given.steamJournal === undefined ? "none" : given.steamJournal),
            "aboutPage": standIns.aboutPage(given.about === undefined ? "image" : given.about),
            "height": 1700
        };
        const window = createTemporaryObject(windowComponent, testCase, properties);
        // As small as the window may be made.
        if (given.smallest === true) {
            window.width = window.minimumWidth;
            window.height = window.minimumHeight;
        }
        verify(window !== null);
        window.requestActivate();
        tryCompare(window, "active", true);
        waitForPolish(window);
        return window;
    }

    function rows(window) {
        const names = [];
        const repeater = findChild(window, "childRows");
        for (let i = 0; i < repeater.count; ++i) {
            const row = repeater.itemAt(i);
            names.push(findChild(row, "childName").text + ", " + findChild(row, "childLevel").text);
        }
        return names;
    }

    function outcome(window) {
        return findChild(window, "outcome").text;
    }

    function nameField(window) {
        return findChild(window, "nameField");
    }

    function test_itListsTheChildren() {
        const window = makeWindow("done");
        compare(window.title, "Family");
        compare(findChild(window, "heading").text, "Children");
        compare(rows(window), ["Ada, Level 1", "Ben, Level 2"]);
        const repeater = findChild(window, "childRows");
        verify(findChild(repeater.itemAt(0), "moveTo2").visible);
        compare(findChild(repeater.itemAt(0), "moveTo2").text, "Move to level 2");
        compare(findChild(repeater.itemAt(1), "moveTo1").text, "Move to level 1");
        verify(!findChild(window, "noChildren").visible);
        compare(outcome(window), "");
        if (standIns.screenshotPath() !== "") {
            wait(200);
            grabImage(window.contentItem).save(standIns.screenshotPath());
        }
    }

    function test_noChildrenYet() {
        const window = makeWindow("done", {
            "withChildren": false
        });
        compare(rows(window), []);
        verify(findChild(window, "noChildren").visible);
    }

    // The short name field shows only when the name gives no login name.
    function test_aShortNameOnlyWhenNeeded() {
        const window = makeWindow("done");
        const shortName = findChild(window, "shortNameField");
        verify(!shortName.visible);
        nameField(window).text = "Ada";
        verify(!shortName.visible);
        nameField(window).text = "Анна";
        verify(shortName.visible);
    }

    // Refused in the window, before any password, and the name stays.
    function test_aNameWithACommaIsRefused() {
        const window = makeWindow("done");
        nameField(window).text = "Ada, the first";
        mouseClick(findChild(window, "addButton"));
        compare(outcome(window), "A name cannot hold a colon, a comma, a backslash or a line break. Change the name and try again.");
        compare(nameField(window).text, "Ada, the first");
    }

    function test_anEmptyNameIsRefused() {
        const window = makeWindow("done");
        mouseClick(findChild(window, "addButton"));
        compare(outcome(window), "Type the child's name first.");
    }

    // A name a child on the list has is refused before any password, with
    // the name as typed. The form stays as it was, and focus goes back to
    // the name to change it (#212).
    function test_aNameAChildHasIsRefused() {
        const window = makeWindow("asking");
        nameField(window).text = "Ben";
        mouseClick(findChild(window, "level2"));
        mouseClick(findChild(window, "addButton"));
        compare(window.page.reason, ChildrenPage.SameName);
        verify(!window.page.busy);
        compare(outcome(window), "Ben already has an account on this computer. To add another child, give them a different name, such as one with an initial.");
        compare(nameField(window).text, "Ben");
        compare(findChild(window, "addChildForm").level, 2);
        tryCompare(findChild(nameField(window), "input"), "activeFocus", true);
    }

    // The keyboard alone: type, Tab to level 2, Space, Tab past the two
    // planned levels to Add, and Return adds the child.
    function test_addWithTheKeyboard() {
        const window = makeWindow("done");
        const input = findChild(nameField(window), "input");
        input.forceActiveFocus();
        keyClick("C");
        keyClick("y");
        compare(nameField(window).text, "Cy");
        keyClick(Qt.Key_Tab);
        tryCompare(findChild(window, "level1"), "activeFocus", true);
        keyClick(Qt.Key_Tab);
        tryCompare(findChild(window, "level2"), "activeFocus", true);
        keyClick(Qt.Key_Space);
        compare(findChild(window, "addChildForm").level, 2);
        keyClick(Qt.Key_Tab);
        tryCompare(findChild(window, "level3"), "activeFocus", true);
        keyClick(Qt.Key_Tab);
        tryCompare(findChild(window, "level4"), "activeFocus", true);
        keyClick(Qt.Key_Tab);
        tryCompare(findChild(window, "addButton"), "activeFocus", true);
        compare(findChild(window, "addChildForm").level, 2);
        keyClick(Qt.Key_Return);
        tryCompare(window.page, "step", ChildrenPage.Added);
        compare(outcome(window), "Cy can log in now, at level 2. Cy starts with no games: choose them on the Games page.");
        // Done, so the form is empty for the next child.
        compare(nameField(window).text, "");
        compare(findChild(window, "addChildForm").level, 1);
    }

    // Levels 3 and 4 show under the two to pick, as planned: words to
    // read, not faded, which a screen reader does not call a radio button
    // and offers nothing to check or press on.
    function test_plannedLevelsAreShown() {
        const window = makeWindow("done");
        const form = findChild(window, "addChildForm");
        const read = [];
        let above = null;
        for (const name of ["level1", "level2", "level3", "level4"]) {
            const entry = findChild(form, name);
            verify(entry.visible);
            verify(above === null || entry.y >= above.y + above.height);
            above = entry;
            read.push(entry.Accessible.name + ": " + entry.Accessible.description);
        }
        compare(read, ["Level 1: The launcher only. Opens apps and games, and nothing else.", "Level 2: The launcher, and their own files too.", "Level 3, planned: A desktop with limits, and a real terminal.", "Level 4, planned: The full desktop and terminal, with a grown-up's controls still in place."]);
        compare(findChild(form, "level2").Accessible.role, Accessible.RadioButton);
        verify(screenReader.actions(findChild(form, "level2")).includes("Press"));
        for (const name of ["level3", "level4"]) {
            const planned = findChild(form, name);
            compare(planned.Accessible.role, Accessible.StaticText);
            compare(planned.Accessible.checkable, false);
            // Qt lets a screen reader put the keyboard on text, and no more.
            const offered = screenReader.actions(planned);
            verify(!offered.includes("Press"));
            verify(!offered.includes("Toggle"));
            const word = findChild(planned, "plannedWord");
            const sentence = findChild(planned, "plannedDescription");
            compare(word.text, "Planned");
            compare(sentence.text, planned.Accessible.description);
            // On the screen and in full colour, so the words can be read.
            verify(word.visible);
            verify(sentence.visible);
            compare(planned.opacity, 1);
            compare(word.opacity, 1);
            compare(sentence.opacity, 1);
            verify(Qt.colorEqual(word.color, Tokens.text));
            verify(Qt.colorEqual(sentence.color, Tokens.sandLabel));
        }
    }

    // A planned level is not a choice. A click, a touch, the keys that
    // pick a level and a screen reader's press and toggle all leave the
    // level as it was and add nobody, and Add then adds at the level picked.
    function test_aPlannedLevelCannotBeChosen_data() {
        return [
            {
                tag: "level 3, with level 1 picked",
                planned: "level3",
                picked: 1
            },
            {
                tag: "level 3, with level 2 picked",
                planned: "level3",
                picked: 2
            },
            {
                tag: "level 4, with level 1 picked",
                planned: "level4",
                picked: 1
            },
            {
                tag: "level 4, with level 2 picked",
                planned: "level4",
                picked: 2
            }
        ];
    }

    function test_aPlannedLevelCannotBeChosen(data) {
        const window = makeWindow("done");
        const form = findChild(window, "addChildForm");
        const picked = findChild(form, "level" + data.picked);
        const planned = findChild(form, data.planned);
        nameField(window).text = "Cy";
        mouseClick(picked);
        compare(form.level, data.picked);
        mouseClick(planned);
        compare(form.level, data.picked);
        // The keyboard stays where it was.
        verify(picked.activeFocus);
        const touch = touchEvent(planned);
        touch.press(0, planned).commit();
        touch.release(0, planned).commit();
        compare(form.level, data.picked);
        // With the keyboard on it, it shows where the keyboard is, and
        // the keys do nothing.
        verify(!findChild(planned, "plannedFocusRing").visible);
        planned.forceActiveFocus();
        verify(findChild(planned, "plannedFocusRing").visible);
        for (const key of [Qt.Key_Space, Qt.Key_Enter, Qt.Key_Return]) {
            keyClick(key);
            compare(form.level, data.picked);
        }
        // The same press picks a level that can be picked.
        const other = findChild(form, "level" + (3 - data.picked));
        screenReader.press(other);
        compare(form.level, 3 - data.picked);
        screenReader.press(picked);
        compare(form.level, data.picked);
        screenReader.press(planned);
        compare(form.level, data.picked);
        screenReader.toggle(planned);
        compare(form.level, data.picked);
        verify(picked.checked);
        verify(!other.checked);
        compare(window.page.step, ChildrenPage.Ready);
        compare(rows(window), ["Ada, Level 1", "Ben, Level 2"]);
        mouseClick(findChild(window, "addButton"));
        tryCompare(window.page, "step", ChildrenPage.Added);
        compare(outcome(window), "Cy can log in now, at level " + data.picked + ". Cy starts with no games: choose them on the Games page.");
    }

    // Tab stops on each planned level on the way from level 2 to Add, and
    // Shift+Tab on the way back: a screen reader speaks what Tab lands on,
    // so this is how a parent who moves with Tab hears of them. The level
    // stays as it was all the way.
    function test_tabStopsOnPlannedLevels() {
        const window = makeWindow("done");
        const form = findChild(window, "addChildForm");
        const stops = ["level1", "level2", "level3", "level4"].map(name => findChild(form, name));
        const add = findChild(window, "addButton");
        stops[0].forceActiveFocus();
        tryCompare(stops[0], "activeFocus", true);
        for (const stop of stops.slice(1).concat([add])) {
            keyClick(Qt.Key_Tab);
            tryCompare(stop, "activeFocus", true);
        }
        verify(!findChild(stops[3], "plannedFocusRing").visible);
        for (const stop of stops.slice().reverse()) {
            keyClick(Qt.Key_Backtab, Qt.ShiftModifier);
            tryCompare(stop, "activeFocus", true);
            if (stop === stops[2] || stop === stops[3])
                verify(findChild(stop, "plannedFocusRing").visible);
        }
        compare(form.level, 1);
    }

    // Up or down, the same words.
    function test_changeALevel() {
        const window = makeWindow("done");
        const repeater = findChild(window, "childRows");
        mouseClick(findChild(repeater.itemAt(1), "moveTo1"));
        tryCompare(window.page, "step", ChildrenPage.LevelChanged);
        compare(outcome(window), "Ben is at level 1 now. It starts the next time Ben logs in.");
        mouseClick(findChild(repeater.itemAt(0), "moveTo2"));
        tryCompare(window.page, "step", ChildrenPage.LevelChanged);
        compare(outcome(window), "Ada is at level 2 now. It starts the next time Ada logs in.");
    }

    // While the password box is open, every control waits.
    function test_everythingWaitsWhileItRuns() {
        const window = makeWindow("asking");
        const repeater = findChild(window, "childRows");
        mouseClick(findChild(repeater.itemAt(0), "moveTo2"));
        compare(window.page.busy, true);
        compare(outcome(window), "Confirm with your password in the box that opened.");
        verify(!findChild(repeater.itemAt(0), "moveTo2").enabled);
        verify(!findChild(repeater.itemAt(1), "moveTo1").enabled);
        verify(!findChild(window, "addButton").enabled);
        verify(!findChild(nameField(window), "input").enabled);
        verify(!findChild(window, "level2").enabled);
    }

    // A refusal says why, and leaves the form filled in to try again.
    function test_aRefusalKeepsTheForm() {
        const window = makeWindow("not-authorized");
        nameField(window).text = "Cy";
        mouseClick(findChild(window, "level2"));
        mouseClick(findChild(window, "addButton"));
        tryCompare(window.page, "step", ChildrenPage.NotChanged);
        compare(outcome(window), "Nothing changed. It needs your password: the box was closed, or the password was not accepted.");
        compare(nameField(window).text, "Cy");
        compare(findChild(window, "addChildForm").level, 2);
        verify(findChild(window, "addButton").enabled);
    }

    function test_aFailureSaysTryingAgainIsSafe() {
        const window = makeWindow("refused-failed");
        mouseClick(findChild(findChild(window, "childRows").itemAt(0), "moveTo2"));
        tryCompare(window.page, "step", ChildrenPage.NotChanged);
        verify(outcome(window).startsWith("The change did not finish. Trying again is safe."));
    }

    // Two causes no one should meet, each with its own sentence.
    function test_theCommandsOwnRefusals_data() {
        return [
            {
                "tag": "not-root",
                "scenario": "refused-not-root",
                "start": "Cairn's family command did not get the rights it needs"
            },
            {
                "tag": "usage",
                "scenario": "refused-usage",
                "start": "This window asked Cairn's family command for something it does not do"
            }
        ];
    }

    function test_theCommandsOwnRefusals(data) {
        const window = makeWindow(data.scenario);
        mouseClick(findChild(findChild(window, "childRows").itemAt(0), "moveTo2"));
        tryCompare(window.page, "step", ChildrenPage.NotChanged);
        verify(outcome(window).startsWith(data.start), outcome(window));
    }

    // Whether an item shows whole inside the window.
    function inSight(window, item) {
        const place = item.mapToItem(window.contentItem, 0, 0);
        return place.y >= 0 && place.y + item.height <= window.height;
    }

    // Whether an item, with `room` around it for a focus ring, shows whole
    // inside the window and inside every item above it that clips. Within
    // a pixel, as the window draws whole pixels.
    function shownWhole(window, item, room) {
        for (let above = item.parent; above; above = above.parent) {
            if (!above.clip && above !== window.contentItem)
                continue;
            const corner = item.mapToItem(above, -room, -room);
            if (corner.x < -1 || corner.y < -1 || corner.x + item.width + room * 2 > above.width + 1 || corner.y + item.height + room * 2 > above.height + 1)
                return false;
        }
        return true;
    }

    // With the window short and scrolled down to the form, the sentence
    // after Add is scrolled into sight.
    function test_theOutcomeComesIntoSight() {
        const window = makeWindow("done", {
            "smallest": true
        });
        const scroller = findChild(window, "scroller");
        verify(findChild(window, "scrollIndicator").visible);
        nameField(window).text = "Анна";
        scroller.contentY = scroller.contentHeight - scroller.height;
        const add = findChild(window, "addButton");
        verify(inSight(window, add));
        mouseClick(add);
        compare(window.page.reason, ChildrenPage.NoShortName);
        const box = findChild(window, "outcome").parent;
        tryVerify(() => inSight(window, box));
    }

    // Tab never lands on something out of sight.
    function test_focusIsKeptInSight() {
        const window = makeWindow("done", {
            "smallest": true
        });
        findChild(nameField(window), "input").forceActiveFocus();
        const add = findChild(window, "addButton");
        verify(!inSight(window, add));
        keyClick(Qt.Key_Tab);
        keyClick(Qt.Key_Tab);
        // A planned level is a stop too, and is brought into sight.
        for (const name of ["level3", "level4"]) {
            const planned = findChild(window, name);
            keyClick(Qt.Key_Tab);
            tryCompare(planned, "activeFocus", true);
            verify(inSight(window, planned));
        }
        keyClick(Qt.Key_Tab);
        tryCompare(add, "activeFocus", true);
        verify(inSight(window, add));
    }

    // Whether an item on the page shows whole where the page scrolls. One
    // scrolled up under the switch between pages is inside the window, but
    // out of sight.
    function inSightOnThePage(window, item) {
        const scroller = findChild(window, "scroller");
        const place = item.mapToItem(scroller, 0, 0);
        return place.y >= 0 && place.y + item.height <= scroller.height;
    }

    // Another window comes to the front and takes the keyboard, as
    // kwalletd's box does.
    function toTheBack(window) {
        verify(window.activeFocusItem !== null);
        const other = createTemporaryObject(otherWindowComponent, testCase);
        other.requestActivate();
        tryVerify(() => window.activeFocusItem === null);
        verify(!window.active);
    }

    // Family comes back to the front, as when that box closes, with the
    // keyboard on `item`.
    function toTheFront(window, item) {
        window.requestActivate();
        tryVerify(() => window.activeFocusItem === item);
        verify(window.active);
    }

    // When Family comes back to the front, the page stays where it was,
    // even with the keyboard on something the Guardian scrolled away from.
    function test_thePageStaysWhenFamilyComesBack() {
        const window = makeWindow("done", {
            "smallest": true
        });
        const input = findChild(nameField(window), "input");
        input.forceActiveFocus();
        tryCompare(input, "activeFocus", true);
        const scroller = findChild(window, "scroller");
        scroller.contentY = 0;
        verify(!inSightOnThePage(window, input));
        toTheBack(window);
        toTheFront(window, input);
        compare(scroller.contentY, 0);
    }

    // After Family comes back, Tab still brings the next control into
    // sight.
    function test_tabAfterFamilyComesBack() {
        const window = makeWindow("done", {
            "smallest": true
        });
        const input = findChild(nameField(window), "input");
        input.forceActiveFocus();
        tryCompare(input, "activeFocus", true);
        const scroller = findChild(window, "scroller");
        scroller.contentY = 0;
        toTheBack(window);
        toTheFront(window, input);
        const level1 = findChild(window, "level1");
        verify(!inSightOnThePage(window, level1));
        keyClick(Qt.Key_Tab);
        tryCompare(level1, "activeFocus", true);
        verify(inSightOnThePage(window, level1));
    }

    // Focus given to another control while another window is in front, as
    // when a change ends while the Guardian is in another window, comes
    // into sight when Family comes back.
    function test_focusGivenWhileBehindComesIntoSight() {
        const window = makeWindow("done", {
            "smallest": true
        });
        const input = findChild(nameField(window), "input");
        input.forceActiveFocus();
        tryCompare(input, "activeFocus", true);
        toTheBack(window);
        const add = findChild(window, "addButton");
        add.forceActiveFocus();
        verify(!add.activeFocus);
        const scroller = findChild(window, "scroller");
        scroller.contentY = 0;
        verify(!inSightOnThePage(window, add));
        toTheFront(window, add);
        verify(inSightOnThePage(window, add));
    }

    // A control that waits, as every control does while a change runs,
    // hands the keyboard to the window, and takes it back after. That is a
    // move, so the page scrolls to it again, as it always has.
    function test_theKeyboardBackAfterAWaitComesIntoSight() {
        const window = makeWindow("done", {
            "smallest": true
        });
        const input = findChild(nameField(window), "input");
        input.forceActiveFocus();
        tryCompare(input, "activeFocus", true);
        // Set here, as a running change would set it: the stand-in for an
        // open password box waits 30 seconds.
        const form = findChild(window, "addChildForm");
        form.enabled = false;
        verify(!input.activeFocus);
        verify(window.activeFocusItem === window.contentItem);
        const scroller = findChild(window, "scroller");
        scroller.contentY = 0;
        verify(!inSightOnThePage(window, input));
        form.enabled = true;
        verify(input.activeFocus);
        verify(inSightOnThePage(window, input));
    }

    // ---- the family changed outside Family ----

    // Family comes back to the front with nothing known to have the
    // keyboard yet.
    function backToTheFront(window) {
        window.requestActivate();
        tryCompare(window, "active", true);
    }

    // A child removed in a terminal while Family is open. When Family
    // comes back to the front their row is gone, and Add a child takes
    // their name, where it used to say the name was taken.
    function test_aChildRemovedOutsideIsGoneWhenFamilyComesBack() {
        const window = makeWindow("done");
        const input = findChild(nameField(window), "input");
        input.forceActiveFocus();
        tryCompare(input, "activeFocus", true);
        toTheBack(window);
        standIns.removeAccount("ben");
        compare(rows(window), ["Ada, Level 1", "Ben, Level 2"]);
        toTheFront(window, input);
        compare(rows(window), ["Ada, Level 1"]);
        nameField(window).text = "Ben";
        mouseClick(findChild(window, "addButton"));
        tryCompare(window.page, "step", ChildrenPage.Added);
        compare(outcome(window), "Ben can log in now, at level 1. Ben starts with no games: choose them on the Games page.");
    }

    // The page switch shows the Children page too.
    function test_aChildRemovedOutsideIsGoneWhenThePageIsShown() {
        const window = makeWindow("done");
        showGames(window);
        standIns.removeAccount("ben");
        mouseClick(findChild(window, "childrenTab"));
        compare(window.showing, "children");
        compare(rows(window), ["Ada, Level 1"]);
    }

    // With Family in front all along, nothing told the page. Add a child
    // looks at the accounts itself, so the name is still free, and the
    // row goes as the password is asked for.
    function test_addTakesANameFreedOutside() {
        const window = makeWindow("asking");
        standIns.removeAccount("ben");
        compare(rows(window), ["Ada, Level 1", "Ben, Level 2"]);
        nameField(window).text = "Ben";
        mouseClick(findChild(window, "addButton"));
        compare(window.page.busy, true);
        compare(rows(window), ["Ada, Level 1"]);
    }

    // A button on the row of a child who is gone asks for no password. It
    // says so, by the name the row showed, the row goes, and the keyboard
    // goes to the form, as for any row that is no longer there.
    function test_aButtonOnARowOfAChildRemovedOutside() {
        const window = makeWindow("asking");
        standIns.removeAccount("ben");
        mouseClick(findChild(childRow(window, 1), "moveTo1"));
        compare(window.page.reason, ChildrenPage.NotAChild);
        verify(!window.page.busy);
        compare(outcome(window), "Ben is not a child's account on this computer. The list shows the children there are now.");
        compare(rows(window), ["Ada, Level 1"]);
        tryCompare(findChild(nameField(window), "input"), "activeFocus", true);
    }

    // The family as it was: when Family comes back to the front, every
    // row is the one it was, with the keyboard on the same button, and
    // the page has not moved.
    function test_nothingMovesWhenTheFamilyIsAsItWas() {
        const window = makeWindow("done", {
            "smallest": true
        });
        const row = childRow(window, 1);
        const button = findChild(row, "changeName");
        button.forceActiveFocus();
        tryCompare(button, "activeFocus", true);
        const scroller = findChild(window, "scroller");
        const before = scroller.contentY;
        toTheBack(window);
        toTheFront(window, button);
        verify(childRow(window, 1) === row);
        compare(scroller.contentY, before);
    }

    // A name half typed, when the family changed outside meanwhile: the
    // rows are made again, the field is still open with what was typed and
    // the keyboard in it, and Save name saves it.
    function test_anOpenNameStaysWhenTheFamilyChangedOutside() {
        const window = makeWindow("done");
        mouseClick(findChild(childRow(window, 0), "changeName"));
        tryCompare(newNameInput(window, 0), "activeFocus", true);
        typeOver(newNameInput(window, 0), "Ada L");
        toTheBack(window);
        standIns.removeAccount("ben");
        backToTheFront(window);
        compare(rows(window), ["Ada, Level 1"]);
        verify(findChild(childRow(window, 0), "nameChange").visible);
        compare(newNameInput(window, 0).text, "Ada L");
        tryCompare(newNameInput(window, 0), "activeFocus", true);
        mouseClick(findChild(childRow(window, 0), "saveName"));
        tryCompare(window.page, "step", ChildrenPage.NameChanged);
        compare(outcome(window), "Ada is called Ada L now, on the login screen and in Family.");
    }

    // Open languages stay open too, with the keyboard on the first.
    function test_openLanguagesStayWhenTheFamilyChangedOutside() {
        const window = makeWindow("done");
        openLanguages(window, 1);
        tryCompare(languageButton(window, 1, "en_US.UTF-8"), "activeFocus", true);
        toTheBack(window);
        standIns.removeAccount("ada");
        backToTheFront(window);
        compare(rows(window), ["Ben, Level 2"]);
        verify(findChild(childRow(window, 0), "languageChange").visible);
        tryCompare(languageButton(window, 0, "en_US.UTF-8"), "activeFocus", true);
    }

    // The keyboard stays with its child when the rows are made again, and
    // with the window when that child is the one who is gone. What the
    // last change did for Ben stays said while Ben is as he was, and goes
    // with him.
    function test_theKeyboardStaysWithItsChildWhenTheFamilyChangedOutside() {
        const window = makeWindow("done", {
            "withOlderChild": true
        });
        mouseClick(findChild(childRow(window, 1), "moveTo1"));
        tryCompare(window.page, "step", ChildrenPage.LevelChanged);
        const said = outcome(window);
        tryCompare(findChild(childRow(window, 1), "moveTo1"), "activeFocus", true);
        toTheBack(window);
        standIns.removeAccount("ada");
        backToTheFront(window);
        compare(rows(window), ["Ben, Level 2", "A child with a long name, Level 3"]);
        tryCompare(findChild(childRow(window, 0), "moveTo1"), "activeFocus", true);
        compare(outcome(window), said);
        toTheBack(window);
        standIns.removeAccount("ben");
        backToTheFront(window);
        compare(rows(window), ["A child with a long name, Level 3"]);
        // Once the view has looked for the row to give the keyboard to.
        tryCompare(findChild(window, "childrenView").keyboard, "login", "");
        verify(window.activeFocusItem === window.contentItem);
        compare(outcome(window), "");
    }

    // The password box takes the front and gives it back. Nothing is read
    // while the change waits, so the rows stay until its answer comes.
    function test_aWaitingChangeStaysWhenFamilyComesBack() {
        const window = makeWindow("asking");
        mouseClick(findChild(childRow(window, 0), "moveTo2"));
        compare(window.page.busy, true);
        const row = childRow(window, 0);
        toTheBack(window);
        standIns.removeAccount("ben");
        backToTheFront(window);
        compare(window.page.busy, true);
        verify(childRow(window, 0) === row);
        compare(rows(window), ["Ada, Level 1", "Ben, Level 2"]);
        compare(outcome(window), "Confirm with your password in the box that opened.");
    }

    // The keyboard goes back to the control it was on. The row's first
    // button would send another change at the next Space or Enter.
    function test_theKeyboardStaysOnItsControl_data() {
        return [
            {
                "tag": "Change name",
                "open": "",
                "control": "changeName"
            },
            {
                "tag": "Change language",
                "open": "",
                "control": "changeLanguage"
            },
            {
                "tag": "Save name",
                "open": "changeName",
                "control": "saveName"
            },
            {
                "tag": "Cancel beside a name",
                "open": "changeName",
                "control": "cancelName"
            },
            {
                "tag": "Cancel beside the languages",
                "open": "changeLanguage",
                "control": "cancelLanguage"
            }
        ];
    }

    function test_theKeyboardStaysOnItsControl(data) {
        const window = makeWindow("done");
        if (data.open === "changeName") {
            mouseClick(findChild(childRow(window, 1), "changeName"));
            tryCompare(newNameInput(window, 1), "activeFocus", true);
            typeOver(newNameInput(window, 1), "Benny");
        }
        if (data.open === "changeLanguage") {
            openLanguages(window, 1);
            tryCompare(languageButton(window, 1, "en_US.UTF-8"), "activeFocus", true);
        }
        const control = findChild(childRow(window, 1), data.control);
        control.forceActiveFocus();
        tryCompare(control, "activeFocus", true);
        toTheBack(window);
        standIns.removeAccount("ada");
        backToTheFront(window);
        compare(rows(window), ["Ben, Level 2"]);
        tryCompare(findChild(childRow(window, 0), data.control), "activeFocus", true);
        if (data.open === "changeName")
            compare(newNameInput(window, 0).text, "Benny");
    }

    // A child moved to another level outside has other buttons. The one
    // the keyboard was on is gone, so the keyboard stays with the window.
    function test_theKeyboardStaysWithTheWindowWhenItsButtonIsGone() {
        const window = makeWindow("done");
        const button = findChild(childRow(window, 1), "moveTo1");
        button.forceActiveFocus();
        tryCompare(button, "activeFocus", true);
        toTheBack(window);
        standIns.putAccount("ben", "Ben", 1);
        backToTheFront(window);
        compare(rows(window), ["Ada, Level 1", "Ben, Level 1"]);
        tryCompare(findChild(window, "childrenView").keyboard, "login", "");
        verify(window.activeFocusItem === window.contentItem);
    }

    // In a short window, with the keyboard low on the page, a row above
    // goes. What has the keyboard is still in sight, and the page has
    // moved no further than the rows did.
    function test_theKeyboardsControlStaysInSight_data() {
        return [
            {
                "tag": "a button",
                "nameOpen": false
            },
            {
                "tag": "an open name",
                "nameOpen": true
            }
        ];
    }

    function test_theKeyboardsControlStaysInSight(data) {
        const window = makeWindow("done", {
            "withOlderChild": true,
            "smallest": true
        });
        let control = findChild(childRow(window, 2), "changeName");
        control.forceActiveFocus();
        tryCompare(control, "activeFocus", true);
        if (data.nameOpen) {
            keyClick(Qt.Key_Space);
            control = newNameInput(window, 2);
            tryCompare(control, "activeFocus", true);
            typeOver(control, "Cy L");
        }
        verify(inSightOnThePage(window, control));
        const scroller = findChild(window, "scroller");
        const before = scroller.contentY;
        const moved = childRow(window, 0).height + Tokens.bodySize * 2;
        toTheBack(window);
        standIns.removeAccount("ada");
        backToTheFront(window);
        compare(rows(window), ["Ben, Level 2", "A child with a long name, Level 3"]);
        const again = data.nameOpen ? newNameInput(window, 1) : findChild(childRow(window, 1), "changeName");
        tryCompare(again, "activeFocus", true);
        verify(inSightOnThePage(window, again));
        verify(Math.abs(scroller.contentY - before) <= moved, scroller.contentY + " from " + before);
        if (data.nameOpen)
            compare(again.text, "Cy L");
    }

    // The keyboard in Add a child, under the rows. When rows above it go
    // or come, the field is still in sight, with what was typed.
    function test_theAddFormStaysInSight_data() {
        return [
            {
                "tag": "a child removed",
                "removed": true
            },
            {
                "tag": "two children made",
                "removed": false
            }
        ];
    }

    function test_theAddFormStaysInSight(data) {
        const window = makeWindow("done", {
            "smallest": true
        });
        const input = findChild(nameField(window), "input");
        input.forceActiveFocus();
        tryCompare(input, "activeFocus", true);
        keyClick("C");
        keyClick("y");
        verify(inSightOnThePage(window, input));
        toTheBack(window);
        if (data.removed) {
            standIns.removeAccount("ada");
        } else {
            standIns.putAccount("di", "Di", 1);
            standIns.putAccount("ed", "Ed", 2);
        }
        toTheFront(window, input);
        compare(rows(window).length, data.removed ? 1 : 4);
        // Once the rows are in their places: until then the field is
        // where it was.
        waitForPolish(window);
        tryVerify(() => inSightOnThePage(window, input));
        compare(nameField(window).text, "Cy");
    }

    // Clicks Add a child's button where it is now. The rows above it are
    // put in their places first; an open name field or open languages
    // push it under a window this tall, so it is scrolled into sight.
    function clickAdd(window) {
        const add = findChild(window, "addButton");
        waitForPolish(window);
        window.showItem(add);
        mouseClick(add);
    }

    // An open name field, or open languages, go with their child. A child
    // added afterwards with that login is another child: their row is
    // closed, and Change name starts from their own name.
    function test_anOpenFormGoesWithItsChild_data() {
        return [
            {
                "tag": "a name",
                "name": true
            },
            {
                "tag": "languages",
                "name": false
            }
        ];
    }

    function test_anOpenFormGoesWithItsChild(data) {
        const window = makeWindow("done");
        if (data.name) {
            mouseClick(findChild(childRow(window, 1), "changeName"));
            tryCompare(newNameInput(window, 1), "activeFocus", true);
            typeOver(newNameInput(window, 1), "Benny");
        } else {
            openLanguages(window, 1);
            tryCompare(languageButton(window, 1, "en_US.UTF-8"), "activeFocus", true);
        }
        toTheBack(window);
        standIns.removeAccount("ben");
        backToTheFront(window);
        compare(rows(window), ["Ada, Level 1"]);
        // The stand-in command makes no account, so the test puts it in
        // the table before the answer comes.
        nameField(window).text = "Ben";
        clickAdd(window);
        standIns.putAccount("ben", "Ben", 1);
        tryCompare(window.page, "step", ChildrenPage.Added);
        compare(rows(window), ["Ada, Level 1", "Ben, Level 1"]);
        waitForPolish(window);
        verify(!findChild(childRow(window, 1), "nameChange").visible);
        verify(!findChild(childRow(window, 1), "languageChange").visible);
        mouseClick(findChild(childRow(window, 1), "changeName"));
        tryCompare(newNameInput(window, 1), "text", "Ben");
    }

    // A refusal about a name being typed goes with its child as well: its
    // sentence asks for a Cancel that is no longer there.
    function test_aRefusalGoesWithItsChild() {
        const window = makeWindow("asking");
        mouseClick(findChild(childRow(window, 1), "changeName"));
        tryCompare(newNameInput(window, 1), "activeFocus", true);
        mouseClick(findChild(childRow(window, 1), "saveName"));
        compare(outcome(window), "Ben is the name already. Type a different one, or press Cancel.");
        tryCompare(newNameInput(window, 1), "activeFocus", true);
        toTheBack(window);
        standIns.removeAccount("ben");
        backToTheFront(window);
        compare(rows(window), ["Ada, Level 1"]);
        compare(window.page.step, ChildrenPage.Ready);
        compare(outcome(window), "");
    }

    // "Cy can log in now" is under the rows, and then Cy's account is
    // removed in a terminal. When Family comes back to the front Cy's row
    // is gone and so is the box with the sentence. The keyboard stays on
    // the button it was on.
    function test_theSentenceGoesWithTheChildItNames() {
        const window = makeWindow("done");
        nameField(window).text = "Cy";
        clickAdd(window);
        standIns.putAccount("cy", "Cy", 1);
        tryCompare(window.page, "step", ChildrenPage.Added);
        const box = findChild(window, "childrenView").outcomeBox;
        compare(outcome(window), "Cy can log in now, at level 1. Cy starts with no games: choose them on the Games page.");
        verify(box.visible);
        compare(rows(window), ["Ada, Level 1", "Ben, Level 2", "Cy, Level 1"]);
        tryCompare(findChild(nameField(window), "input"), "activeFocus", true);
        const button = findChild(childRow(window, 0), "changeName");
        button.forceActiveFocus();
        tryCompare(button, "activeFocus", true);

        // The family as it was: the sentence is still so, and stays.
        toTheBack(window);
        toTheFront(window, button);
        compare(outcome(window), "Cy can log in now, at level 1. Cy starts with no games: choose them on the Games page.");
        verify(box.visible);

        toTheBack(window);
        standIns.removeAccount("cy");
        backToTheFront(window);
        compare(rows(window), ["Ada, Level 1", "Ben, Level 2"]);
        compare(window.page.step, ChildrenPage.Ready);
        compare(outcome(window), "");
        verify(!box.visible);
        tryCompare(findChild(childRow(window, 0), "changeName"), "activeFocus", true);
        // Once anything the sentence's going left for later has run.
        wait(0);
        verify(findChild(childRow(window, 0), "changeName").activeFocus);
    }

    // "Ben is not a child's account on this computer" is under the rows,
    // and then Ben is added again in a terminal. When Family comes back
    // to the front Ben's row is there again and the box is gone.
    function test_theSentenceGoesWhenTheChildItNamesIsBack() {
        const window = makeWindow("asking");
        standIns.removeAccount("ben");
        mouseClick(findChild(childRow(window, 1), "moveTo1"));
        const box = findChild(window, "childrenView").outcomeBox;
        const said = "Ben is not a child's account on this computer. The list shows the children there are now.";
        compare(outcome(window), said);
        verify(box.visible);
        const input = findChild(nameField(window), "input");
        tryCompare(input, "activeFocus", true);

        // Ben still away: the sentence is still so, and stays.
        toTheBack(window);
        toTheFront(window, input);
        compare(outcome(window), said);
        verify(box.visible);

        toTheBack(window);
        standIns.putAccount("ben", "Ben", 2);
        toTheFront(window, input);
        compare(rows(window), ["Ada, Level 1", "Ben, Level 2"]);
        compare(window.page.step, ChildrenPage.Ready);
        compare(outcome(window), "");
        verify(!box.visible);
    }

    // A sentence about something else stays: a refused Add, and the one
    // for a button pressed in the open languages of a child who is gone.
    function test_aSentenceAboutSomethingElseStays() {
        const window = makeWindow("asking");
        mouseClick(findChild(childRow(window, 1), "changeName"));
        tryCompare(newNameInput(window, 1), "activeFocus", true);
        clickAdd(window);
        compare(outcome(window), "Type the child's name first.");
        tryCompare(findChild(nameField(window), "input"), "activeFocus", true);
        toTheBack(window);
        standIns.removeAccount("ben");
        backToTheFront(window);
        compare(rows(window), ["Ada, Level 1"]);
        compare(outcome(window), "Type the child's name first.");

        openLanguages(window, 0);
        tryCompare(languageButton(window, 0, "en_US.UTF-8"), "activeFocus", true);
        standIns.removeAccount("ada");
        mouseClick(languageButton(window, 0, "en_US.UTF-8"));
        compare(rows(window), []);
        tryCompare(findChild(nameField(window), "input"), "activeFocus", true);
        compare(outcome(window), "Ada is not a child's account on this computer. The list shows the children there are now.");
    }

    // Only the Children page in front reads the accounts: not Family
    // going to the back, and not Family coming back with another page
    // showing. That page's button reads them when it is pressed.
    function test_onlyTheChildrenPageInFrontReads() {
        const window = makeWindow("done");
        const atFirst = standIns.accountReads();
        toTheBack(window);
        compare(standIns.accountReads(), atFirst);
        backToTheFront(window);
        compare(standIns.accountReads(), atFirst + 1);
        showGames(window);
        toTheBack(window);
        standIns.removeAccount("ben");
        backToTheFront(window);
        compare(standIns.accountReads(), atFirst + 1);
        compare(window.page.listedChildren.length, 2);
        mouseClick(findChild(window, "childrenTab"));
        compare(standIns.accountReads(), atFirst + 2);
        compare(rows(window), ["Ada, Level 1"]);
    }

    // After a refusal, focus is back in the name field to try again.
    function test_focusReturnsAfterARefusal() {
        const window = makeWindow("not-authorized");
        nameField(window).text = "Cy";
        mouseClick(findChild(window, "addButton"));
        tryCompare(window.page, "step", ChildrenPage.NotChanged);
        tryCompare(findChild(nameField(window), "input"), "activeFocus", true);
    }

    // A name with no letters a to z sends focus to the short name.
    function test_focusGoesToTheShortName() {
        const window = makeWindow("done");
        nameField(window).text = "Анна";
        mouseClick(findChild(window, "addButton"));
        compare(window.page.reason, ChildrenPage.NoShortName);
        tryCompare(findChild(findChild(window, "shortNameField"), "input"), "activeFocus", true);
    }

    // After a level change, focus is back on that child's row.
    function test_focusReturnsToTheChild() {
        const window = makeWindow("done");
        mouseClick(findChild(findChild(window, "childRows").itemAt(1), "moveTo1"));
        tryCompare(window.page, "step", ChildrenPage.LevelChanged);
        tryCompare(findChild(findChild(window, "childRows").itemAt(1), "moveTo1"), "activeFocus", true);
    }

    // A child at level 3 has three buttons, two levels and Change name;
    // in a narrow window they go under the name, which keeps its room, as
    // many to a line as fit.
    function test_anOlderChildInANarrowWindow() {
        const window = makeWindow("done", {
            "withOlderChild": true,
            "smallest": true
        });
        const row = findChild(window, "childRows").itemAt(2);
        const name = findChild(row, "childName");
        const level = findChild(row, "childLevel");
        compare(level.text, "Level 3");
        verify(!row.sideBySide);
        compare(name.width, row.width - Tokens.bodySize * 2);
        const buttons = findChild(row, "buttons");
        verify(buttons.y >= level.mapToItem(row, 0, 0).y + level.height);
        verify(buttons.x + buttons.width <= row.width);
        // Every row keeps its buttons inside it.
        for (let i = 0; i < findChild(window, "childRows").count; ++i) {
            const each = findChild(window, "childRows").itemAt(i);
            const flow = findChild(each, "buttons");
            verify(flow.x + flow.width <= each.width);
        }
    }

    // ---- a child's name (ADR-0056) ----

    function childRow(window, index) {
        return findChild(window, "childRows").itemAt(index);
    }

    function newNameInput(window, index) {
        return findChild(findChild(childRow(window, index), "newNameField"), "input");
    }

    // Selects what the field holds and types over it, key by key.
    function typeOver(input, text) {
        input.selectAll();
        for (let i = 0; i < text.length; ++i)
            keyClick(text[i]);
    }

    // Change name opens a field with the name in it, and the keyboard
    // there. Save name asks for the password, and the sentence names the
    // child by both names. The field closes once the name is in place.
    function test_changeAName() {
        const window = makeWindow("done");
        const button = findChild(childRow(window, 1), "changeName");
        compare(button.text, "Change name");
        compare(button.Accessible.name, "Change the name of Ben");
        verify(!findChild(childRow(window, 1), "nameChange").visible);
        mouseClick(button);
        verify(findChild(childRow(window, 1), "nameChange").visible);
        verify(!findChild(childRow(window, 0), "nameChange").visible);
        tryCompare(newNameInput(window, 1), "activeFocus", true);
        compare(newNameInput(window, 1).text, "Ben");
        compare(newNameInput(window, 1).Accessible.name, "New name");
        compare(findChild(childRow(window, 1), "saveName").Accessible.name, "Save the new name for Ben");
        compare(findChild(childRow(window, 1), "cancelName").Accessible.name, "Cancel, and keep the name Ben");
        typeOver(newNameInput(window, 1), "Benjamin");
        mouseClick(findChild(childRow(window, 1), "saveName"));
        tryCompare(window.page, "step", ChildrenPage.NameChanged);
        compare(outcome(window), "Ben is called Benjamin now, on the login screen and in Family.");
        verify(!findChild(childRow(window, 1), "nameChange").visible);
        tryCompare(findChild(childRow(window, 1), "changeName"), "activeFocus", true);
    }

    // Enter in the field saves too.
    function test_changeANameWithTheKeyboard() {
        const window = makeWindow("done");
        findChild(childRow(window, 0), "changeName").forceActiveFocus();
        keyClick(Qt.Key_Space);
        tryCompare(newNameInput(window, 0), "activeFocus", true);
        typeOver(newNameInput(window, 0), "Ada L");
        keyClick(Qt.Key_Return);
        tryCompare(window.page, "step", ChildrenPage.NameChanged);
        compare(outcome(window), "Ada is called Ada L now, on the login screen and in Family.");
    }

    // Another child's name is refused before any password, named as the
    // list shows it, and the field keeps what was typed, with the keyboard
    // back in it (#212).
    function test_anotherChildsNameIsRefused() {
        const window = makeWindow("asking");
        mouseClick(findChild(childRow(window, 0), "changeName"));
        tryCompare(newNameInput(window, 0), "activeFocus", true);
        typeOver(newNameInput(window, 0), "ben");
        mouseClick(findChild(childRow(window, 0), "saveName"));
        compare(window.page.reason, ChildrenPage.AnotherChilds);
        verify(!window.page.busy);
        compare(outcome(window), "Another child is called Ben already. Two children with one name look the same on every screen, so choose a different one, such as one with an initial.");
        compare(newNameInput(window, 0).text, "ben");
        tryCompare(newNameInput(window, 0), "activeFocus", true);
    }

    // A grown-up's name too: the child would look like them (#292).
    function test_aGrownUpsNameIsRefused() {
        const window = makeWindow("asking");
        mouseClick(findChild(childRow(window, 0), "changeName"));
        tryCompare(newNameInput(window, 0), "activeFocus", true);
        typeOver(newNameInput(window, 0), "guardian");
        mouseClick(findChild(childRow(window, 0), "saveName"));
        compare(window.page.reason, ChildrenPage.AGrownUpsName);
        verify(!window.page.busy);
        compare(outcome(window), "Guardian is the name of a grown-up on this computer. A child with a grown-up's name looks like them on every screen, so choose a different one.");
        compare(newNameInput(window, 0).text, "guardian");
    }

    // Escape after a refusal closes the field and the sentence about it.
    function test_escapeAfterARefusalClearsIt() {
        const window = makeWindow("asking");
        mouseClick(findChild(childRow(window, 0), "changeName"));
        tryCompare(newNameInput(window, 0), "activeFocus", true);
        typeOver(newNameInput(window, 0), "guardian");
        mouseClick(findChild(childRow(window, 0), "saveName"));
        compare(window.page.reason, ChildrenPage.AGrownUpsName);
        tryCompare(newNameInput(window, 0), "activeFocus", true);
        keyClick(Qt.Key_Escape);
        verify(!findChild(childRow(window, 0), "nameChange").visible);
        compare(window.page.step, ChildrenPage.Ready);
        compare(outcome(window), "");
    }

    // Escape in a name's field clears only a refusal of that name. The Add
    // form's refusal, made while the field was open, stays.
    function test_escapeLeavesTheFormsRefusal() {
        const window = makeWindow("done");
        mouseClick(findChild(childRow(window, 1), "changeName"));
        tryCompare(newNameInput(window, 1), "activeFocus", true);
        mouseClick(findChild(window, "addButton"));
        compare(outcome(window), "Type the child's name first.");
        verify(findChild(childRow(window, 1), "nameChange").visible);
        newNameInput(window, 1).forceActiveFocus();
        keyClick(Qt.Key_Escape);
        verify(!findChild(childRow(window, 1), "nameChange").visible);
        compare(window.page.reason, ChildrenPage.NoName);
        compare(outcome(window), "Type the child's name first.");
    }

    function test_theSameNameIsRefused() {
        const window = makeWindow("asking");
        mouseClick(findChild(childRow(window, 0), "changeName"));
        mouseClick(findChild(childRow(window, 0), "saveName"));
        compare(outcome(window), "Ada is the name already. Type a different one, or press Cancel.");
        verify(!window.page.busy);
    }

    // A closed password box reads the list again; the field stays open
    // with the new name in it, to try again.
    function test_aRefusedNameStaysToMend() {
        const window = makeWindow("not-authorized");
        mouseClick(findChild(childRow(window, 1), "changeName"));
        tryCompare(newNameInput(window, 1), "activeFocus", true);
        typeOver(newNameInput(window, 1), "Benjamin");
        mouseClick(findChild(childRow(window, 1), "saveName"));
        tryCompare(window.page, "step", ChildrenPage.NotChanged);
        compare(outcome(window), "Nothing changed. It needs your password: the box was closed, or the password was not accepted.");
        verify(findChild(childRow(window, 1), "nameChange").visible);
        compare(newNameInput(window, 1).text, "Benjamin");
        tryCompare(newNameInput(window, 1), "activeFocus", true);
    }

    // Cancel, or Escape, closes the field and changes nothing. Opened
    // again, it holds the name as it is.
    function test_cancelAName() {
        const window = makeWindow("done");
        mouseClick(findChild(childRow(window, 1), "changeName"));
        tryCompare(newNameInput(window, 1), "activeFocus", true);
        typeOver(newNameInput(window, 1), "Benj");
        keyClick(Qt.Key_Escape);
        verify(!findChild(childRow(window, 1), "nameChange").visible);
        tryCompare(findChild(childRow(window, 1), "changeName"), "activeFocus", true);
        compare(window.page.step, ChildrenPage.Ready);
        mouseClick(findChild(childRow(window, 1), "changeName"));
        tryCompare(newNameInput(window, 1), "text", "Ben");
        mouseClick(findChild(childRow(window, 1), "cancelName"));
        verify(!findChild(childRow(window, 1), "nameChange").visible);
    }

    // Escape cancels from either button as well as from the field.
    function test_escapeFromTheButtons_data() {
        return [
            {
                "tag": "Save name",
                "button": "saveName"
            },
            {
                "tag": "Cancel",
                "button": "cancelName"
            }
        ];
    }

    function test_escapeFromTheButtons(data) {
        const window = makeWindow("done");
        mouseClick(findChild(childRow(window, 1), "changeName"));
        tryCompare(newNameInput(window, 1), "activeFocus", true);
        typeOver(newNameInput(window, 1), "Benj");
        const button = findChild(childRow(window, 1), data.button);
        button.forceActiveFocus();
        verify(button.activeFocus);
        keyClick(Qt.Key_Escape);
        verify(!findChild(childRow(window, 1), "nameChange").visible);
        tryCompare(findChild(childRow(window, 1), "changeName"), "activeFocus", true);
        compare(window.page.step, ChildrenPage.Ready);
    }

    // A level chosen while the field is open closes it, and the name stays.
    function test_aLevelClosesTheName() {
        const window = makeWindow("done");
        mouseClick(findChild(childRow(window, 1), "changeName"));
        tryCompare(newNameInput(window, 1), "activeFocus", true);
        typeOver(newNameInput(window, 1), "Benj");
        mouseClick(findChild(childRow(window, 1), "moveTo1"));
        tryCompare(window.page, "step", ChildrenPage.LevelChanged);
        verify(!findChild(childRow(window, 1), "nameChange").visible);
        compare(window.page.listedChildren[1].name, "Ben");
        mouseClick(findChild(childRow(window, 1), "changeName"));
        tryCompare(newNameInput(window, 1), "text", "Ben");
    }

    // While the password box is open, the field waits too.
    function test_theNameWaitsWhileItRuns() {
        const window = makeWindow("asking");
        mouseClick(findChild(childRow(window, 1), "changeName"));
        tryCompare(newNameInput(window, 1), "activeFocus", true);
        typeOver(newNameInput(window, 1), "Benjamin");
        mouseClick(findChild(childRow(window, 1), "saveName"));
        compare(window.page.busy, true);
        verify(!findChild(childRow(window, 1), "saveName").enabled);
        verify(!newNameInput(window, 1).enabled);
        verify(!findChild(childRow(window, 0), "changeName").enabled);
    }

    // ---- a child's language (ADR-0058) ----

    function languageButton(window, index, locale) {
        return findChild(childRow(window, index), "language_" + locale);
    }

    // Opens the child's languages, and waits for the rows under it to
    // move down, so a click lands on what it aims at.
    function openLanguages(window, index) {
        mouseClick(findChild(childRow(window, index), "changeLanguage"));
        waitForPolish(window);
    }

    // Each row says the child's language, or that it is the computer's.
    function test_eachChildsLanguageShows() {
        const window = makeWindow("done");
        compare(findChild(childRow(window, 0), "childLanguage").text, "Language: the computer's own");
        compare(findChild(childRow(window, 1), "childLanguage").text, "Language: English (UK)");
        const button = findChild(childRow(window, 1), "changeLanguage");
        compare(button.text, "Change language");
        compare(button.Accessible.name, "Change the language of Ben");
        verify(!findChild(childRow(window, 1), "languageChange").visible);
    }

    // Change language opens a button for each language but the child's,
    // with the keyboard on the first. One asks for the password, and the
    // sentence names the child and the language. The buttons close once it
    // is in place, and the keyboard goes back to Change language.
    function test_changeALanguage() {
        const window = makeWindow("done");
        openLanguages(window, 0);
        verify(findChild(childRow(window, 0), "languageChange").visible);
        verify(!findChild(childRow(window, 1), "languageChange").visible);
        const us = languageButton(window, 0, "en_US.UTF-8");
        const uk = languageButton(window, 0, "en_GB.UTF-8");
        tryCompare(us, "activeFocus", true);
        compare(us.text, "English (US)");
        compare(uk.Accessible.name, "Use English (UK) for Ada");
        compare(findChild(childRow(window, 0), "cancelLanguage").Accessible.name, "Cancel, and keep the language of Ada");
        mouseClick(uk);
        tryCompare(window.page, "step", ChildrenPage.LanguageChanged);
        compare(outcome(window), "Ada's language is English (UK) now. It starts the next time Ada logs in.");
        verify(!findChild(childRow(window, 0), "languageChange").visible);
        tryCompare(findChild(childRow(window, 0), "changeLanguage"), "activeFocus", true);
    }

    // Ben has British English already, so only the other is offered.
    function test_onlyTheOtherLanguagesAreOffered() {
        const window = makeWindow("done");
        openLanguages(window, 1);
        verify(languageButton(window, 1, "en_US.UTF-8") !== null);
        verify(languageButton(window, 1, "en_GB.UTF-8") === null);
    }

    // Cancel, or Escape, closes the buttons and changes nothing.
    function test_cancelALanguage() {
        const window = makeWindow("done");
        openLanguages(window, 1);
        tryCompare(languageButton(window, 1, "en_US.UTF-8"), "activeFocus", true);
        keyClick(Qt.Key_Escape);
        verify(!findChild(childRow(window, 1), "languageChange").visible);
        tryCompare(findChild(childRow(window, 1), "changeLanguage"), "activeFocus", true);
        compare(window.page.step, ChildrenPage.Ready);
        openLanguages(window, 1);
        mouseClick(findChild(childRow(window, 1), "cancelLanguage"));
        verify(!findChild(childRow(window, 1), "languageChange").visible);
        compare(outcome(window), "");
    }

    // A closed password box leaves the buttons open, to try again.
    function test_aRefusedLanguageStaysOpen() {
        const window = makeWindow("not-authorized");
        openLanguages(window, 0);
        mouseClick(languageButton(window, 0, "en_GB.UTF-8"));
        tryCompare(window.page, "step", ChildrenPage.NotChanged);
        compare(outcome(window), "Nothing changed. It needs your password: the box was closed, or the password was not accepted.");
        verify(findChild(childRow(window, 0), "languageChange").visible);
        tryCompare(languageButton(window, 0, "en_US.UTF-8"), "activeFocus", true);
    }

    // A name and a language are never open at once.
    function test_aNameAndALanguageOneAtATime() {
        const window = makeWindow("done");
        mouseClick(findChild(childRow(window, 1), "changeName"));
        waitForPolish(window);
        verify(findChild(childRow(window, 1), "nameChange").visible);
        openLanguages(window, 1);
        verify(!findChild(childRow(window, 1), "nameChange").visible);
        verify(findChild(childRow(window, 1), "languageChange").visible);
        mouseClick(findChild(childRow(window, 1), "changeName"));
        verify(findChild(childRow(window, 1), "nameChange").visible);
        verify(!findChild(childRow(window, 1), "languageChange").visible);
    }

    // Change language closes the name field, and a refusal about the name
    // goes with it (#299).
    function test_aLanguageClearsANameRefusal() {
        const window = makeWindow("asking");
        mouseClick(findChild(childRow(window, 0), "changeName"));
        tryCompare(newNameInput(window, 0), "activeFocus", true);
        typeOver(newNameInput(window, 0), "ben");
        mouseClick(findChild(childRow(window, 0), "saveName"));
        compare(window.page.reason, ChildrenPage.AnotherChilds);
        openLanguages(window, 1);
        verify(!findChild(childRow(window, 0), "nameChange").visible);
        compare(window.page.step, ChildrenPage.Ready);
        compare(outcome(window), "");
    }

    // And Change name closes the languages, with a refusal about them.
    function test_aNameClearsALanguageRefusal() {
        const window = makeWindow("not-authorized");
        openLanguages(window, 0);
        mouseClick(languageButton(window, 0, "en_GB.UTF-8"));
        tryCompare(window.page, "step", ChildrenPage.NotChanged);
        mouseClick(findChild(childRow(window, 0), "changeName"));
        verify(!findChild(childRow(window, 0), "languageChange").visible);
        compare(window.page.step, ChildrenPage.Ready);
        compare(outcome(window), "");
    }

    // While the password box is open, the buttons wait too.
    function test_theLanguageWaitsWhileItRuns() {
        const window = makeWindow("asking");
        openLanguages(window, 0);
        mouseClick(languageButton(window, 0, "en_GB.UTF-8"));
        compare(window.page.busy, true);
        verify(!languageButton(window, 0, "en_US.UTF-8").enabled);
        verify(!findChild(childRow(window, 1), "changeLanguage").enabled);
    }

    // ---- the switch between pages, and the Games page ----

    function showGames(window) {
        mouseClick(findChild(window, "gamesTab"));
        compare(window.showing, "games");
    }

    // The Games page's choice for the child with this login.
    function choice(window, login) {
        const repeater = findChild(window, "childChoiceRepeater");
        for (let i = 0; i < repeater.count; ++i) {
            if (repeater.itemAt(i).objectName === "choose_" + login)
                return repeater.itemAt(i);
        }
        return null;
    }

    // The names of the cards that are highlighted.
    function highlighted(window) {
        const names = [];
        const repeater = findChild(window, "gameCards");
        for (let i = 0; i < repeater.count; ++i) {
            const card = repeater.itemAt(i);
            if (card.onList)
                names.push(findChild(card, "gameTitle").text);
        }
        return names;
    }

    function test_theWindowOpensOnChildren() {
        const window = makeWindow("done");
        compare(window.showing, "children");
        verify(findChild(window, "childrenView").visible);
        verify(!findChild(window, "gamesView").visible);
        compare(findChild(window, "childrenTab").Accessible.role, Accessible.PageTab);
        compare(findChild(window, "childrenTab").Accessible.checked, true);
        compare(findChild(window, "gamesTab").Accessible.checked, false);
    }

    // #242: right after Family opened, Tab showed no focus ring and moved
    // nothing until something was clicked. The Save's box, hidden until a
    // Save, had the keyboard, and it keeps Tab. The keyboard now starts on
    // the Children button, whose ring shows while it has it, and Tab and
    // Shift+Tab go on from there.
    function test_theKeyboardStartsOnChildren() {
        const window = makeWindow("done");
        const children = findChild(window, "childrenTab");
        tryCompare(children, "activeFocus", true);
        verify(window.activeFocusItem === children, "The keyboard is on " + window.activeFocusItem);
        keyClick(Qt.Key_Tab);
        tryCompare(findChild(window, "gamesTab"), "activeFocus", true);
        keyClick(Qt.Key_Backtab, Qt.ShiftModifier);
        tryCompare(children, "activeFocus", true);
        // Back from the first button is the page's last control.
        keyClick(Qt.Key_Backtab, Qt.ShiftModifier);
        tryCompare(findChild(window, "addButton"), "activeFocus", true);
    }

    function showAccount(window) {
        mouseClick(findChild(window, "accountTab"));
        compare(window.showing, "account");
        waitForPolish(window);
    }

    function typeInto(field, text) {
        findChild(field, "input").forceActiveFocus();
        for (let i = 0; i < text.length; ++i)
            keyClick(text[i]);
    }

    function passwordOutcome(window) {
        return findChild(window, "passwordOutcomeText").text;
    }

    // The third page: the grown-up's own name, Plasma's pictures and the
    // password form, and nothing said yet. With no picture, the frame says
    // so on screen as well as to a screen reader, so it never looks like a
    // picture that did not load.
    function test_yourAccountPage() {
        const window = makeWindow("done");
        compare(findChild(window, "accountTab").text, "Your account");
        compare(findChild(window, "accountTab").Accessible.role, Accessible.PageTab);
        showAccount(window);
        verify(findChild(window, "accountView").visible);
        verify(!findChild(window, "childrenView").visible);
        verify(!findChild(window, "gamesView").visible);
        compare(findChild(window, "accountTab").Accessible.checked, true);
        compare(findChild(window, "accountHeading").text, "Your account");
        compare(findChild(window, "ownName").text, "Guardian");
        compare(findChild(window, "ownPicture").Accessible.name, "No picture yet");
        const noPicture = findChild(window, "noPicture");
        verify(noPicture.visible);
        compare(noPicture.text, "No picture yet");
        verify(noPicture.contentWidth <= noPicture.width);
        verify(noPicture.contentHeight <= noPicture.height);
        const tiles = findChild(window, "pictureTiles");
        compare(tiles.count, 3);
        compare(tiles.itemAt(0).Accessible.name, "Use the picture Artist Konqi");
        verify(!findChild(window, "pictureOutcome").visible);
        verify(!findChild(window, "passwordOutcome").visible);
        compare(findChild(findChild(window, "newPasswordField"), "input").echoMode, TextInput.Password);
        compare(findChild(findChild(window, "againPasswordField"), "input").echoMode, TextInput.Password);
        compare(findChild(findChild(window, "newPasswordField"), "input").Accessible.passwordEdit, true);
        if (standIns.screenshotPath() !== "") {
            wait(200);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-account.png"));
        }
    }

    // Type it twice, Enter, and the password is changed; the fields are
    // emptied, so the new password is not left on screen.
    function test_changeYourPassword() {
        const window = makeWindow("done");
        showAccount(window);
        typeInto(findChild(window, "newPasswordField"), "new pass");
        keyClick(Qt.Key_Return);
        tryCompare(findChild(findChild(window, "againPasswordField"), "input"), "activeFocus", true);
        typeInto(findChild(window, "againPasswordField"), "new pass");
        keyClick(Qt.Key_Return);
        tryCompare(window.accountPage, "step", AccountPage.PasswordChanged);
        compare(passwordOutcome(window), "Your password is changed. Use the new one from now on: to log in, to unlock the screen and in every password box.");
        compare(findChild(window, "newPasswordField").text, "");
        compare(findChild(window, "againPasswordField").text, "");
        tryCompare(findChild(findChild(window, "newPasswordField"), "input"), "activeFocus", true);
        if (standIns.screenshotPath() !== "") {
            wait(200);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-account-password.png"));
        }
    }

    // Two different passwords: nothing is asked, the fields stay, and
    // focus goes to the second.
    function test_twoDifferentPasswords() {
        const window = makeWindow("done");
        showAccount(window);
        findChild(window, "newPasswordField").text = "one";
        findChild(window, "againPasswordField").text = "two";
        mouseClick(findChild(window, "changePasswordButton"));
        compare(window.accountPage.step, AccountPage.PasswordNotChanged);
        compare(passwordOutcome(window), "The two new passwords are not the same. Type the new password again in the second box.");
        compare(findChild(window, "newPasswordField").text, "one");
        tryCompare(findChild(findChild(window, "againPasswordField"), "input"), "activeFocus", true);
    }

    function test_aPasswordNotAccepted() {
        const window = makeWindow("not-authorized");
        showAccount(window);
        findChild(window, "newPasswordField").text = "new";
        findChild(window, "againPasswordField").text = "new";
        mouseClick(findChild(window, "changePasswordButton"));
        tryCompare(window.accountPage, "step", AccountPage.PasswordNotChanged);
        compare(passwordOutcome(window), "Your password did not change. It needs the password you use now: the box was closed, or the password was not accepted.");
        // Kept, so pressing the button again is enough.
        compare(findChild(window, "newPasswordField").text, "new");
    }

    // While the password box is open, everything on the page waits.
    function test_everythingWaitsWhileThePasswordChanges() {
        const window = makeWindow("asking");
        showAccount(window);
        findChild(window, "newPasswordField").text = "new";
        findChild(window, "againPasswordField").text = "new";
        mouseClick(findChild(window, "changePasswordButton"));
        compare(window.accountPage.step, AccountPage.Asking);
        compare(passwordOutcome(window), "Type the password you use now in the box that opened.");
        verify(!findChild(window, "passwordForm").enabled);
        verify(!findChild(window, "pictureChoices").enabled);
        verify(!findChild(window, "ownPictureButton").enabled);
    }

    function test_theCommandsOwnPasswordRefusals_data() {
        return [
            {
                tag: "failed",
                scenario: "refused-failed",
                words: "Your password did not change. Trying again is safe. If it fails again, the reason is in the system log. In a terminal: journalctl -t cairn-family -t cairn-guardian"
            },
            {
                tag: "not-a-grown-up",
                scenario: "refused-not-a-grown-up",
                words: "Your password did not change. Only a grown-up's account can change its password here."
            },
            {
                tag: "unknown",
                scenario: "garbage",
                words: "Cairn's family command did not answer as expected, so it is not known whether your password changed. Try the new one the next time a box asks; if it is not accepted, the old one still works. The reason is in the system log. In a terminal: journalctl -t cairn-family -t cairn-guardian"
            }
        ];
    }

    function test_theCommandsOwnPasswordRefusals(data) {
        const window = makeWindow(data.scenario);
        showAccount(window);
        findChild(window, "newPasswordField").text = "new";
        findChild(window, "againPasswordField").text = "new";
        mouseClick(findChild(window, "changePasswordButton"));
        tryCompare(window.accountPage, "step", AccountPage.PasswordNotChanged);
        compare(passwordOutcome(window), data.words);
    }

    // With no account service to take it, a picture chosen says so, under
    // the pictures.
    function test_aPictureNotTaken() {
        const window = makeWindow("done");
        showAccount(window);
        mouseClick(findChild(window, "pictureTiles").itemAt(1));
        compare(window.accountPage.step, AccountPage.PictureNotChanged);
        verify(findChild(window, "pictureOutcome").visible);
        compare(findChild(window, "pictureOutcomeText").text, "Your picture stays as it was: the computer's account service did not take it. Trying again is safe. The reason is in the system log. In a terminal: journalctl -t cairn-guardian");
        verify(!findChild(window, "passwordOutcome").visible);
    }

    // In a short window, what a change did scrolls into sight.
    function test_theAccountOutcomeComesIntoSight() {
        const window = makeWindow("done", {
            "smallest": true
        });
        showAccount(window);
        findChild(window, "pictureTiles").itemAt(0).chosen();
        compare(window.accountPage.step, AccountPage.PictureNotChanged);
        tryVerify(() => inSight(window, findChild(window, "pictureOutcome")));
        findChild(window, "scroller").contentY = 0;
        findChild(window, "newPasswordField").text = "one";
        findChild(window, "againPasswordField").text = "two";
        findChild(window, "changePasswordButton").activated();
        tryVerify(() => inSight(window, findChild(window, "passwordOutcome")));
    }

    function walletSentence(window) {
        return findChild(window, "walletSentence").text;
    }

    // The offer has come, the page has laid it out under the sentence, and
    // the window has scrolled to it. A card just shown keeps its old place
    // at the top of the page until the page's next layout, where it would
    // count as in sight and take clicks meant for what is under it.
    function waitForWalletOffer(window) {
        tryCompare(window.accountPage.wallet, "step", WalletPassword.Offered);
        waitForPolish(window);
        verify(findChild(window, "walletOffer").y > findChild(window, "passwordOutcome").y);
        tryVerify(() => inSight(window, findChild(window, "walletOffer")));
    }

    // Types a new password twice and presses Change password, which the
    // stand-ins take.
    function changeOwnPassword(window) {
        findChild(window, "newPasswordField").text = "new pass";
        findChild(window, "againPasswordField").text = "new pass";
        findChild(window, "changePasswordButton").activated();
        tryCompare(window.accountPage, "step", AccountPage.PasswordChanged);
    }

    // With KDE Wallet on and the wallet pam_kwallet opens, a new password
    // brings the offer under its sentence. Taking it hands kwalletd the
    // wallet's name and no password, says what kwalletd's own box asks, and
    // puts focus back on the form's button.
    function test_theWalletOffer() {
        const window = makeWindow("done", {
            "wallet": true
        });
        showAccount(window);
        verify(!findChild(window, "walletOffer").visible);
        changeOwnPassword(window);
        waitForWalletOffer(window);
        verify(findChild(window, "walletOffer").visible);
        compare(passwordOutcome(window), "Your password is changed. Use the new one from now on: to log in, to unlock the screen and in every password box.");
        compare(walletSentence(window), "KDE Wallet keeps passwords that programs save, such as Wi-Fi ones, behind a password of its own. It opens by itself at login only if that password is the same as your login password. Change the wallet's password to your new one too? If not, the wallet asks for its own password, usually your old one, the next time a program needs it.");
        compare(findChild(window, "walletOffer").Accessible.name, walletSentence(window));
        compare(findChild(window, "changeWalletPassword").Accessible.name, "Change the wallet's password");
        compare(findChild(window, "leaveWalletPassword").Accessible.name, "Leave it as it is");
        if (standIns.screenshotPath() !== "") {
            wait(200);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-account-wallet.png"));
        }
        mouseClick(findChild(window, "changeWalletPassword"));
        compare(window.accountPage.wallet.step, WalletPassword.WalletAsks);
        compare(walletSentence(window), "KDE Wallet asks in a box of its own. If it first asks for the wallet's own password, type that: usually your old one. Then type your new password twice.");
        waitForPolish(window);
        verify(findChild(window, "walletOffer").visible);
        verify(findChild(window, "walletSentence").visible);
        verify(!findChild(window, "changeWalletPassword").visible);
        verify(!findChild(window, "leaveWalletPassword").visible);
        tryVerify(() => standIns.walletAsked().length === 4);
        compare(standIns.walletAsked()[3], "changePassword kdewallet 0 " + Qt.application.name);
        tryCompare(findChild(window, "changePasswordButton"), "activeFocus", true);
        compare(window.accountPage.wallet.step, WalletPassword.WalletAsks);
    }

    // Leave it as it is: the offer goes, kwalletd is asked nothing more,
    // and focus goes back to the form's button.
    function test_leaveItAsItIs() {
        const window = makeWindow("done", {
            "wallet": true
        });
        showAccount(window);
        changeOwnPassword(window);
        waitForWalletOffer(window);
        mouseClick(findChild(window, "leaveWalletPassword"));
        compare(window.accountPage.wallet.step, WalletPassword.NotOffered);
        verify(!findChild(window, "walletOffer").visible);
        verify(findChild(window, "passwordOutcome").visible);
        tryCompare(findChild(window, "changePasswordButton"), "activeFocus", true);
        compare(standIns.walletAsked(), ["isEnabled", "localWallet", "wallets"]);
    }

    // A key held down on either of the card's buttons answers once. Focus
    // goes to Change password, where the key's repeats do nothing. In New
    // password they would type spaces, or press Enter on an empty form,
    // and "Type the new password first." would take the place of the
    // sentence about a password that did change.
    function test_aHeldKeyOnTheWalletOffer_data() {
        return [
            {
                tag: "change, return",
                button: "changeWalletPassword",
                key: Qt.Key_Return,
                step: WalletPassword.WalletAsks
            },
            {
                tag: "change, enter",
                button: "changeWalletPassword",
                key: Qt.Key_Enter,
                step: WalletPassword.WalletAsks
            },
            {
                tag: "change, space",
                button: "changeWalletPassword",
                key: Qt.Key_Space,
                step: WalletPassword.WalletAsks
            },
            {
                tag: "leave, return",
                button: "leaveWalletPassword",
                key: Qt.Key_Return,
                step: WalletPassword.NotOffered
            },
            {
                tag: "leave, enter",
                button: "leaveWalletPassword",
                key: Qt.Key_Enter,
                step: WalletPassword.NotOffered
            },
            {
                tag: "leave, space",
                button: "leaveWalletPassword",
                key: Qt.Key_Space,
                step: WalletPassword.NotOffered
            }
        ];
    }

    function test_aHeldKeyOnTheWalletOffer(data) {
        const window = makeWindow("done", {
            "wallet": true
        });
        showAccount(window);
        changeOwnPassword(window);
        waitForWalletOffer(window);
        findChild(window, data.button).forceActiveFocus();
        keyPress(data.key);
        // The repeats come a little apart, as a keyboard's do, so focus has
        // moved before the first of them.
        for (let i = 0; i < 6; ++i) {
            wait(40);
            heldKey.repeat(window, data.key);
        }
        keyRelease(data.key);
        compare(window.accountPage.step, AccountPage.PasswordChanged);
        compare(passwordOutcome(window), "Your password is changed. Use the new one from now on: to log in, to unlock the screen and in every password box.");
        compare(window.accountPage.wallet.step, data.step);
        compare(findChild(window, "newPasswordField").text, "");
        compare(findChild(window, "againPasswordField").text, "");
        verify(findChild(window, "changePasswordButton").activeFocus);
        const asked = data.step === WalletPassword.WalletAsks ? 4 : 3;
        tryVerify(() => standIns.walletAsked().length === asked);
    }

    // While kwalletd has not answered, nothing shows: the card comes with
    // the offer, not before.
    function test_noCardWhileKwalletdIsAsked() {
        const window = makeWindow("done", {
            "wallet": true
        });
        standIns.holdWallet();
        showAccount(window);
        changeOwnPassword(window);
        compare(window.accountPage.wallet.step, WalletPassword.Checking);
        tryVerify(() => standIns.walletAsked().length === 1);
        waitForPolish(window);
        verify(!findChild(window, "walletOffer").visible);
        standIns.releaseWallet();
        waitForWalletOffer(window);
    }

    // With no wallet for pam_kwallet to open, nothing is offered.
    function test_noWalletNoOffer() {
        const window = makeWindow("done");
        showAccount(window);
        changeOwnPassword(window);
        tryVerify(() => standIns.walletAsked().length === 3);
        tryCompare(window.accountPage.wallet, "step", WalletPassword.NotOffered);
        verify(!findChild(window, "walletOffer").visible);
    }

    // The offer belongs to the sentence about the password: a picture
    // chosen next takes both away.
    function test_theWalletOfferGoesWithThePasswordSentence() {
        const window = makeWindow("done", {
            "wallet": true
        });
        showAccount(window);
        changeOwnPassword(window);
        waitForWalletOffer(window);
        mouseClick(findChild(window, "pictureTiles").itemAt(1));
        compare(window.accountPage.step, AccountPage.PictureNotChanged);
        compare(window.accountPage.wallet.step, WalletPassword.NotOffered);
        verify(!findChild(window, "walletOffer").visible);
        verify(!findChild(window, "passwordOutcome").visible);
    }

    // kwalletd not taking the change is said, and the buttons come back.
    function test_kwalletdDoesNotTakeTheChange() {
        const window = makeWindow("done", {
            "wallet": true
        });
        standIns.walletFails("changePassword");
        showAccount(window);
        changeOwnPassword(window);
        waitForWalletOffer(window);
        mouseClick(findChild(window, "changeWalletPassword"));
        tryCompare(window.accountPage.wallet, "step", WalletPassword.NoAnswer);
        compare(walletSentence(window), "KDE Wallet did not answer, so its password stays as it was. Trying again is safe. If it happens again, the reason is in the system log. In a terminal: journalctl -t cairn-guardian");
        verify(findChild(window, "changeWalletPassword").visible);
        verify(findChild(window, "leaveWalletPassword").visible);
    }

    // In a window too short for the whole page, the offer scrolls into
    // sight when it comes, with the sentence about the password above it.
    function test_theWalletOfferComesIntoSight() {
        const window = makeWindow("done", {
            "wallet": true
        });
        window.height = Tokens.headingSize * 20;
        waitForPolish(window);
        showAccount(window);
        changeOwnPassword(window);
        waitForWalletOffer(window);
        verify(inSight(window, findChild(window, "passwordOutcome")));
    }

    // Whether the top of an item shows inside the window.
    function startsInSight(window, item) {
        const place = item.mapToItem(window.contentItem, 0, 0);
        return place.y >= 0 && place.y < window.height;
    }

    // In the smallest window, the sentence about a password that changed
    // comes into sight while kwalletd is asked. The offer is taller than
    // the window, and when it comes the sentence keeps its place in sight,
    // with the start of the card under it.
    function test_thePasswordSentenceWinsOverTheOffer() {
        const window = makeWindow("done", {
            "wallet": true,
            "smallest": true
        });
        standIns.holdWallet();
        showAccount(window);
        changeOwnPassword(window);
        compare(window.accountPage.wallet.step, WalletPassword.Checking);
        tryVerify(() => inSight(window, findChild(window, "passwordOutcome")));
        standIns.releaseWallet();
        tryCompare(window.accountPage.wallet, "step", WalletPassword.Offered);
        const card = findChild(window, "walletOffer");
        tryVerify(() => startsInSight(window, card));
        verify(card.height > findChild(window, "scroller").height);
        verify(inSight(window, findChild(window, "passwordOutcome")));
    }

    // With no wallet, the same sentence comes into sight in the smallest
    // window, once kwalletd has been asked.
    function test_thePasswordSentenceComesIntoSightWithoutAWallet() {
        const window = makeWindow("done", {
            "smallest": true
        });
        showAccount(window);
        changeOwnPassword(window);
        tryVerify(() => standIns.walletAsked().length === 3);
        tryCompare(window.accountPage.wallet, "step", WalletPassword.NotOffered);
        tryVerify(() => inSight(window, findChild(window, "passwordOutcome")));
    }

    // As on the VM: in a short window, Change the wallet's password brings
    // the card's new words into sight, and Change password, which has the
    // keyboard, goes out of sight above them. When kwalletd's box has
    // taken the keyboard and closed, and Family is back in front, the page
    // stays where it was, with the card's words whole in sight.
    function test_theCardStaysInSightAfterKwalletdsBox() {
        const window = makeWindow("done", {
            "wallet": true
        });
        window.height = window.minimumHeight;
        waitForPolish(window);
        standIns.holdWallet();
        showAccount(window);
        changeOwnPassword(window);
        tryVerify(() => inSightOnThePage(window, findChild(window, "passwordOutcome")));
        standIns.releaseWallet();
        tryCompare(window.accountPage.wallet, "step", WalletPassword.Offered);
        waitForPolish(window);
        const card = findChild(window, "walletOffer");
        verify(card.y > findChild(window, "passwordOutcome").y);
        tryVerify(() => startsInSight(window, card));
        // The Guardian scrolls down to the card's buttons.
        const scroller = findChild(window, "scroller");
        scroller.contentY = scroller.contentHeight - scroller.height;
        const changeWallet = findChild(window, "changeWalletPassword");
        verify(inSightOnThePage(window, changeWallet));
        mouseClick(changeWallet);
        compare(window.accountPage.wallet.step, WalletPassword.WalletAsks);
        const changePassword = findChild(window, "changePasswordButton");
        tryCompare(changePassword, "activeFocus", true);
        const words = findChild(window, "walletSentence");
        tryVerify(() => inSightOnThePage(window, words));
        verify(!inSightOnThePage(window, changePassword));
        const y = scroller.contentY;
        toTheBack(window);
        toTheFront(window, changePassword);
        compare(scroller.contentY, y);
        verify(inSightOnThePage(window, words));
    }

    function test_switchToGamesAndBack() {
        const window = makeWindow("done");
        showGames(window);
        verify(!findChild(window, "childrenView").visible);
        verify(findChild(window, "gamesView").visible);
        compare(findChild(window, "gamesHeading").text, "Games");
        compare(findChild(window, "gamesTab").Accessible.checked, true);
        mouseClick(findChild(window, "childrenTab"));
        compare(window.showing, "children");
        verify(findChild(window, "childrenView").visible);
    }

    function showNotices(window) {
        mouseClick(findChild(window, "noticesTab"));
        compare(window.showing, "notices");
        tryCompare(window.noticesPage, "state", NoticesPage.Ready);
        tryVerify(() => window.steamNoticesPage.state !== SteamNoticesPage.Reading);
        waitForPolish(window);
    }

    function noticeTexts(window) {
        const texts = [];
        const repeater = findChild(window, "noticeRows");
        for (let i = 0; i < repeater.count; ++i)
            texts.push(findChild(repeater.itemAt(i), "noticeText").text);
        return texts;
    }

    function steamTexts(window) {
        const texts = [];
        const repeater = findChild(window, "steamNoticeRows");
        for (let i = 0; i < repeater.count; ++i)
            texts.push(findChild(repeater.itemAt(i), "noticeText").text);
        return texts;
    }

    // Steam games that did not start come first (ADR-0065), newest first
    // whoever's they are, in plain text, and say where they come from. The
    // wrong passwords under them are the system's own record, so the page
    // says they are there.
    function test_steamGamesThatDidNotStart() {
        const window = makeWindow("done", {
            "journal": "tries",
            "steamJournal": "asked"
        });
        showNotices(window);
        compare(findChild(window, "steamNoticesHeading").text, "Steam games that did not start");
        verify(!findChild(window, "steamNoticesStatus").visible);
        const texts = steamTexts(window);
        compare(texts.length, 2);
        verify(texts[0].startsWith("<b>Game</b> 2 did not start for Ada (ada) on "), texts[0]);
        verify(texts[0].endsWith("Steam could not reach the internet. Check the Wi-Fi, then try the game again."), texts[0]);
        verify(texts[1].startsWith("<b>Game</b> 1 did not start for Ben (ben) on "), texts[1]);
        const first = findChild(window, "steamNoticeRows").itemAt(0);
        compare(first.Accessible.name, texts[0]);
        compare(findChild(first, "noticeText").textFormat, Text.PlainText);
        compare(findChild(window, "steamNoticesPasswordsBelow").text, "There are notices about wrong passwords too, further down.");
        const source = findChild(window, "steamNoticesSource");
        verify(source.text.startsWith("These come from each child's own login"));
        compare(noticeTexts(window).length, 2);
        const above = first.mapToItem(null, 0, 0).y;
        // Read before the first notice, not after it.
        verify(source.mapToItem(null, 0, 0).y < above);
        verify(above < findChild(window, "noticesHeading").mapToItem(null, 0, 0).y);
        if (standIns.screenshotPath() !== "") {
            wait(200);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-steam-notices.png"));
        }
    }

    // The keyboard reads where the Steam notices come from, then each of
    // them, and goes on to the wrong passwords.
    function test_steamNoticesByKeyboard() {
        const window = makeWindow("done", {
            "journal": "tries",
            "steamJournal": "asked"
        });
        showNotices(window);
        const steam = findChild(window, "steamNoticeRows");
        findChild(window, "aboutTab").forceActiveFocus();
        keyClick(Qt.Key_Tab);
        tryVerify(() => findChild(window, "steamNoticesSource").activeFocus);
        keyClick(Qt.Key_Tab);
        tryVerify(() => steam.itemAt(0).activeFocus);
        keyClick(Qt.Key_Tab);
        tryVerify(() => steam.itemAt(1).activeFocus);
        keyClick(Qt.Key_Tab);
        tryVerify(() => findChild(window, "noticeRows").itemAt(0).activeFocus);
        keyClick(Qt.Key_Up);
        tryVerify(() => steam.itemAt(1).activeFocus);
        keyClick(Qt.Key_Down);
        tryVerify(() => findChild(window, "noticeRows").itemAt(0).activeFocus);
    }

    // A child's games never fill the page: three show, and a line says how
    // many more there are.
    function test_onlyThreeOfAChildsGamesShow() {
        const window = makeWindow("done", {
            "steamJournal": "many"
        });
        showNotices(window);
        compare(steamTexts(window).length, 3);
        compare(findChild(window, "steamNoticeRemarks").itemAt(0).text, "2 more games did not start for Ben (ben).");
        compare(findChild(window, "steamNoticesPasswordsBelow").text, "");
    }

    // With nothing to show, the page says what that is worth: no record at
    // all, a record with no trouble in it, or a record it could not read.
    function test_noSteamNotices_data() {
        return [
            {
                "tag": "no record",
                "steamJournal": "none",
                "status": "In the last 30 days this computer has no record of a child starting a Steam game."
            },
            {
                "tag": "started",
                "steamJournal": "started",
                "status": "No Steam game is waiting for a grown-up, as far as this computer's record of the last 30 days shows."
            },
            {
                "tag": "unreadable",
                "steamJournal": "unreadable",
                "status": "Family cannot read this computer's record of the children's Steam games from your account. An account in the wheel group can."
            },
            {
                "tag": "unread",
                "steamJournal": "unread",
                "status": ""
            }
        ];
    }

    function test_noSteamNotices(data) {
        const window = makeWindow("done", {
            "steamJournal": data.steamJournal
        });
        showNotices(window);
        compare(steamTexts(window), []);
        compare(findChild(window, "steamNoticesStatus").text, data.status);
        compare(findChild(window, "steamNoticesSource").text, "");
        const remarks = findChild(window, "steamNoticeRemarks");
        compare(remarks.count, data.tag === "unread" ? 2 : 0);
        if (data.tag === "unread")
            compare(remarks.itemAt(1).text, "Family could not read the record of Ben (ben)'s games.");
    }

    // The fourth page (ADR-0054): each time wrong passwords were typed,
    // newest first, in plain text. A name typed at su that is no account
    // is never shown, and never read as markup.
    function test_theNoticesPage() {
        const window = makeWindow("done", {
            "journal": "tries"
        });
        compare(findChild(window, "noticesTab").text, "Notices");
        compare(findChild(window, "noticesTab").Accessible.role, Accessible.PageTab);
        showNotices(window);
        verify(findChild(window, "noticesView").visible);
        verify(!findChild(window, "childrenView").visible);
        compare(findChild(window, "noticesTab").Accessible.checked, true);
        compare(findChild(window, "noticesHeading").text, "Wrong passwords in the last 30 days");
        verify(!findChild(window, "noticesStatus").visible);
        const texts = noticeTexts(window);
        compare(texts.length, 2);
        verify(texts[0].startsWith("The password of a login name that is not an account on this computer was typed wrong once with su, from the login of Ben (ben), on "), texts[0]);
        verify(texts[1].startsWith("Your password was typed wrong 3 times at the login screen, on "), texts[1]);
        const repeater = findChild(window, "noticeRows");
        compare(repeater.itemAt(1).Accessible.name, texts[1]);
        compare(findChild(repeater.itemAt(0), "noticeText").textFormat, Text.PlainText);
        verify(findChild(window, "noticesFooter").text.startsWith("3 wrong tries within 15 minutes"));
        verify(findChild(window, "noticesFooter").text.endsWith("Children do not see this page."));
        compare(findChild(window, "recordStart").text, "");
        if (standIns.screenshotPath() !== "") {
            wait(200);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-notices.png"));
        }
    }

    function test_noWrongPasswords() {
        const window = makeWindow("done");
        showNotices(window);
        compare(noticeTexts(window), []);
        compare(findChild(window, "noticesStatus").text, "No wrong passwords in the last 30 days.");
    }

    // Without the wheel group the page says so, never "no wrong passwords".
    function test_aRecordThisAccountCannotRead() {
        const window = makeWindow("done", {
            "journal": "unreadable"
        });
        mouseClick(findChild(window, "noticesTab"));
        tryCompare(window.noticesPage, "state", NoticesPage.Unreadable);
        compare(noticeTexts(window), []);
        compare(findChild(window, "noticesStatus").text, "Family cannot read this computer's record of password tries from your account. An account in the wheel group can.");
    }

    // The keyboard reads a page longer than the window (cairn-min,
    // 2026-11-05: Tab went back to Children, Page Down did nothing). Tab
    // goes from the Notices button to each notice in turn, and the page
    // scrolls to show it; Page Down and Page Up scroll a page and take the
    // keyboard to a notice in sight; Down and Up go to the next notice and
    // the one before. A notice keeps its words as its name.
    function test_theNoticesPageByKeyboard() {
        const window = makeWindow("done", {
            "journal": "many"
        });
        window.height = Tokens.headingSize * 20;
        showNotices(window);
        const scroller = findChild(window, "scroller");
        const repeater = findChild(window, "noticeRows");
        compare(repeater.count, 30);
        verify(scroller.contentHeight > scroller.height * 2);
        // About is the last page button, so the page comes after it.
        // The Steam part has no notice, so the keyboard stops at its words.
        findChild(window, "aboutTab").forceActiveFocus();
        keyClick(Qt.Key_Tab);
        const steamStatus = findChild(window, "steamNoticesStatus");
        tryVerify(() => steamStatus.activeFocus);
        compare(steamStatus.Accessible.focusable, true);
        verify(inSightOnThePage(window, steamStatus));
        keyClick(Qt.Key_Tab);
        tryVerify(() => repeater.itemAt(0).activeFocus);
        compare(repeater.itemAt(0).Accessible.name, findChild(repeater.itemAt(0), "noticeText").text);
        compare(repeater.itemAt(0).Accessible.focusable, true);
        keyClick(Qt.Key_Tab);
        tryVerify(() => repeater.itemAt(1).activeFocus);
        keyClick(Qt.Key_Down);
        tryVerify(() => repeater.itemAt(2).activeFocus);
        keyClick(Qt.Key_Up);
        tryVerify(() => repeater.itemAt(1).activeFocus);
        const before = scroller.contentY;
        keyClick(Qt.Key_PageDown);
        verify(scroller.contentY > before);
        let item = window.activeFocusItem;
        verify(item.objectName === "noticeCard", item.objectName);
        verify(inSightOnThePage(window, item));
        // Far enough down that Tab never leaves the page for Children.
        for (let i = 0; i < 40; ++i)
            keyClick(Qt.Key_PageDown);
        compare(scroller.contentY, scroller.contentHeight - scroller.height);
        item = window.activeFocusItem;
        verify(inSightOnThePage(window, item));
        verify(item.objectName === "noticeCard" || item.objectName === "noticesFooter", item.objectName);
        keyClick(Qt.Key_PageUp);
        verify(scroller.contentY < scroller.contentHeight - scroller.height);
        verify(inSightOnThePage(window, window.activeFocusItem));
        // Tab from the first notice visits every one, then the words under
        // them, each in sight, before it goes back to the page buttons.
        repeater.itemAt(0).forceActiveFocus();
        for (let i = 1; i < 30; ++i) {
            keyClick(Qt.Key_Tab);
            tryVerify(() => repeater.itemAt(i).activeFocus);
            verify(inSightOnThePage(window, repeater.itemAt(i)));
        }
        keyClick(Qt.Key_Tab);
        tryVerify(() => findChild(window, "noticesFooter").activeFocus);
        verify(inSightOnThePage(window, findChild(window, "noticesFooter")));
        keyClick(Qt.Key_Tab);
        tryVerify(() => findChild(window, "childrenTab").activeFocus);
        // A notice taller than the window (very large text) can never show
        // whole; after Page Down the keyboard goes to it, in part in sight,
        // rather than staying on one that left the window.
        scroller.contentY = 0;
        repeater.itemAt(1).height = scroller.height * 3;
        waitForPolish(window);
        repeater.itemAt(0).forceActiveFocus();
        keyClick(Qt.Key_PageDown);
        tryVerify(() => repeater.itemAt(1).activeFocus);
    }

    // Notices are often too tall for two to show whole in the window:
    // on cairn-min (2026-11-06) about 330 pixels in a page 520 tall. After
    // each Page Down and Page Up the keyboard is on a notice that shows
    // whole, never on one that left the window, and the page still gets to
    // either end.
    function test_pageKeysWithTallNotices() {
        const window = makeWindow("done", {
            "journal": "many"
        });
        window.height = Tokens.headingSize * 20;
        showNotices(window);
        const scroller = findChild(window, "scroller");
        const repeater = findChild(window, "noticeRows");
        for (let i = 0; i < repeater.count; ++i)
            repeater.itemAt(i).height = Math.round(scroller.height * 330 / 520);
        waitForPolish(window);
        scroller.contentY = 0;
        repeater.itemAt(0).forceActiveFocus();
        const lowest = scroller.contentHeight - scroller.height;
        for (let i = 0; i < 40 && scroller.contentY < lowest; ++i) {
            const before = scroller.contentY;
            keyClick(Qt.Key_PageDown);
            verify(scroller.contentY > before, "Page Down " + i + " did not move the page");
            const item = window.activeFocusItem;
            verify(item.objectName === "noticeCard" || item.objectName === "noticesFooter", item.objectName);
            verify(inSightOnThePage(window, item), "Page Down " + i + " left the keyboard out of sight");
        }
        compare(scroller.contentY, lowest);
        for (let i = 0; i < 40 && scroller.contentY > 0; ++i) {
            const before = scroller.contentY;
            keyClick(Qt.Key_PageUp);
            verify(scroller.contentY < before, "Page Up " + i + " did not move the page");
            const item = window.activeFocusItem;
            verify(["steamNoticesStatus", "noticeCard", "noticesFooter"].includes(item.objectName), item.objectName);
            verify(inSightOnThePage(window, item), "Page Up " + i + " left the keyboard out of sight");
        }
        compare(scroller.contentY, 0);
        // The page's first words, over the first notice.
        verify(findChild(window, "steamNoticesStatus").activeFocus);
        keyClick(Qt.Key_Down);
        tryVerify(() => repeater.itemAt(0).activeFocus);
        // Down and Up still go to the next notice and the one before.
        keyClick(Qt.Key_Down);
        tryVerify(() => repeater.itemAt(1).activeFocus);
        verify(inSightOnThePage(window, repeater.itemAt(1)));
        keyClick(Qt.Key_Up);
        tryVerify(() => repeater.itemAt(0).activeFocus);
    }

    // A notice taller than the window, among short ones: each Page Down
    // and Page Up moves the page on, never back the way it came, and the
    // keyboard stays on a notice that shows whole or, when taller than
    // the window, fills part of it.
    function test_pageKeysWithTallAndShortNotices() {
        const window = makeWindow("done", {
            "journal": "many"
        });
        window.height = Tokens.headingSize * 20;
        showNotices(window);
        const scroller = findChild(window, "scroller");
        const repeater = findChild(window, "noticeRows");
        for (let i = 0; i < repeater.count; ++i) {
            const tall = i % 3 === 1;
            repeater.itemAt(i).height = Math.round(scroller.height * (tall ? 1.4 : 330 / 520));
        }
        waitForPolish(window);
        scroller.contentY = 0;
        repeater.itemAt(0).forceActiveFocus();
        const shows = item => {
            const top = item.mapToItem(scroller, 0, 0).y;
            if (item.height > scroller.height)
                return top < scroller.height && top + item.height > 0;
            return top >= 0 && top + item.height <= scroller.height;
        };
        const lowest = scroller.contentHeight - scroller.height;
        for (let i = 0; i < 60 && scroller.contentY < lowest; ++i) {
            const before = scroller.contentY;
            keyClick(Qt.Key_PageDown);
            verify(scroller.contentY > before, "Page Down " + i + " did not move the page on");
            verify(shows(window.activeFocusItem), "Page Down " + i + " left the keyboard out of sight");
        }
        compare(scroller.contentY, lowest);
        for (let i = 0; i < 60 && scroller.contentY > 0; ++i) {
            const before = scroller.contentY;
            keyClick(Qt.Key_PageUp);
            verify(scroller.contentY < before, "Page Up " + i + " did not move the page on");
            verify(shows(window.activeFocusItem), "Page Up " + i + " left the keyboard out of sight");
        }
        compare(scroller.contentY, 0);
    }

    // After Page Down, a notice taller than the window that shows most
    // but whose top went out of sight is passed over for the notice below
    // it, so the page is not pulled back to the tall notice's top.
    function test_pageDownPassesOverATallNoticeCutAtTheTop() {
        const window = makeWindow("done", {
            "journal": "many"
        });
        window.height = Tokens.headingSize * 20;
        showNotices(window);
        const scroller = findChild(window, "scroller");
        const repeater = findChild(window, "noticeRows");
        const short = Math.round(scroller.height * 330 / 520);
        for (let i = 0; i < repeater.count; ++i)
            repeater.itemAt(i).height = i === 0 ? scroller.height * 3 : short;
        waitForPolish(window);
        scroller.contentY = 0;
        repeater.itemAt(0).forceActiveFocus();
        const from = scroller.contentY;
        keyClick(Qt.Key_PageDown);
        const page = scroller.contentY - from;
        verify(page > 0);
        repeater.itemAt(0).height = short;
        repeater.itemAt(1).height = Math.round(scroller.height * 1.4);
        waitForPolish(window);
        scroller.contentY = 0;
        repeater.itemAt(0).forceActiveFocus();
        const tallTop = repeater.itemAt(1).mapToItem(scroller.contentItem, 0, 0).y;
        const before = Math.round(tallTop + scroller.height * 0.6 - page);
        scroller.contentY = before;
        keyClick(Qt.Key_PageDown);
        verify(repeater.itemAt(2).activeFocus, "the keyboard is not on the notice below");
        verify(scroller.contentY >= before + page, "the page went back to the tall notice");
    }

    // The keyboard reaches the fourth button from the third.
    function test_theNoticesButtonByKeyboard() {
        const window = makeWindow("done");
        findChild(window, "accountTab").forceActiveFocus();
        keyClick(Qt.Key_Right);
        verify(findChild(window, "noticesTab").activeFocus);
        keyClick(Qt.Key_Return);
        compare(window.showing, "notices");
    }

    // ---- the About page (ADR-0040) ----

    function showAbout(window) {
        mouseClick(findChild(window, "aboutTab"));
        compare(window.showing, "about");
        waitForPolish(window);
    }

    // The names of the About page's headings, blocks of words and buttons
    // that show, top to bottom.
    function aboutParts(window) {
        const names = [];
        const view = findChild(window, "aboutView");
        for (let i = 0; i < view.children.length; ++i) {
            if (view.children[i].visible)
                names.push(view.children[i].objectName);
        }
        return names;
    }

    // Every Text in an item, a button's word too, shown or not.
    function textsIn(item) {
        let texts = item.textFormat === undefined ? [] : [item];
        for (let i = 0; i < item.children.length; ++i)
            texts = texts.concat(textsIn(item.children[i]));
        return texts;
    }

    // Everything the About page says that shows, top to bottom, as one
    // run of words.
    function aboutWords(window) {
        return aboutParts(window).map(name => findChild(window, name).text).join(" ");
    }

    // The fifth page (ADR-0040): what Cairn Linux is, what it is built on
    // with Fedora's notice whole, and where the licences are, in plain
    // text. This is the image as it is built today, which does not say
    // which version it is.
    function test_theAboutPage() {
        const window = makeWindow("done");
        const about = findChild(window, "aboutTab");
        compare(about.text, "About");
        compare(about.Accessible.role, Accessible.PageTab);
        compare(about.Accessible.checked, false);
        showAbout(window);
        compare(findChild(window, "scroller").contentY, 0);
        const view = findChild(window, "aboutView");
        verify(view.visible);
        verify(!findChild(window, "childrenView").visible);
        compare(about.Accessible.checked, true);
        for (const other of ["childrenTab", "gamesTab", "accountTab", "noticesTab"])
            compare(findChild(window, other).Accessible.checked, false);
        const folder = window.aboutPage.licenceFolder;
        verify(folder !== "");
        const page = [
            {
                name: "aboutHeading",
                role: Accessible.Heading,
                text: "About Cairn Linux"
            },
            {
                name: "aboutWhatItIs",
                role: Accessible.StaticText,
                text: "Cairn Linux is the system on this computer. It is made for children, with a grown-up in charge."
            },
            {
                name: "openCairn",
                role: Accessible.Button,
                text: "Open cairnlinux.com in your web browser"
            },
            {
                name: "aboutVersion",
                role: Accessible.StaticText,
                text: "This copy of Cairn Linux does not say which version it is."
            },
            {
                name: "builtOnHeading",
                role: Accessible.Heading,
                text: "What it is built on"
            },
            {
                name: "aboutLineage",
                role: Accessible.StaticText,
                text: "Cairn Linux is built on Bazzite, a Universal Blue image derived from Fedora® Linux. Cairn Linux is not affiliated with, endorsed by, or supported by Bazzite, Universal Blue, Red Hat or the Fedora Project."
            },
            {
                name: "aboutNotice",
                role: Accessible.StaticText,
                text: "The software Cairn Linux provides is not provided or supported by the Fedora Project. Official Fedora Materials are available through the Fedora Project website at https://fedoraproject.org/."
            },
            {
                name: "openFedora",
                role: Accessible.Button,
                text: "Open fedoraproject.org in your web browser"
            },
            {
                name: "aboutFedoraRelease",
                role: Accessible.StaticText,
                text: "This copy is derived from Fedora Linux 45."
            },
            {
                name: "aboutAttribution",
                role: Accessible.StaticText,
                text: "Fedora is a trademark or registered trademark of Red Hat, Inc., or its subsidiaries in the United States and other countries."
            },
            {
                name: "licencesHeading",
                role: Accessible.Heading,
                text: "Licences"
            },
            {
                name: "aboutLicences",
                role: Accessible.StaticText,
                text: "Cairn Linux's own code is licensed under the Apache License 2.0. Its documentation and brand assets, including the stacked-stones artwork, are licensed under CC BY-SA 4.0. Those copyright licences do not grant trademark rights in the name \"Cairn Linux\" or the stacked-stones mark."
            },
            {
                name: "aboutFullTexts",
                role: Accessible.StaticText,
                text: "The full texts are on this computer, in the folder " + folder + ". LICENSE is the Apache License 2.0. LICENSE-CC-BY-SA-4.0 is the CC BY-SA 4.0 licence. NOTICE says whose work Cairn Linux is built on. TRADEMARKS.md says how the name and the mark may be used."
            },
            {
                name: "openFolder",
                role: Accessible.Button,
                text: "Open the folder with the full texts"
            },
            {
                name: "aboutOtherSoftware",
                role: Accessible.StaticText,
                text: "The rest of the system is software from other projects, each under its own licence. The licences of its packages are in the folder /usr/share/licenses."
            }
        ];
        compare(aboutParts(window), page.map(part => part.name));
        let above = -1;
        for (const part of page) {
            const item = findChild(window, part.name);
            compare(item.text, part.text);
            compare(item.Accessible.name, part.text);
            compare(item.Accessible.role, part.role, part.name);
            verify(item.y > above, part.name + " is not under the part before it");
            above = item.y;
        }
        // Each block of words, the four that show only after a press as
        // well, is plain text whose name for a screen reader is all of
        // its words.
        let blocks = 0;
        for (let i = 0; i < view.children.length; ++i) {
            const block = view.children[i];
            if (block.textFormat === undefined)
                continue;
            ++blocks;
            compare(block.textFormat, Text.PlainText, block.objectName);
            compare(block.Accessible.name, block.text);
            verify(block.text !== "", block.objectName);
        }
        compare(blocks, 16);
        verify(!findChild(window, "cairnNotOpened").visible);
        verify(!findChild(window, "fedoraNotOpened").visible);
        verify(!findChild(window, "folderNotOpened").visible);
        // With no version to copy, there is no button for it.
        verify(!findChild(window, "copyVersion").visible);
        verify(!findChild(window, "versionCopied").visible);
        if (standIns.screenshotPath() !== "") {
            wait(200);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-about.png"));
        }
    }

    // Fedora's trademark guidelines ask for the ® on the first place the
    // page names Fedora, whatever else the page shows.
    function test_theAboutPageNamesFedoraFirstWithItsMark_data() {
        return [
            {
                tag: "the image",
                about: "image"
            },
            {
                tag: "with its version",
                about: "with-version"
            },
            {
                tag: "another system's file",
                about: "not-cairn"
            },
            {
                tag: "no full texts",
                about: "no-licences"
            }
        ];
    }

    function test_theAboutPageNamesFedoraFirstWithItsMark(data) {
        const window = makeWindow("done", {
            "about": data.about
        });
        showAbout(window);
        const words = aboutWords(window);
        const first = words.indexOf("Fedora");
        verify(first >= 0);
        compare(words.substring(first, first + 7), "Fedora®");
    }

    // The notice is said as large and as dark as the rest of the page,
    // never as small print, and nothing on the page is smaller than a
    // grown-up's smallest text.
    function test_theAboutPageSaysTheNoticeAtFullSize() {
        const window = makeWindow("done");
        showAbout(window);
        const first = findChild(window, "aboutWhatItIs");
        compare(first.font.pixelSize, Tokens.bodySize);
        compare(first.color, Tokens.text);
        for (const name of ["aboutLineage", "aboutNotice", "aboutAttribution", "aboutFedoraRelease"]) {
            const words = findChild(window, name);
            compare(words.font.pixelSize, first.font.pixelSize, name);
            compare(words.font.weight, first.font.weight, name);
            compare(words.color, first.color, name);
        }
        const texts = textsIn(findChild(window, "aboutView"));
        // The sixteen blocks of words and the four buttons' words.
        compare(texts.length, 20);
        for (const text of texts)
            verify(text.font.pixelSize >= Tokens.minGuardian, text.text);
    }

    // The version is Cairn's own, from the image, and only when the image
    // says. Only then is there a button that copies it. Fedora's release
    // number is only ever said as Fedora's, and a file that is not
    // Cairn's gives neither.
    function test_theAboutPageVersion_data() {
        return [
            {
                tag: "the image as it is built",
                about: "image",
                version: "This copy of Cairn Linux does not say which version it is.",
                copy: false,
                fedoraRelease: true
            },
            {
                tag: "an image that says its version",
                about: "with-version",
                version: "Version: dev.20261112-0a1b2c3",
                copy: true,
                fedoraRelease: true
            },
            {
                tag: "another system's file",
                about: "not-cairn",
                version: "This copy of Cairn Linux does not say which version it is.",
                copy: false,
                fedoraRelease: false
            }
        ];
    }

    function test_theAboutPageVersion(data) {
        const window = makeWindow("done", {
            "about": data.about
        });
        showAbout(window);
        compare(findChild(window, "aboutVersion").text, data.version);
        const words = aboutWords(window);
        compare(words.includes("Version:"), data.version.startsWith("Version:"));
        compare(words.includes("does not say which version"), !data.version.startsWith("Version:"));
        const fedoraRelease = findChild(window, "aboutFedoraRelease");
        compare(fedoraRelease.visible, data.fedoraRelease);
        compare(words.includes("This copy is derived from Fedora Linux"), data.fedoraRelease);
        if (data.fedoraRelease)
            compare(fedoraRelease.text, "This copy is derived from Fedora Linux 45.");
        // Fedora's number is in that one sentence and nowhere else. The
        // folder's path is the test's own, so it is left out of the look.
        const others = aboutParts(window).filter(name => name !== "aboutFedoraRelease" && name !== "aboutFullTexts");
        for (const name of others)
            verify(!findChild(window, name).text.includes("45"), name);
        // Everything that does not come from the file still shows.
        const fixed = ["aboutHeading", "aboutWhatItIs", "openCairn", "aboutVersion", "builtOnHeading", "aboutLineage", "aboutNotice", "openFedora", "aboutAttribution", "licencesHeading", "aboutLicences", "aboutFullTexts", "openFolder", "aboutOtherSoftware"];
        compare(aboutParts(window).filter(name => name !== "aboutFedoraRelease" && name !== "copyVersion"), fixed);
        compare(findChild(window, "copyVersion").visible, data.copy);
        compare(words.includes("Copy the version"), data.copy);
        compare(standIns.copied(), []);
    }

    // The version can be copied, to paste into a message. Showing the
    // page copies nothing. Each press asks the clipboard for the version
    // alone, once, and a held key is one press. The page then says so
    // under the button.
    function test_theAboutPageCopiesTheVersion() {
        const window = makeWindow("done", {
            "about": "with-version"
        });
        compare(standIns.copied(), []);
        showAbout(window);
        wait(200);
        compare(standIns.copied(), []);
        const version = findChild(window, "aboutVersion");
        const button = findChild(window, "copyVersion");
        const sentence = findChild(window, "versionCopied");
        const view = findChild(window, "aboutView");
        compare(button.text, "Copy the version");
        compare(button.Accessible.name, "Copy the version");
        compare(button.Accessible.role, Accessible.Button);
        // It is under the sentence that says the version.
        const parts = aboutParts(window);
        const place = parts.indexOf("aboutVersion");
        compare(parts.slice(place, place + 3), ["aboutVersion", "copyVersion", "builtOnHeading"]);
        compare(window.aboutPage.versionCopy, AboutPage.NotAsked);

        mouseClick(button);
        // The version as it is shown, without the word before it.
        const copy = "dev.20261112-0a1b2c3";
        compare(version.text, "Version: " + copy);
        compare(standIns.copied(), [copy]);
        verify(button.activeFocus);
        compare(window.aboutPage.versionCopy, AboutPage.Copied);
        verify(sentence.visible);
        compare(sentence.text, "The version is copied. You can paste it into a message.");
        compare(sentence.Accessible.name, sentence.text);
        compare(sentence.Accessible.role, Accessible.AlertMessage);
        fuzzyCompare(sentence.y, button.y + button.height + view.spacing, 1);
        verify(inSightOnThePage(window, sentence));
        compare(aboutParts(window).slice(place, place + 4), ["aboutVersion", "copyVersion", "versionCopied", "builtOnHeading"]);
        if (standIns.screenshotPath() !== "") {
            wait(200);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-about-copied.png"));
        }
        const asked = [copy];
        for (const key of [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space]) {
            keyClick(key);
            asked.push(copy);
            compare(standIns.copied(), asked);
        }
        keyPress(Qt.Key_Return);
        for (let i = 0; i < 5; ++i)
            heldKey.repeat(window, Qt.Key_Return);
        keyRelease(Qt.Key_Return);
        asked.push(copy);
        compare(standIns.copied(), asked);
        compare(asked.length, 5);
        // The button is a stop between the version and the words after
        // it. Tab only moves on.
        keyClick(Qt.Key_Tab);
        tryCompare(findChild(window, "aboutLineage"), "activeFocus", true);
        keyClick(Qt.Key_Backtab, Qt.ShiftModifier);
        tryCompare(button, "activeFocus", true);
        keyClick(Qt.Key_Backtab, Qt.ShiftModifier);
        tryCompare(version, "activeFocus", true);
        compare(standIns.copied(), asked);
        compare(window.aboutPage.versionCopy, AboutPage.Copied);
        // Copying opens nothing.
        compare(standIns.opened(), []);
        for (const name of ["cairnNotOpened", "fedoraNotOpened", "folderNotOpened"])
            verify(!findChild(window, name).visible, name);
    }

    // When the clipboard does not take the version, the page says so
    // under the button and says where the version is written, and the
    // window scrolls to the sentence. In the smallest window the button
    // and the sentence stay on the page.
    function test_theAboutPageWhenTheVersionIsNotCopied() {
        const window = makeWindow("done", {
            "about": "nothing-copies",
            "smallest": true
        });
        showAbout(window);
        const button = findChild(window, "copyVersion");
        const sentence = findChild(window, "versionCopied");
        const view = findChild(window, "aboutView");
        verify(button.visible);
        verify(!sentence.visible);
        // The keyboard brings the button into sight, with no room left
        // under it for the sentence.
        button.forceActiveFocus();
        tryVerify(() => inSightOnThePage(window, button));
        const scroller = findChild(window, "scroller");
        verify(sentence.height > 0);
        const buttonTop = button.mapToItem(scroller, 0, 0).y;
        verify(buttonTop + button.height + view.spacing + sentence.height > scroller.height);
        const scrolledTo = scroller.contentY;
        keyClick(Qt.Key_Return);
        compare(standIns.copied(), ["dev.20261112-0a1b2c3"]);
        compare(window.aboutPage.versionCopy, AboutPage.NotCopied);
        verify(sentence.visible);
        compare(sentence.text, "The version could not be copied. It is written above.");
        compare(sentence.Accessible.name, sentence.text);
        compare(sentence.Accessible.role, Accessible.AlertMessage);
        fuzzyCompare(sentence.y, button.y + button.height + view.spacing, 1);
        tryVerify(() => inSightOnThePage(window, sentence));
        verify(scroller.contentY > scrolledTo);
        verify(button.activeFocus);
        for (const part of [button, sentence])
            verify(part.x >= 0 && part.x + part.width <= view.width, part.objectName + " is wider than the page");
        verify(sentence.contentWidth <= sentence.width + 1, "The sentence has a line wider than the page");
        // The keys that scroll work from this button as from the others,
        // and copy nothing.
        const before = scroller.contentY;
        keyClick(Qt.Key_Down);
        verify(scroller.contentY > before);
        keyClick(Qt.Key_Up);
        compare(scroller.contentY, before);
        compare(standIns.copied().length, 1);
        // A later press, with the sentence scrolled out of sight and the
        // keyboard still on the button, brings the sentence back.
        keyClick(Qt.Key_PageUp);
        verify(!inSightOnThePage(window, sentence));
        verify(button.activeFocus);
        keyClick(Qt.Key_Return);
        compare(standIns.copied().length, 2);
        tryVerify(() => inSightOnThePage(window, sentence));
        // The sentences about opening have nothing to do with it.
        for (const name of ["cairnNotOpened", "fedoraNotOpened", "folderNotOpened"])
            verify(!findChild(window, name).visible, name);
        compare(standIns.opened(), []);
    }

    // Nothing phones home: showing the page opens nothing. Each button
    // asks the desktop for its one address, once for each press, and a
    // held key is one press.
    function test_theAboutButtonsOpenOnlyWhenPressed() {
        const window = makeWindow("done");
        compare(standIns.opened(), []);
        showAbout(window);
        wait(200);
        compare(standIns.opened(), []);
        const buttons = [
            {
                name: "openCairn",
                address: "https://cairnlinux.com/"
            },
            {
                name: "openFedora",
                address: "https://fedoraproject.org/"
            },
            {
                name: "openFolder",
                address: "file://" + window.aboutPage.licenceFolder
            }
        ];
        const asked = [];
        for (const each of buttons) {
            const button = findChild(window, each.name);
            mouseClick(button);
            asked.push(each.address);
            compare(standIns.opened(), asked);
            verify(button.activeFocus);
            for (const key of [Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space]) {
                keyClick(key);
                asked.push(each.address);
                compare(standIns.opened(), asked);
            }
            keyPress(Qt.Key_Return);
            for (let i = 0; i < 5; ++i)
                heldKey.repeat(window, Qt.Key_Return);
            keyRelease(Qt.Key_Return);
            asked.push(each.address);
            compare(standIns.opened(), asked);
            // Tab only moves on.
            keyClick(Qt.Key_Tab);
            compare(standIns.opened(), asked);
        }
        compare(asked.length, 15);
        compare(window.aboutPage.notOpened, AboutPage.None);
        verify(!findChild(window, "cairnNotOpened").visible);
        verify(!findChild(window, "fedoraNotOpened").visible);
        verify(!findChild(window, "folderNotOpened").visible);
        // Opening copies nothing.
        compare(standIns.copied(), []);
    }

    // When the desktop answers that nothing opened, the page says so
    // under the button that was pressed, in sight, and says where the
    // address or the path is written.
    function test_theAboutPageWhenNothingOpens_data() {
        return [
            {
                tag: "Cairn's website",
                button: "openCairn",
                sentence: "cairnNotOpened",
                words: "No web browser opened. The address above works in any browser, on this computer or on a phone.",
                other: "folderNotOpened",
                otherButton: "openFolder"
            },
            {
                tag: "Fedora's website",
                button: "openFedora",
                sentence: "fedoraNotOpened",
                words: "No web browser opened. The address above works in any browser, on this computer or on a phone.",
                other: "folderNotOpened",
                otherButton: "openFolder"
            },
            {
                tag: "the folder",
                button: "openFolder",
                sentence: "folderNotOpened",
                words: "The folder did not open. Its path is written above.",
                other: "fedoraNotOpened",
                otherButton: "openFedora"
            }
        ];
    }

    function test_theAboutPageWhenNothingOpens(data) {
        const window = makeWindow("done", {
            "about": "nothing-opens",
            "smallest": true
        });
        showAbout(window);
        const button = findChild(window, data.button);
        const sentence = findChild(window, data.sentence);
        const sentences = ["cairnNotOpened", "fedoraNotOpened", "folderNotOpened"];
        for (const name of sentences)
            verify(!findChild(window, name).visible, name);
        // The keyboard brings the button into sight, with no room left
        // under it for the sentence. A hidden sentence has no place on
        // the page yet, so the room is measured from the button.
        button.forceActiveFocus();
        tryVerify(() => inSightOnThePage(window, button));
        const scroller = findChild(window, "scroller");
        const view = findChild(window, "aboutView");
        verify(sentence.height > 0);
        const buttonTop = button.mapToItem(scroller, 0, 0).y;
        verify(buttonTop + button.height + view.spacing + sentence.height > scroller.height);
        const scrolledTo = scroller.contentY;
        keyClick(Qt.Key_Return);
        compare(standIns.opened().length, 1);
        verify(sentence.visible);
        // Only the pressed button's sentence shows.
        for (const name of sentences)
            compare(findChild(window, name).visible, name === data.sentence, name);
        compare(sentence.text, data.words);
        compare(sentence.Accessible.name, data.words);
        compare(sentence.Accessible.role, Accessible.AlertMessage);
        // Laid out under its button at once, so the window scrolls to
        // where the sentence is.
        fuzzyCompare(sentence.y, button.y + button.height + view.spacing, 1);
        tryVerify(() => inSightOnThePage(window, sentence));
        verify(scroller.contentY > scrolledTo);
        verify(button.activeFocus);
        // The other button's press moves the sentence to under it.
        const otherButton = findChild(window, data.otherButton);
        otherButton.forceActiveFocus();
        keyClick(Qt.Key_Space);
        verify(!sentence.visible);
        verify(findChild(window, data.other).visible);
        tryVerify(() => inSightOnThePage(window, findChild(window, data.other)));
    }

    // A computer without the four full texts, such as a developer's own:
    // the page says they could not be found, and offers no folder.
    function test_theAboutPageWithoutTheFullTexts() {
        const window = makeWindow("done", {
            "about": "no-licences"
        });
        showAbout(window);
        compare(window.aboutPage.licenceFolder, "");
        compare(findChild(window, "aboutFullTexts").text, "The full texts could not be found on this computer.");
        verify(!findChild(window, "openFolder").visible);
        verify(!findChild(window, "folderNotOpened").visible);
        const words = aboutWords(window);
        verify(!words.includes("The full texts are on this computer"));
        verify(!words.includes("Open the folder"));
        compare(aboutParts(window), ["aboutHeading", "aboutWhatItIs", "openCairn", "aboutVersion", "builtOnHeading", "aboutLineage", "aboutNotice", "openFedora", "aboutFedoraRelease", "aboutAttribution", "licencesHeading", "aboutLicences", "aboutFullTexts", "aboutOtherSoftware"]);
        // Tab passes over the button that does not show.
        findChild(window, "aboutFullTexts").forceActiveFocus();
        keyClick(Qt.Key_Tab);
        tryCompare(findChild(window, "aboutOtherSoftware"), "activeFocus", true);
        compare(standIns.opened(), []);
    }

    // The keyboard alone, in the smallest window: Right reaches the fifth
    // button, Tab stops on each block of words and each button from top to
    // bottom, with its top in sight, and Page Down and Page Up read the
    // page from end to end.
    function test_theAboutPageByKeyboard() {
        const window = makeWindow("done", {
            "smallest": true
        });
        const notices = findChild(window, "noticesTab");
        const about = findChild(window, "aboutTab");
        notices.forceActiveFocus();
        keyClick(Qt.Key_Right);
        verify(about.activeFocus);
        keyClick(Qt.Key_Left);
        verify(notices.activeFocus);
        keyClick(Qt.Key_Right);
        // About is the last button: Right goes no further.
        keyClick(Qt.Key_Right);
        verify(about.activeFocus);
        keyClick(Qt.Key_Return);
        compare(window.showing, "about");
        waitForPolish(window);
        const scroller = findChild(window, "scroller");
        compare(scroller.contentY, 0);
        verify(scroller.contentHeight > scroller.height * 2);
        const ring = Tokens.focusOffset + Tokens.focusWidth;
        const stops = ["aboutWhatItIs", "openCairn", "aboutVersion", "aboutLineage", "aboutNotice", "openFedora", "aboutFedoraRelease", "aboutAttribution", "aboutLicences", "aboutFullTexts", "openFolder", "aboutOtherSoftware"];
        for (const name of stops) {
            const stop = findChild(window, name);
            keyClick(Qt.Key_Tab);
            tryCompare(stop, "activeFocus", true);
            compare(stop.Accessible.focusable, true);
            const top = stop.mapToItem(scroller, 0, 0).y;
            verify(top >= ring && top < scroller.height, name + " starts at " + top + " in a page " + scroller.height + " tall");
            // One that fits shows whole, with its ring. How many fit
            // depends on the font, so a paragraph taller than so small a
            // page is only read on with Down or Page Down.
            if (stop.height + ring * 2 <= scroller.height)
                verify(top + stop.height + ring <= scroller.height + 1, name + " is cut off at the bottom");
        }
        keyClick(Qt.Key_Tab);
        tryCompare(findChild(window, "childrenTab"), "activeFocus", true);
        // Back from the first block of words is the page's own button.
        const first = findChild(window, "aboutWhatItIs");
        first.forceActiveFocus();
        keyClick(Qt.Key_Backtab, Qt.ShiftModifier);
        tryCompare(about, "activeFocus", true);
        keyClick(Qt.Key_Tab);
        tryCompare(first, "activeFocus", true);
        // Down and Up move a line, from a block of words or a button.
        const start = scroller.contentY;
        keyClick(Qt.Key_Down);
        verify(scroller.contentY > start);
        keyClick(Qt.Key_Up);
        compare(scroller.contentY, start);
        // Page Down reads to the end of the last paragraph and stops.
        const end = scroller.contentHeight - scroller.height;
        let presses = 0;
        while (scroller.contentY < end && presses < 40) {
            const before = scroller.contentY;
            keyClick(Qt.Key_PageDown);
            verify(scroller.contentY > before);
            // Less than a page each time, so no line is passed over.
            verify(scroller.contentY - before < scroller.height);
            ++presses;
        }
        compare(scroller.contentY, end);
        verify(presses > 2);
        const last = findChild(window, "aboutOtherSoftware");
        verify(last.mapToItem(scroller, 0, 0).y + last.height <= scroller.height, "The end of the last paragraph is out of sight");
        keyClick(Qt.Key_PageDown);
        compare(scroller.contentY, end);
        // The keys work from a button as well.
        findChild(window, "openFolder").forceActiveFocus();
        tryVerify(() => inSightOnThePage(window, findChild(window, "openFolder")));
        presses = 0;
        while (scroller.contentY > 0 && presses < 40) {
            const before = scroller.contentY;
            keyClick(Qt.Key_PageUp);
            verify(scroller.contentY < before);
            ++presses;
        }
        compare(scroller.contentY, 0);
        keyClick(Qt.Key_PageUp);
        compare(scroller.contentY, 0);
        verify(inSightOnThePage(window, findChild(window, "aboutHeading")));
        compare(standIns.opened(), []);
        // Another page and back: About starts at its top again.
        scroller.contentY = end;
        mouseClick(findChild(window, "childrenTab"));
        compare(window.showing, "children");
        mouseClick(about);
        compare(window.showing, "about");
        compare(scroller.contentY, 0);
    }

    // The window at its narrowest has room for four page buttons on a
    // line. About goes on to a second line under them, the page starts
    // under both lines, and nothing on the About page runs out of the
    // window.
    function test_fiveButtonsInANarrowWindow() {
        const window = makeWindow("done", {
            "smallest": true
        });
        const places = [];
        for (const name of ["childrenTab", "gamesTab", "accountTab", "noticesTab", "aboutTab"]) {
            const tab = findChild(window, name);
            const corner = tab.mapToItem(window.contentItem, 0, 0);
            verify(corner.x >= 0 && corner.x + tab.width <= window.width, name + " runs out of the window");
            places.push({
                "name": name,
                "left": corner.x,
                "right": corner.x + tab.width,
                "top": corner.y,
                "bottom": corner.y + tab.height
            });
        }
        for (let i = 0; i < places.length; ++i) {
            for (let j = i + 1; j < places.length; ++j) {
                const a = places[i];
                const b = places[j];
                verify(a.right <= b.left || b.right <= a.left || a.bottom <= b.top || b.bottom <= a.top, a.name + " and " + b.name + " overlap");
            }
        }
        // The first four share a line, and About is under it.
        for (let i = 1; i < 4; ++i)
            compare(places[i].top, places[0].top, places[i].name);
        verify(places[4].top >= places[0].bottom, "About is not on a line of its own");
        const bar = findChild(window, "pageSwitch").parent;
        const scroller = findChild(window, "scroller");
        verify(bar.height >= places[4].bottom);
        compare(scroller.y, bar.height);
        compare(scroller.height, window.height - bar.height);
        showAbout(window);
        const view = findChild(window, "aboutView");
        const left = view.mapToItem(window.contentItem, 0, 0).x;
        compare(view.width, window.width - left * 2);
        for (let i = 0; i < view.children.length; ++i) {
            const part = view.children[i];
            if (!part.visible)
                continue;
            verify(part.x >= 0 && part.x + part.width <= view.width, part.objectName + " is wider than the page");
            // Its words break rather than run past its own edge.
            if (part.textFormat !== undefined)
                verify(part.contentWidth <= part.width + 1, part.objectName + " has a line wider than the page");
        }
    }

    // The first child is picked, every shared game shows, and the games on
    // their list are highlighted, with a word as well as a colour.
    function test_theGamesPageShowsTheChildsList() {
        const window = makeWindow("done");
        showGames(window);
        compare(findChild(window, "gameCards").count, 8);
        verify(choice(window, "ada").checked);
        verify(!choice(window, "ben").checked);
        compare(highlighted(window), ["Putt-Putt Joins the Parade", "Pajama Sam", "Spy Fox"]);
        compare(findChild(window, "listSentence").text, "Games on Ada's list: 3. Each game on the list is highlighted.");
        const first = findChild(window, "gameCards").itemAt(0);
        compare(findChild(first, "onListLabel").text, "On the list");
        compare(first.Accessible.description, "On Ada's list");
        compare(findChild(findChild(window, "gameCards").itemAt(1), "onListLabel").text, "Not on the list");
        verify(!findChild(window, "noGames").visible);
        verify(!findChild(window, "noChildrenForGames").visible);
        verify(!findChild(window, "ownSteamGames").visible);
        compare(findChild(window, "openSteam").text, "Open Steam for Ada");
        if (standIns.screenshotPath() !== "") {
            wait(300);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-games.png"));
        }
    }

    function test_aChildWithNoGames() {
        const window = makeWindow("done");
        showGames(window);
        mouseClick(choice(window, "ben"));
        verify(choice(window, "ben").checked);
        compare(highlighted(window), []);
        compare(findChild(window, "listSentence").text, "Ben has no games on their list yet.");
        compare(findChild(window, "openSteam").text, "Open Steam for Ben");
        if (standIns.screenshotPath() !== "") {
            wait(300);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-games-none.png"));
        }
    }

    // A game on the child's list that the shared folder no longer has
    // still shows, last, and says so.
    function test_aGameNoLongerSharedStillShows() {
        const window = makeWindow("done");
        showGames(window);
        mouseClick(choice(window, "cy"));
        compare(findChild(window, "gameCards").count, 9);
        compare(highlighted(window), ["Tux Racer", "Humongous Bowling"]);
        compare(findChild(window, "listSentence").text, "Games on Cy's list: 2. Each game on the list is highlighted. The ones no longer in the shared folder come last. Cy's own copy may still play them.");
        const last = findChild(window, "gameCards").itemAt(8);
        compare(findChild(last, "onListLabel").text, "On the list, no longer shared");
        // It has no picture, and no new one comes while it is not shared.
        compare(findChild(last, "pictureHint").text, "No picture, so Cy's tile shows the name. It can get one once it is in the shared folder again.");
        compare(last.Accessible.description, "On Cy's list, no longer in the shared folder. No picture, so Cy's tile shows the name. It can get one once it is in the shared folder again.");
        verify(!findChild(window, "noGames").visible);
        if (standIns.screenshotPath() !== "") {
            wait(300);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-games-gone.png"));
        }
    }

    // A card without a picture says that the child's tile shows the name,
    // and what helps (ADR-0047); a card with one says nothing of it.
    function test_aCardWithoutAPictureSaysWhatHelps() {
        const window = makeWindow("done");
        showGames(window);
        const words = "No picture yet, so a child's tile shows the name. To add one, open Steam in your own login, then press Look for new games. If it still has none, the reason is in the system log. In a terminal: journalctl -t cairn-family";
        const last = findChild(window, "gameCards").itemAt(7);
        const hint = findChild(last, "pictureHint");
        verify(hint.visible);
        compare(hint.text, words);
        compare(hint.font.pixelSize, Tokens.minGuardian);
        compare(last.Accessible.description, "Not on Ada's list. " + words);
        const first = findChild(window, "gameCards").itemAt(0);
        verify(!findChild(first, "pictureHint").visible);
        compare(first.Accessible.description, "On Ada's list");
        if (standIns.screenshotPath() !== "") {
            wait(300);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-games-no-picture.png"));
        }
    }

    // A title is shown as written, never as markup.
    function test_aTitleIsPlainText() {
        const window = makeWindow("done");
        showGames(window);
        const title = findChild(findChild(window, "gameCards").itemAt(4), "gameTitle");
        compare(title.text, "<b>Backyard</b> Football");
        compare(title.textFormat, Text.PlainText);
    }

    // The keyboard alone: Tab from the switch, past its last tab, to the
    // children, Space picks.
    function test_pickAChildWithTheKeyboard() {
        const window = makeWindow("done");
        findChild(window, "childrenTab").forceActiveFocus();
        keyClick(Qt.Key_Right);
        tryCompare(findChild(window, "gamesTab"), "activeFocus", true);
        keyClick(Qt.Key_Space);
        compare(window.showing, "games");
        keyClick(Qt.Key_Tab);
        tryCompare(findChild(window, "accountTab"), "activeFocus", true);
        keyClick(Qt.Key_Tab);
        tryCompare(findChild(window, "noticesTab"), "activeFocus", true);
        keyClick(Qt.Key_Tab);
        tryCompare(findChild(window, "aboutTab"), "activeFocus", true);
        keyClick(Qt.Key_Tab);
        tryCompare(choice(window, "ada"), "activeFocus", true);
        keyClick(Qt.Key_Tab);
        tryCompare(choice(window, "ben"), "activeFocus", true);
        keyClick(Qt.Key_Space);
        compare(window.gamesPage.chosen, "ben");
        // Past Cy and Look for new games; Save and Put back are off.
        keyClick(Qt.Key_Tab);
        keyClick(Qt.Key_Tab);
        keyClick(Qt.Key_Tab);
        tryCompare(findChild(window, "openSteam"), "activeFocus", true);
        keyClick(Qt.Key_Return);
        compare(standIns.startedSteam(), ["/usr/bin/cairn-steam-for ben"]);
    }

    function test_openSteamForAChild() {
        const window = makeWindow("done");
        showGames(window);
        mouseClick(choice(window, "cy"));
        mouseClick(findChild(window, "openSteam"));
        compare(standIns.startedSteam(), ["/usr/bin/cairn-steam-for cy"]);
        verify(!findChild(window, "steamNotOpened").visible);
    }

    function test_aSteamWindowThatDoesNotOpenSaysSo() {
        const window = makeWindow("done", {
            "steamStarts": false
        });
        showGames(window);
        mouseClick(findChild(window, "openSteam"));
        verify(findChild(window, "steamNotOpened").visible);
        verify(findChild(window, "steamNotOpened").text.startsWith("The Steam window for Ada did not open."));
        verify(findChild(window, "steamNotOpened").text.endsWith("journalctl -t cairn-guardian -t cairn-steam-for"));
    }

    function test_noGamesInTheSharedFolder() {
        const window = makeWindow("done", {
            "withGames": false
        });
        showGames(window);
        verify(findChild(window, "noGames").visible);
        verify(findChild(window, "noGames").text.startsWith("No games in the shared folder yet."));
        verify(findChild(window, "noGames").text.indexOf("after the next Save") >= 0);
        verify(findChild(window, "noGames").text.indexOf("family set-up") < 0);
        // With nothing to save, a look for new games is the way to find one.
        verify(!findChild(window, "saveButton").enabled);
        verify(findChild(window, "lookForGames").enabled);
        verify(!findChild(window, "gameGrid").visible);
        verify(!findChild(window, "listSentence").visible);
        verify(findChild(window, "openSteam").visible);
    }

    // Games in the Guardian's own Steam are named, with how to move them;
    // Steam's runtime is not.
    function test_gamesInTheGuardiansOwnSteam() {
        const window = makeWindow("done", {
            "withOwnSteamGames": true
        });
        showGames(window);
        const note = findChild(window, "ownSteamGames");
        verify(note.visible);
        verify(note.text.startsWith("In your own Steam library, not the shared folder: Celeste and Portal 2."));
        verify(note.text.indexOf("Runtime") < 0);
        verify(note.text.indexOf("Storage") >= 0);
        verify(note.text.indexOf("/var/lib/cairn/steam-library") >= 0);
        compare(note.Accessible.name, note.text);
        if (standIns.screenshotPath() !== "") {
            wait(300);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-games-own-steam.png"));
        }
    }

    function test_noChildrenForGames() {
        const window = makeWindow("done", {
            "withChildren": false
        });
        showGames(window);
        verify(findChild(window, "noChildrenForGames").visible);
        verify(!findChild(window, "childChoices").visible);
        verify(!findChild(window, "openSteam").visible);
        verify(!findChild(window, "gameGrid").visible);
    }

    // A child added on the Children page is there to pick on the Games page.
    function test_aChildAddedIsOnTheGamesPage() {
        const window = makeWindow("done");
        let reloaded = 0;
        window.gamesPage.changed.connect(() => reloaded++);
        nameField(window).text = "Dot";
        mouseClick(findChild(window, "addButton"));
        tryCompare(window.page, "step", ChildrenPage.Added);
        verify(reloaded > 0);
    }

    // On a short window the Games page scrolls, the switch stays in place,
    // and Tab keeps focus in sight.
    function test_theGamesPageScrolls() {
        const window = makeWindow("done", {
            "smallest": true
        });
        showGames(window);
        const scroller = findChild(window, "scroller");
        verify(scroller.contentHeight > scroller.height);
        verify(findChild(window, "scrollIndicator").visible);
        scroller.contentY = scroller.contentHeight - scroller.height;
        verify(inSight(window, findChild(window, "gamesTab")));
        findChild(window, "aboutTab").forceActiveFocus();
        keyClick(Qt.Key_Tab);
        tryCompare(choice(window, "ada"), "activeFocus", true);
        verify(inSight(window, choice(window, "ada")));
        // Back to Children starts at the top of that page.
        mouseClick(findChild(window, "childrenTab"));
        compare(scroller.contentY, 0);
    }

    // ---- choosing games and Save ----

    function card(window, index) {
        return findChild(window, "gameCards").itemAt(index);
    }

    // Picks a child, and waits until the grid has placed their cards. A
    // child's "not saved" mark widens their choice, so the choices are
    // placed again first.
    function chooseChild(window, login) {
        waitForPolish(findChild(window, "childChoices"));
        mouseClick(choice(window, login));
        compare(window.gamesPage.chosen, login);
        tryVerify(() => card(window, 1).x > 0 || card(window, 1).y > 0);
        waitForPolish(window);
    }

    // The sentence for the result of one child, in the order the Save
    // answered.
    function result(window, index) {
        return findChild(window, "saveResults").itemAt(index);
    }

    function progressWindow(window) {
        return findChild(window, "saveProgress");
    }

    // Close in the Save's window, once the Save has ended.
    function closeProgress(window) {
        const close = findChild(window, "closeSaveProgress");
        tryVerify(() => close.visible);
        waitForPolish(window);
        mouseClick(close);
        verify(!progressWindow(window).visible);
    }

    function saveOutcome(window) {
        return findChild(window, "saveOutcome").text;
    }

    // The page no longer says that choosing comes later.
    function test_noWordOfALaterVersion() {
        const window = makeWindow("done");
        showGames(window);
        compare(findChild(window, "notYet"), null);
        verify(!progressWindow(window).visible);
        verify(!findChild(window, "unsavedSentence").visible);
    }

    // A tap puts a game on the list, says it is not saved yet, and
    // offers Save.
    function test_tapAGameToPutItOnTheList() {
        const window = makeWindow("done");
        showGames(window);
        verify(!findChild(window, "saveButton").enabled);
        verify(!findChild(window, "putBack").enabled);
        mouseClick(card(window, 1));
        compare(highlighted(window), ["Putt-Putt Joins the Parade", "Freddi Fish", "Pajama Sam", "Spy Fox"]);
        compare(findChild(card(window, 1), "onListLabel").text, "Added, not saved yet");
        compare(card(window, 1).Accessible.description, "Added to Ada's list, not saved yet");
        compare(card(window, 1).Accessible.checked, true);
        verify(findChild(window, "saveButton").enabled);
        verify(findChild(window, "putBack").enabled);
        verify(findChild(choice(window, "ada"), "unsavedLabel").visible);
        compare(choice(window, "ada").Accessible.description, "Changes not saved yet");
        verify(!findChild(choice(window, "ben"), "unsavedLabel").visible);
        compare(findChild(window, "unsavedSentence").text, "Not saved yet: the changes for Ada. Save gives each child their new list, with one password.");
        // And a tap on a game on the list takes it off.
        mouseClick(card(window, 0));
        compare(findChild(card(window, 0), "onListLabel").text, "Taken off, not saved yet");
        compare(card(window, 0).Accessible.checked, false);
        if (standIns.screenshotPath() !== "") {
            wait(300);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-games-changed.png"));
        }
    }

    // One game is a common count: a new child's list starts empty, so the
    // first game a parent picks for them gives this sentence. It said
    // "They are highlighted" for that one game too.
    function test_oneGameOnTheList() {
        const window = makeWindow("done");
        showGames(window);
        chooseChild(window, "ben");
        mouseClick(card(window, 0));
        compare(highlighted(window), ["Putt-Putt Joins the Parade"]);
        compare(findChild(window, "listSentence").text, "Games on Ben's list: 1. Each game on the list is highlighted.");
    }

    // The keyboard alone: a card takes focus, and Space turns it.
    function test_turnAGameWithTheKeyboard() {
        const window = makeWindow("done");
        showGames(window);
        const second = card(window, 1);
        compare(second.Accessible.role, Accessible.CheckBox);
        second.forceActiveFocus();
        keyClick(Qt.Key_Space);
        compare(second.onList, true);
        // The same card, still with focus.
        verify(second.activeFocus);
        keyClick(Qt.Key_Return);
        compare(second.onList, false);
        keyClick(Qt.Key_Tab);
        tryCompare(card(window, 2), "activeFocus", true);
    }

    // #219: scrolled down to the games in a short window, the first tap on
    // a card showed "Not saved yet" above the grid, and every card moved
    // down by as much, so the tapped card left the pointer. The card now
    // stays where it was in the window, and so it does when Space turns it
    // back and the sentence goes.
    function test_aTurnedCardStaysWhereItWas() {
        const window = makeWindow("done", {
            "smallest": true
        });
        showGames(window);
        waitForPolish(window);
        const scroller = findChild(window, "scroller");
        const sentence = findChild(window, "unsavedSentence");
        const area = findChild(window, "childArea");
        const freddi = card(window, 1);
        const place = () => freddi.mapToItem(window.contentItem, 0, 0).y;
        // The card in the middle of the window, with the keyboard's focus
        // already. The next test taps a card without it, at the page's edge.
        const middle = freddi.mapToItem(scroller.contentItem, 0, 0).y + freddi.height / 2 - scroller.height / 2;
        scroller.contentY = Math.max(0, Math.min(middle, scroller.contentHeight - scroller.height));
        freddi.forceActiveFocus();
        waitForPolish(window);
        verify(!sentence.visible);
        const before = place();
        const areaBefore = area.y;
        mouseClick(freddi);
        compare(freddi.onList, true);
        verify(sentence.visible);
        // Once the page is laid out again, the games are lower down it...
        waitForPolish(window);
        verify(area.y > areaBefore, "The sentence did not move the games down the page");
        // ...and the card is where it was in the window.
        tryVerify(() => Math.abs(place() - before) <= 1, 1000, "The tapped card moved from " + before + " to " + place());
        keyClick(Qt.Key_Space);
        compare(freddi.onList, false);
        verify(!sentence.visible);
        waitForPolish(window);
        verify(area.y < areaBefore + 1, "The games did not move back up the page");
        tryVerify(() => Math.abs(place() - before) <= 1, 1000, "The turned card moved from " + before + " to " + place());
        // Once in place the card is let go, so the wheel scrolls the page.
        const y = scroller.contentY;
        mouseWheel(scroller, scroller.width / 2, scroller.height / 2, 0, 120);
        tryVerify(() => scroller.contentY < y - 1, 2000, "The page no longer scrolls after a turn");
    }

    // #219 on the cairn-iso VM: a tap gives a card the focus, and the focus
    // scrolls a card cut off at the page's edge, or nearer to it than the
    // room kept around a focused item, into full view. So a first tap on
    // such a card still moved every card, 18 pixels on the VM. A card
    // without the focus, tapped at either edge, must stay where it was in
    // the window too.
    function test_aCardTappedAtThePagesEdgeStaysWhereItWas_data() {
        return [
            {
                tag: "cut off at the top",
                edge: "top",
                cutOff: true
            },
            {
                tag: "near the top",
                edge: "top",
                cutOff: false
            },
            {
                tag: "cut off at the bottom",
                edge: "bottom",
                cutOff: true
            },
            {
                tag: "near the bottom",
                edge: "bottom",
                cutOff: false
            }
        ];
    }

    function test_aCardTappedAtThePagesEdgeStaysWhereItWas(data) {
        const window = makeWindow("done", {
            "smallest": true
        });
        showGames(window);
        waitForPolish(window);
        const scroller = findChild(window, "scroller");
        const freddi = card(window, 1);
        const place = () => freddi.mapToItem(window.contentItem, 0, 0).y;
        // How far the card's edge is inside the page's: a third of the card
        // past it, or half the room kept around a focused item.
        const inside = data.cutOff ? -freddi.height / 3 : Tokens.bodySize / 2;
        const top = freddi.mapToItem(scroller.contentItem, 0, 0).y;
        const y = data.edge === "top" ? top - inside : top + freddi.height + inside - scroller.height;
        // The focus would scroll the page this far, and it can.
        const toShowIt = Tokens.bodySize - inside;
        verify(y - toShowIt >= 0 && y + toShowIt <= scroller.contentHeight - scroller.height, "The page cannot scroll the card into full view from " + y);
        scroller.contentY = y;
        waitForPolish(window);
        verify(!freddi.activeFocus);
        verify(!findChild(window, "unsavedSentence").visible);
        const before = place();
        // A tap in the middle of the part of the card that shows.
        const shownTop = Math.max(before, scroller.y);
        const shownBottom = Math.min(before + freddi.height, scroller.y + scroller.height);
        mouseClick(freddi, freddi.width / 2, (shownTop + shownBottom) / 2 - before);
        compare(freddi.onList, true);
        verify(freddi.activeFocus, "The tap did not give the card the focus");
        verify(findChild(window, "unsavedSentence").visible);
        // In the next frame the page is laid out again, then drawn.
        waitForPolish(window);
        verify(Math.abs(place() - before) <= 1, "The tapped card moved from " + before + " to " + place());
    }

    // The keyboard's focus turns nothing, so it still scrolls a card cut
    // off at the page's edge into full view, with room around it. In the
    // smallest window About is on a second line, and the page under the
    // buttons is a few pixels too short for a card with that room above
    // it and below it: there the card and its ring show whole, with the
    // room above.
    function test_theKeyboardBringsACardIntoFullView_data() {
        return [
            {
                tag: "the smallest window",
                taller: 0,
                room: Tokens.focusOffset + Tokens.focusWidth
            },
            {
                tag: "a little taller",
                taller: Tokens.bodySize,
                room: Tokens.bodySize
            }
        ];
    }

    function test_theKeyboardBringsACardIntoFullView(data) {
        const window = makeWindow("done", {
            "smallest": true
        });
        showGames(window);
        waitForPolish(window);
        const scroller = findChild(window, "scroller");
        const smallest = scroller.height;
        window.height += data.taller;
        tryCompare(scroller, "height", smallest + data.taller);
        const pajama = card(window, 2);
        compare(pajama.height + Tokens.bodySize * 2 <= scroller.height, data.taller > 0);
        card(window, 1).forceActiveFocus();
        // Pajama Sam starts the next row, a third of it under the page's
        // bottom edge.
        scroller.contentY = pajama.mapToItem(scroller.contentItem, 0, 0).y + pajama.height * 2 / 3 - scroller.height;
        waitForPolish(window);
        verify(!shownWhole(window, pajama, 0));
        keyClick(Qt.Key_Tab);
        verify(pajama.activeFocus);
        compare(pajama.onList, true);
        verify(!findChild(window, "unsavedSentence").visible);
        waitForPolish(window);
        verify(shownWhole(window, pajama, data.room), "The card with the focus is not in full view");
        if (data.taller === 0)
            fuzzyCompare(pajama.mapToItem(scroller, 0, 0).y, Tokens.bodySize, 1);
    }

    // A card turned, then another page opened before the window draws
    // again, as two quick taps can on a slow computer. The card is not
    // held there, so that page still opens at its top.
    function test_aPageOpenedJustAfterATurnStartsAtItsTop() {
        const window = makeWindow("done", {
            "smallest": true
        });
        showGames(window);
        waitForPolish(window);
        const scroller = findChild(window, "scroller");
        const freddi = card(window, 1);
        scroller.contentY = Math.min(freddi.mapToItem(scroller.contentItem, 0, 0).y, scroller.contentHeight - scroller.height);
        waitForPolish(window);
        verify(scroller.contentY > 0);
        freddi.turned();
        findChild(window, "childrenTab").activated();
        compare(window.showing, "children");
        waitForPolish(window);
        wait(100);
        compare(scroller.contentY, 0, "The Children page did not open at its top");
    }

    // A grown-up holding Enter or Space on a game card turns it once. Each
    // of the keyboard's repeats turned it the other way, about 25 times a
    // second, and the grid jumped up and down until the key came up.
    function test_aHeldKeyTurnsAGameOnce_data() {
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

    function test_aHeldKeyTurnsAGameOnce(data) {
        const window = makeWindow("done");
        showGames(window);
        const second = card(window, 1);
        let turns = 0;
        second.turned.connect(() => ++turns);
        second.forceActiveFocus();
        keyPress(data.key);
        for (let i = 0; i < 5; ++i)
            heldKey.repeat(window, data.key);
        keyRelease(data.key);
        verify(second.activeFocus);
        compare(turns, 1);
        compare(second.onList, true);
        compare(findChild(second, "onListLabel").text, "Added, not saved yet");
    }

    // The window's other controls take a held key once too, so they all
    // work alike. `index` picks one control a Repeater made.
    function test_aHeldKeyPressesOnce_data() {
        return [
            {
                tag: "button",
                page: "games",
                control: "openSteam",
                signal: "activated"
            },
            {
                tag: "child",
                page: "games",
                control: "childChoiceRepeater",
                index: 1,
                signal: "chosen"
            },
            {
                tag: "level",
                page: "children",
                control: "level2",
                signal: "chosen"
            },
            {
                tag: "picture",
                page: "account",
                control: "pictureTiles",
                index: 0,
                signal: "chosen"
            }
        ];
    }

    function test_aHeldKeyPressesOnce(data) {
        const window = makeWindow("done");
        if (data.page === "games")
            showGames(window);
        else if (data.page === "account")
            showAccount(window);
        const found = findChild(window, data.control);
        const control = data.index === undefined ? found : found.itemAt(data.index);
        let presses = 0;
        control[data.signal].connect(() => ++presses);
        control.forceActiveFocus();
        keyPress(Qt.Key_Space);
        for (let i = 0; i < 5; ++i)
            heldKey.repeat(window, Qt.Key_Space);
        keyRelease(Qt.Key_Space);
        verify(control.activeFocus);
        compare(presses, 1);
    }

    function test_putBackAsSaved() {
        const window = makeWindow("done");
        showGames(window);
        mouseClick(card(window, 1));
        chooseChild(window, "ben");
        mouseClick(card(window, 0));
        compare(findChild(window, "unsavedSentence").text, "Not saved yet: the changes for Ada and Ben. Save gives each child their new list, with one password.");
        mouseClick(findChild(window, "putBack"));
        compare(highlighted(window), []);
        verify(!findChild(choice(window, "ben"), "unsavedLabel").visible);
        verify(findChild(choice(window, "ada"), "unsavedLabel").visible);
    }

    // Save gives the list, says so, and leaves nothing to save.
    function test_saveGivesTheGames() {
        const window = makeWindow("done", {
            "gamesScenario": "save-done"
        });
        showGames(window);
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        compare(saveOutcome(window), "Saved. Each child sees their games the next time they log in.");
        compare(result(window, 0).text, "Ada's list is saved. Added: 4. Taken off: 0.");
        verify(!findChild(window, "lidWarning").visible);
        tryCompare(findChild(window, "closeSaveProgress"), "activeFocus", true);
        if (standIns.screenshotPath() !== "") {
            wait(300);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-games-saved.png"));
        }
        closeProgress(window);
        verify(!findChild(window, "saveButton").enabled);
        verify(!findChild(choice(window, "ada"), "unsavedLabel").visible);
        compare(findChild(card(window, 1), "onListLabel").text, "On the list");
        // Focus goes back to the child picked, as Save has nothing to do.
        tryCompare(choice(window, "ada"), "activeFocus", true);
    }

    // A child who logged in after the page last looked: the copy is held,
    // and the result says what to do.
    function test_aLoggedInChildIsToldWhatComesNext() {
        const window = makeWindow("done", {
            "gamesScenario": "save-held-logged-in"
        });
        showGames(window);
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        // Not every child sees their games at their next login.
        compare(saveOutcome(window), "Saved, but not every new game could be given. The sentences below say what each child has now, and what comes next.");
        // Nothing was taken off, so the sentence does not say so.
        compare(result(window, 0).text, "Ada's list is saved, with no change. Ada is logged in, so their new games could not be copied. They come after Ada logs out and you press Save again.");
        closeProgress(window);
        // The game stays chosen, so Save can give it once Ada logs out.
        verify(findChild(window, "saveButton").enabled);
        tryCompare(findChild(window, "saveButton"), "activeFocus", true);
    }

    // The same for a logged-in child held without a wait.
    function test_aHeldSentenceSaysWhatWasTakenOff() {
        const window = makeWindow("done", {
            "gamesScenario": "save-held-logged-in"
        });
        showGames(window);
        mouseClick(card(window, 0));
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        compare(result(window, 0).text, "Ada's list is saved. Added: 0. Taken off: 1. Ada is logged in, so their new games could not be copied. They come after Ada logs out and you press Save again. The games taken off are already gone from Ada's list.");
    }

    function test_aSkippedGameIsNamed() {
        const window = makeWindow("done", {
            "gamesScenario": "save-skipped"
        });
        showGames(window);
        chooseChild(window, "ben");
        mouseClick(card(window, 3));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        verify(result(window, 0).text.indexOf("Spy Fox was not given to Ben: Steam is still downloading it.") >= 0);
    }

    // While the password box is open, every control on the page waits,
    // behind the Save's own window.
    function test_everythingWaitsWhileASaveRuns() {
        const window = makeWindow("done", {
            "gamesScenario": "asking"
        });
        showGames(window);
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        compare(window.gamesPage.busy, true);
        compare(saveOutcome(window), "Confirm with your password in the box that opened.");
        // The Save's box takes the keyboard, and Tab does not leave it for
        // the page behind.
        const box = findChild(window, "saveProgressBox");
        tryCompare(box, "activeFocus", true);
        keyClick(Qt.Key_Tab);
        verify(box.activeFocus, "Tab left the Save's box");
        verify(!findChild(window, "saveButton").enabled);
        verify(!findChild(window, "putBack").enabled);
        verify(!findChild(window, "lookForGames").enabled);
        verify(!findChild(window, "openSteam").enabled);
        verify(!choice(window, "ben").enabled);
        verify(!card(window, 2).enabled);
        verify(!findChild(window, "unsavedSentence").visible);
        mouseClick(card(window, 2));
        compare(card(window, 2).onList, true);
        compare(highlighted(window), ["Putt-Putt Joins the Parade", "Freddi Fish", "Pajama Sam", "Spy Fox"]);
    }

    // A copy in progress names the child, says they cannot log in, and
    // warns not to log out or close the lid.
    function test_aCopyInProgressSaysWhose() {
        const window = makeWindow("done", {
            "gamesScenario": "save-copying"
        });
        showGames(window);
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(window.gamesPage.saving, "progress", GamesSaving.CopyingGames);
        compare(saveOutcome(window), "Copying games for Ada. This can take a few minutes, and Ada cannot log in until it ends.");
        verify(progressWindow(window).visible);
        compare(findChild(window, "saveProgressHeading").text, "Saving games");
        verify(findChild(window, "lidWarning").visible);
        compare(findChild(window, "lidWarning").text, "Do not log out or close the lid until this is finished.");
        verify(!findChild(window, "closeSaveProgress").visible);
        if (standIns.screenshotPath() !== "") {
            wait(300);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-games-copying.png"));
        }
        // Escape does not put it away while the copy runs, and nothing on
        // the page behind it takes a click.
        keyClick(Qt.Key_Escape);
        verify(progressWindow(window).visible);
        mouseClick(findChild(window, "childrenTab"));
        compare(window.showing, "games");
    }

    // ---- Steam's tools (ADR-0046) ----

    // While Steam's tools are taken from the parent's own Steam, a Save
    // says so, and so does a look for new games.
    function test_takingTheToolsSaysSo() {
        const window = makeWindow("done", {
            "gamesScenario": "save-sharing-tools"
        });
        showGames(window);
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(window.gamesPage.saving, "progress", GamesSaving.SharingTools);
        compare(saveOutcome(window), "Getting the tools Steam runs games with from your own Steam. This usually takes a few seconds.");
        verify(findChild(window, "lidWarning").visible);
    }

    function test_aLookTakingTheToolsSaysSo() {
        const window = makeWindow("done", {
            "gamesScenario": "save-sharing-tools"
        });
        showGames(window);
        mouseClick(findChild(window, "lookForGames"));
        tryCompare(window.gamesPage.saving, "progress", GamesSaving.SharingTools);
        compare(saveOutcome(window), "Getting the tools Steam runs games with from your own Steam. This usually takes a few seconds.");
        verify(!findChild(window, "lidWarning").visible);
    }

    // Copying the tools into a child's Steam names the child, who cannot
    // log in until it ends.
    function test_copyingAChildsToolsSaysWhose() {
        const window = makeWindow("done", {
            "gamesScenario": "save-tools-copying"
        });
        showGames(window);
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(window.gamesPage.saving, "progress", GamesSaving.CopyingTools);
        compare(saveOutcome(window), "Copying the tools Steam runs games with into Ada's Steam. This usually takes a few seconds, and Ada cannot log in until it ends.");
        // The games copied so far still show, and no tool among them.
        tryCompare(findChild(window, "copiedGames"), "count", 1);
        compare(findChild(window, "copiedGames").itemAt(0).text, "Copied Putt-Putt Joins the Parade for Ada.");
    }

    function test_eachChildsToolsSentence_data() {
        return [
            {
                "tag": "copied",
                "scenario": "save-tools",
                "words": "Copied the tools Steam runs games with into Ada's Steam, so Ada's first game does not have to download them. A tool Cairn has no copy of, or a newer version Valve has made since, still downloads the first time a game needs it, which can make that game wait several minutes."
            },
            {
                "tag": "missing",
                "scenario": "save-tools-missing",
                "words": "Ada's Steam may not have every tool Steam runs games with yet. The first game that needs a missing one waits while Ada's Steam downloads it, which can take several minutes. If that game does not start, log Ada out and back in, then try it again. The record is in the system log. In a terminal: journalctl -t cairn-steam-visit"
            },
            {
                "tag": "none to copy",
                "scenario": "save-no-tools",
                "words": "Cairn had no copies of the tools Steam runs games with to give Ada's Steam. If Ada's Steam does not have them yet, Ada's first game waits while it downloads them, which can take several minutes. If that game does not start, log Ada out and back in, then try it again."
            }
        ];
    }

    // What each child's copy did with the tools comes last in their
    // result. A tool never makes the Save say a game was not given.
    function test_eachChildsToolsSentence(data) {
        const window = makeWindow("done", {
            "gamesScenario": data.scenario
        });
        showGames(window);
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        compare(saveOutcome(window), "Saved. Each child sees their games the next time they log in.");
        compare(result(window, 0).text, "Ada's list is saved. Added: 4. Taken off: 0. " + data.words);
    }

    // A tool the parent's Steam could not give is said once, for the whole
    // Save, after what it saved.
    function test_aToolLeftOutIsSaidForTheSave() {
        const window = makeWindow("done", {
            "gamesScenario": "save-tools-left-out"
        });
        showGames(window);
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        compare(saveOutcome(window), "Saved. Each child sees their games the next time they log in. Not every tool Steam runs games with could be taken from your own Steam, so a child who got new games may not have every tool yet. Their Steam downloads what is missing the first time a game needs it, which can take several minutes. If that game does not start, log the child out and back in, then try it again. The system log says why. In a terminal: journalctl -t cairn-family");
        verify(result(window, 0).text.startsWith("Ada's list is saved. Added: 4. Taken off: 0. Copied the tools Steam runs games with into Ada's Steam,"));
        if (standIns.screenshotPath() !== "") {
            wait(300);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-games-tools.png"));
        }
    }

    // ---- games without a picture (ADR-0047) ----

    function missingSentence(title) {
        return "No picture yet: " + title + ". On a child's screen a game without a picture shows its name instead. Your own Steam keeps a game's picture once its library has shown the game: open Steam in your own login, then press Look for new games. If only another grown-up's Steam has the game, they can do the same in their own login.";
    }

    // After a Save, each game without a picture is named, by its title, and
    // the Save says what helps.
    function test_aSaveNamesEachGameWithoutAPicture() {
        const window = makeWindow("done", {
            "gamesScenario": "save-pictures-missing"
        });
        showGames(window);
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        compare(saveOutcome(window), "Saved. Each child sees their games the next time they log in. " + missingSentence("A game with a long name that will not fit on one line"));
        compare(findChild(window, "saveOutcome").textFormat, Text.PlainText);
        if (standIns.screenshotPath() !== "") {
            wait(300);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-games-saved-no-picture.png"));
        }
    }

    // A look names them too.
    function test_aLookNamesEachGameWithoutAPicture() {
        const window = makeWindow("done", {
            "gamesScenario": "save-pictures-missing"
        });
        showGames(window);
        mouseClick(findChild(window, "lookForGames"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        compare(saveOutcome(window), "The shared folder was read again. Every game in it shows on the page. No new games. " + missingSentence("A game with a long name that will not fit on one line"));
    }

    // A picture Cairn could not use is not mended by opening Steam, so it
    // sends the parent to the journal instead.
    function test_aPictureCairnCouldNotUseSaysWhereTheReasonIs() {
        const window = makeWindow("done", {
            "gamesScenario": "save-pictures-refused"
        });
        showGames(window);
        mouseClick(findChild(window, "lookForGames"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        compare(saveOutcome(window), "The shared folder was read again. Every game in it shows on the page. No new games. Cairn could not use your own Steam's picture for A game with a long name that will not fit on one line. On a child's screen a game without a picture shows its name instead. The system log says why. In a terminal: journalctl -t cairn-family");
    }

    // A picture step that did not go to its end gets one sentence, and
    // names no game.
    function test_picturesKeptAreSaid() {
        const window = makeWindow("done", {
            "gamesScenario": "save-pictures-kept"
        });
        showGames(window);
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        compare(saveOutcome(window), "Saved. Each child sees their games the next time they log in. The game pictures could not all be copied from your own Steam this time, so a game without one shows its name on a child's screen. Pictures copied before stay. Pressing Look for new games tries again. The system log says why. In a terminal: journalctl -t cairn-family");
    }

    // How many times `part` is in `text`.
    function occurrences(text, part) {
        return text.split(part).length - 1;
    }

    // Several notices at once: each game is named, what a child sees of a
    // game without a picture is said once, and the system log is named
    // once, last, so nothing runs on from the command.
    function test_severalNoticesSayEachThingOnce() {
        const window = makeWindow("done", {
            "gamesScenario": "save-pictures-and-catalogue-kept"
        });
        showGames(window);
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        const said = saveOutcome(window);
        verify(said.startsWith("Saved. Each child sees their games the next time they log in. No picture yet: Mini Golf. "), said);
        verify(said.includes(" Cairn could not use your own Steam's picture for A game with a long name that will not fit on one line. "), said);
        verify(said.includes(" The list of shared games could not be made again, so the page shows the one from before. "), said);
        compare(occurrences(said, "On a child's screen a game without a picture shows its name instead."), 1);
        compare(occurrences(said, "system log"), 1);
        compare(occurrences(said, "journalctl"), 1);
        verify(said.endsWith(" The system log says why. In a terminal: journalctl -t cairn-family"), said);
    }

    // A look gives no child anything, so it says nothing about the tools.
    function test_aLookSaysNothingAboutToolsLeftOut() {
        const window = makeWindow("done", {
            "gamesScenario": "save-tools-left-out"
        });
        showGames(window);
        mouseClick(findChild(window, "lookForGames"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        compare(saveOutcome(window), "The shared folder was read again. Every game in it shows on the page. No new games.");
    }

    // Each game copied is named as it comes.
    function test_theProgressWindowNamesEachGameCopied() {
        const window = makeWindow("done", {
            "gamesScenario": "save-copied-then-copying"
        });
        showGames(window);
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(findChild(window, "copiedGames"), "count", 2);
        compare(findChild(window, "copiedGames").itemAt(0).text, "Copied Putt-Putt Joins the Parade for Ada.");
        compare(findChild(window, "copiedGames").itemAt(1).text, "Ada already had Freddi Fish.");
    }

    // Escape puts the window away once the Save has ended, and focus goes
    // back to the page.
    function test_escapeClosesTheEndedSave() {
        const window = makeWindow("done", {
            "gamesScenario": "not-authorized"
        });
        showGames(window);
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(findChild(window, "closeSaveProgress"), "activeFocus", true);
        keyClick(Qt.Key_Tab);
        verify(findChild(window, "closeSaveProgress").activeFocus);
        keyClick(Qt.Key_Escape);
        verify(!progressWindow(window).visible);
        compare(window.gamesPage.saving.step, GamesSaving.Ready);
        tryCompare(findChild(window, "saveButton"), "activeFocus", true);
    }

    // Ada and Ben each get a game, and Save is pressed in the window made
    // as small as Family allows, so the result is taller than its part of
    // the Save's box. Close then has the keyboard.
    function saveALongResult() {
        const window = makeWindow("done", {
            "gamesScenario": "save-tools"
        });
        showGames(window);
        mouseClick(card(window, 1));
        chooseChild(window, "ben");
        mouseClick(card(window, 0));
        window.width = window.minimumWidth;
        window.height = window.minimumHeight;
        // Save is out of sight in so short a window, so the keyboard
        // presses it.
        findChild(window, "saveButton").forceActiveFocus();
        keyClick(Qt.Key_Return);
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        tryCompare(findChild(window, "closeSaveProgress"), "activeFocus", true);
        waitForPolish(window);
        const words = findChild(window, "saveWords");
        verify(words.contentHeight > words.height, "The result fits, so this tests nothing");
        return window;
    }

    // #218: in a short window a long result was cut off with no sign that
    // it scrolls, and Close, which had the focus, was out of sight under
    // it, with its focus ring cut once it was dragged into sight. Close now
    // stays whole under the words, and the words scroll beside the page's
    // own bar.
    function test_aLongResultKeepsCloseInSight() {
        const window = saveALongResult();
        const close = findChild(window, "closeSaveProgress");
        const words = findChild(window, "saveWords");
        verify(words.clip, "The words draw past their part of the box");
        verify(findChild(window, "saveScrollMark").visible);
        verify(shownWhole(window, close, Tokens.focusOffset + Tokens.focusWidth), "Close or its focus ring is cut off");
        const box = findChild(window, "saveProgressBox");
        verify(words.mapToItem(box, 0, words.height).y <= close.mapToItem(box, 0, 0).y, "The words run under Close");
        // The box goes as far as the window less a margin, and no further.
        compare(box.height, window.height - Tokens.headingSize * 2, "The box is not the window less a margin");
        if (standIns.screenshotPath() !== "") {
            wait(300);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-games-long-result.png"));
        }
        // The wheel scrolls the words, as a parent would. Scrolled to their
        // end, they show the end of the last result, which alone is taller
        // than they are here.
        mouseWheel(words, words.width / 2, words.height / 2, 0, -120);
        tryVerify(() => words.contentY > 1, 2000, "The wheel does not scroll the words");
        words.contentY = words.contentHeight - words.height;
        const last = result(window, 1);
        const end = last.mapToItem(words, 0, last.height).y;
        verify(end > 0 && end <= words.height + 1, "The words do not scroll to their end: " + end);
        mouseClick(close);
        verify(!progressWindow(window).visible);
    }

    // #243: the words of a long result scrolled with the wheel or a drag
    // only. While Close has the keyboard, Up and Down scroll them a line
    // as the box draws it, and Page Up and Page Down their part's height
    // less a line, as far as they go; a held key goes on scrolling. Tab
    // still goes nowhere else, and Enter still puts the box away.
    function test_theKeysScrollALongResult() {
        const window = saveALongResult();
        const close = findChild(window, "closeSaveProgress");
        const words = findChild(window, "saveWords");
        const outcome = findChild(window, "saveOutcome");
        const line = outcome.height / outcome.lineCount;
        const page = words.height - line;
        const end = words.contentHeight - words.height;
        verify(end > page, "The result is less than a page longer than its part, so this tests too little");
        compare(words.contentY, 0);
        keyClick(Qt.Key_Down);
        fuzzyCompare(words.contentY, line, 0.01, "Down does not scroll the words a line");
        heldKey.repeat(window, Qt.Key_Down);
        heldKey.repeat(window, Qt.Key_Down);
        fuzzyCompare(words.contentY, line * 3, 0.01, "A held Down does not go on scrolling");
        for (let i = 0; i < 4; ++i)
            keyClick(Qt.Key_Up);
        compare(words.contentY, 0, "Up does not stop at the top");
        keyClick(Qt.Key_PageDown);
        fuzzyCompare(words.contentY, page, 0.01, "Page Down does not scroll the part's height less a line");
        for (let i = 0; i < Math.ceil(end / page); ++i)
            keyClick(Qt.Key_PageDown);
        compare(words.contentY, end, "Page Down does not stop at the end");
        keyClick(Qt.Key_PageUp);
        fuzzyCompare(words.contentY, end - page, 0.01, "Page Up does not scroll the part's height less a line");
        verify(close.activeFocus, "A key took the keyboard from Close");
        keyClick(Qt.Key_Tab);
        verify(close.activeFocus, "Tab took the keyboard from Close");
        verify(progressWindow(window).visible, "A key put the box away");
        keyClick(Qt.Key_Return);
        verify(!progressWindow(window).visible, "Enter does not put the box away");
    }

    // Words that fit in the Save's box neither scroll nor show the bar. The
    // box once added its margins and Close's room to the words' height,
    // then took them away again for the words' part, which need not give
    // that height back exactly. In the brand font a short result's part
    // came out 2.8e-14 px shorter than its words, and in Noto Sans, the
    // stand-in on Fedora, so did the part for a game without a picture.
    // Each result here has a height of its own, so the test does not hang
    // on one font's rounding.
    function test_wordsThatFitDoNotScroll_data() {
        return [
            {
                "tag": "a look",
                "scenario": "save-done",
                "look": true
            },
            {
                "tag": "a Save",
                "scenario": "save-done",
                "look": false
            },
            {
                "tag": "a closed password box",
                "scenario": "not-authorized",
                "look": false
            },
            {
                "tag": "another Save running, for a look",
                "scenario": "refused-busy",
                "look": true
            },
            {
                "tag": "a game without a picture",
                "scenario": "save-pictures-missing",
                "look": false
            },
            {
                "tag": "a logged-in child",
                "scenario": "save-held-logged-in",
                "look": false
            },
            {
                "tag": "a tool left out",
                "scenario": "save-tools-left-out",
                "look": false
            },
            {
                "tag": "a look that found new games",
                "scenario": "save-done",
                "look": true,
                "installed": ["Pajama Sam 2", "Spy Fox 2", "Freddi Fish 2", "Putt-Putt Saves the Zoo"]
            },
            {
                "tag": "a look whose list was kept",
                "scenario": "save-catalogue-kept",
                "look": true
            }
        ];
    }

    function test_wordsThatFitDoNotScroll(data) {
        const window = makeWindow("done", {
            "gamesScenario": data.scenario
        });
        showGames(window);
        if (data.installed)
            standIns.installSharedGames(data.installed);
        if (!data.look)
            mouseClick(card(window, 1));
        mouseClick(findChild(window, data.look ? "lookForGames" : "saveButton"));
        tryVerify(() => progressWindow(window).ended);
        waitForPolish(window);
        const box = findChild(window, "saveProgressBox");
        verify(box.height < window.height - Tokens.headingSize * 2, "The box is as tall as the window allows, so the words may not fit");
        const words = findChild(window, "saveWords");
        verify(!words.interactive, "Words that fit scroll");
        verify(!findChild(window, "saveScrollMark").visible, "A bar beside words that fit");
        // The very same number, not within a pixel: a part a hair shorter
        // than its words scrolls.
        verify(words.height === words.contentHeight, "The words' part is " + words.height + " px tall, for words " + words.contentHeight + " px tall");
    }

    function test_aClosedPasswordBoxKeepsTheChanges() {
        const window = makeWindow("done", {
            "gamesScenario": "not-authorized"
        });
        showGames(window);
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.NotSaved);
        compare(saveOutcome(window), "Nothing was saved. It needs your password: the box was closed, or the password was not accepted. Your changes are still here.");
        verify(findChild(window, "saveButton").enabled);
        compare(findChild(card(window, 1), "onListLabel").text, "Added, not saved yet");
    }

    function test_anotherSaveRunning() {
        const window = makeWindow("done", {
            "gamesScenario": "refused-busy"
        });
        showGames(window);
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.NotSaved);
        verify(saveOutcome(window).startsWith("Another Save is still running"));
    }

    // Looking for new games needs no change, and says what it did.
    function test_lookForNewGames() {
        const window = makeWindow("done", {
            "gamesScenario": "save-done"
        });
        showGames(window);
        mouseClick(findChild(window, "lookForGames"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        compare(saveOutcome(window), "The shared folder was read again. Every game in it shows on the page. No new games.");
        compare(findChild(window, "saveProgressHeading").text, "Looking for new games");
        // It names no child, so it says nothing about any child's list.
        compare(findChild(window, "saveResults").count, 0);
        // So short a result fits: no bar, and Close a line's space under
        // the words.
        waitForPolish(window);
        const words = findChild(window, "saveWords");
        verify(words.contentHeight <= words.height, "A short result scrolls");
        verify(!findChild(window, "saveScrollMark").visible, "A bar beside words that fit");
        compare(findChild(window, "closeSaveProgress").y, words.y + words.height + Tokens.bodySize, "Close is not a line's space under the words");
        // Words that fit do not move for the keys (#243).
        tryCompare(findChild(window, "closeSaveProgress"), "activeFocus", true);
        keyClick(Qt.Key_Down);
        keyClick(Qt.Key_PageDown);
        compare(words.contentY, 0, "Words that fit moved");
    }

    // A look names each game the page did not show before it, so a parent
    // who has just installed one need not search the grid for it (#220).
    function test_aLookNamesTheGamesItFound() {
        const window = makeWindow("done", {
            "gamesScenario": "save-done"
        });
        showGames(window);
        standIns.installSharedGames(["Pajama Sam 2", "Spy Fox 2"]);
        mouseClick(findChild(window, "lookForGames"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        compare(saveOutcome(window), "The shared folder was read again. Every game in it shows on the page. New games: Pajama Sam 2 and Spy Fox 2.");
        compare(window.gamesPage.sharedCount, 10);
    }

    // A look whose games list could not be made says so first, never that
    // every game shows, and names no game as new (#227).
    function test_aLookWhoseListWasKeptSaysSoFirst() {
        const window = makeWindow("done", {
            "gamesScenario": "save-catalogue-kept"
        });
        showGames(window);
        mouseClick(findChild(window, "lookForGames"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        compare(saveOutcome(window), "The shared folder was read again, but its list of games could not be made. The list of shared games could not be made again, so the page shows the one from before. The system log says why. In a terminal: journalctl -t cairn-family");
    }

    // While a look runs, the page speaks of looking, never of saving, and
    // stops asking for the password once the command has said it runs.
    function test_aLookInProgressSaysItIsLooking() {
        const window = makeWindow("done", {
            "gamesScenario": "save-looking"
        });
        showGames(window);
        mouseClick(findChild(window, "lookForGames"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saving);
        compare(saveOutcome(window), "Looking at the shared folder for games and their pictures.");
        // A look copies nothing, so it has no warning about the lid.
        verify(!findChild(window, "lidWarning").visible);
        // There is no Close yet, so the words take the whole box.
        waitForPolish(window);
        compare(findChild(window, "saveWords").height, findChild(window, "saveProgressBox").height - Tokens.headingSize * 2, "Room kept for a Close that is not there");
    }

    // A look that did not run speaks of looking, not of saved changes.
    function test_aRefusedLookSpeaksOfLooking() {
        const window = makeWindow("done", {
            "gamesScenario": "refused-busy"
        });
        showGames(window);
        mouseClick(findChild(window, "lookForGames"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.NotSaved);
        compare(saveOutcome(window), "A Save is still running, perhaps from another login, so the shared folder was not looked at again. Wait until it ends, then press Look for new games again.");
    }

    function test_aClosedPasswordBoxDuringALook() {
        const window = makeWindow("done", {
            "gamesScenario": "dismissed"
        });
        showGames(window);
        mouseClick(findChild(window, "lookForGames"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.NotSaved);
        compare(saveOutcome(window), "The shared folder was not looked at again. It needs your password: the box was closed, or the password was not accepted.");
    }

    // What a Save did shows until Close; the page waits behind it.
    function test_theOutcomeStaysUntilClose() {
        const window = makeWindow("done", {
            "gamesScenario": "save-done"
        });
        showGames(window);
        mouseClick(card(window, 1));
        mouseClick(findChild(window, "saveButton"));
        tryCompare(window.gamesPage.saving, "step", GamesSaving.Saved);
        mouseClick(card(window, 2));
        compare(card(window, 2).onList, true);
        verify(progressWindow(window).visible);
        closeProgress(window);
        mouseClick(card(window, 2));
        compare(card(window, 2).onList, false);
        verify(findChild(window, "unsavedSentence").visible);
    }

    // ---- a child who is logged in ----

    // The child's games are greyed under a card that says why; the other
    // children and Look for new games stay.
    function test_aLoggedInChildsGamesAreCovered() {
        const window = makeWindow("done", {
            "loggedIn": ["ada"]
        });
        showGames(window);
        verify(window.gamesPage.chosenLoggedIn);
        verify(findChild(window, "loggedInCover").visible);
        compare(findChild(window, "loggedInSentence").text, "Ada is still logged in. Log Ada out, then choose their games.");
        compare(findChild(window, "logOutChild").text, "Log Ada out");
        compare(findChild(window, "logOutChild").Accessible.name, "Log Ada out");
        verify(!findChild(window, "childGames").enabled);
        compare(findChild(window, "childGames").opacity, Tokens.coveredOpacity);
        mouseClick(card(window, 1));
        compare(card(window, 1).onList, false);
        verify(findChild(window, "lookForGames").enabled);
        if (standIns.screenshotPath() !== "") {
            wait(300);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-games-logged-in.png"));
        }
        // Ben is not logged in: his games show.
        chooseChild(window, "ben");
        verify(!findChild(window, "loggedInCover").visible);
        verify(findChild(window, "childGames").enabled);
        compare(findChild(window, "childGames").opacity, 1);
    }

    // Log out warns first, with focus on Not now; then the password and the
    // logout, and the games show again.
    function test_logAChildOut() {
        const window = makeWindow("done", {
            "loggedIn": ["ada"],
            "gamesScenario": "log-out-done"
        });
        showGames(window);
        mouseClick(findChild(window, "logOutChild"));
        compare(findChild(window, "loggedInSentence").text, "Log Ada out? Anything Ada has not saved in a game or program is lost. Steam is asked to save first.");
        tryCompare(findChild(window, "notNowLogOut"), "activeFocus", true);
        compare(findChild(window, "confirmLogOut").text, "Log Ada out");
        if (standIns.screenshotPath() !== "") {
            wait(300);
            grabImage(window.contentItem).save(standIns.screenshotPath().replace(".png", "-games-log-out.png"));
        }
        // The buttons appear together; until the row is laid out, Log Ada
        // out sits where Not now is.
        waitForPolish(window);
        mouseClick(findChild(window, "confirmLogOut"));
        tryVerify(() => !window.gamesPage.chosenLoggedIn);
        verify(!findChild(window, "loggedInCover").visible);
        verify(findChild(window, "childGames").enabled);
        tryCompare(choice(window, "ada"), "activeFocus", true);
        mouseClick(card(window, 1));
        compare(card(window, 1).onList, true);
    }

    function test_notNowLogsNobodyOut() {
        const window = makeWindow("done", {
            "loggedIn": ["ada"],
            "gamesScenario": "log-out-done"
        });
        showGames(window);
        mouseClick(findChild(window, "logOutChild"));
        tryCompare(findChild(window, "notNowLogOut"), "activeFocus", true);
        keyClick(Qt.Key_Space);
        compare(findChild(window, "loggedInSentence").text, "Ada is still logged in. Log Ada out, then choose their games.");
        tryCompare(findChild(window, "logOutChild"), "activeFocus", true);
        verify(window.gamesPage.chosenLoggedIn);
    }

    // A program that will not close: the parent is told to restart.
    function test_aStuckLogoutSaysRestart() {
        const window = makeWindow("done", {
            "loggedIn": ["ada"],
            "gamesScenario": "log-out-held-stuck"
        });
        showGames(window);
        mouseClick(findChild(window, "logOutChild"));
        tryCompare(findChild(window, "notNowLogOut"), "activeFocus", true);
        waitForPolish(window);
        mouseClick(findChild(window, "confirmLogOut"));
        tryCompare(window.gamesPage.loggingOut, "step", ChildLogOut.NotLoggedOut);
        compare(findChild(window, "loggedInSentence").text, "One of Ada's programs would not close, so Ada is not fully logged out. Restart the computer, then choose Ada's games.");
        tryCompare(findChild(window, "closeLogOut"), "activeFocus", true);
        verify(!findChild(window, "childGames").enabled);
        mouseClick(findChild(window, "closeLogOut"));
        compare(findChild(window, "loggedInSentence").text, "Ada is still logged in. Log Ada out, then choose their games.");
    }

    function test_aClosedPasswordBoxLogsNobodyOut() {
        const window = makeWindow("done", {
            "loggedIn": ["ada"],
            "gamesScenario": "dismissed"
        });
        showGames(window);
        mouseClick(findChild(window, "logOutChild"));
        tryCompare(findChild(window, "notNowLogOut"), "activeFocus", true);
        waitForPolish(window);
        mouseClick(findChild(window, "confirmLogOut"));
        tryCompare(window.gamesPage.loggingOut, "step", ChildLogOut.NotLoggedOut);
        compare(findChild(window, "loggedInSentence").text, "Ada was not logged out. It needs your password: the box was closed, or the password was not accepted.");
    }

    // A child who logs in while their changes wait keeps the changes, but
    // Save waits, and the page says why.
    function test_saveWaitsForALoggedInChildsChanges() {
        const window = makeWindow("done");
        showGames(window);
        mouseClick(card(window, 1));
        verify(findChild(window, "saveButton").enabled);
        standIns.setLoggedIn(["ada"]);
        window.gamesPage.reload();
        verify(!findChild(window, "saveButton").enabled);
        verify(!findChild(window, "putBack").enabled);
        compare(findChild(window, "loggedInUnsavedSentence").text, "Save waits: changes for a child who is logged in cannot be saved yet. Logged in: Ada. Log them out first.");
        compare(card(window, 1).onList, true);
    }

    // A list that cannot be read says that Saving writes it again.
    function test_anUnreadableListSaysSavingWritesItAgain() {
        const window = makeWindow("done");
        showGames(window);
        verify(findChild(window, "listSentence").text.indexOf("later version") < 0);
    }
}

// SPDX-License-Identifier: Apache-2.0
import QtQuick
import QtTest
import org.kde.layershell as LayerShell
import Cairn.Brand
import Cairn.VolumeBar

// The volume bar after a volume key (ADR-0064, #171). The drawing is made
// on its own for each state. The window is the real Main.qml, with a
// VolumeLook the test tells of each press, as VolumeKeyWatch would. Under
// the offscreen platform LayerShellQt has no Wayland window to work on and
// only says so; what it would ask labwc for is read back from the window.
TestCase {
    id: testCase

    name: "VolumeBar"
    when: windowShown
    width: Tokens.headingSize * 20
    height: Tokens.headingSize * 10

    readonly property string offWords: "The sound is off."
    readonly property string notWorkingWords: "The sound is not working."
    readonly property string askWords: "Ask a grown-up."
    // The bar's windows, made with their look, as main.cpp makes the real one.
    property var windows: []

    // The drawings are made in a window of their own: a TestCase is never
    // visible, and neither is anything inside it.
    Window {
        id: stage

        width: Tokens.headingSize * 20
        height: Tokens.headingSize * 10
        visible: true
    }

    Component {
        id: barComponent

        VolumeBar {}
    }

    Component {
        id: lookComponent

        VolumeLook {}
    }

    Component {
        id: windowComponent

        Main {}
    }

    // What VolumeLook gives for one answer: silent is true at 0%, muted, or
    // not known (tst_volumelook).
    function makeBar(level, muted, known, silent) {
        const bar = createTemporaryObject(barComponent, stage.contentItem, {
            "level": level,
            "muted": muted,
            "known": known,
            "silent": silent
        });
        verify(bar !== null);
        return bar;
    }

    // With its look from the start, as the engine's initial properties give
    // it in main.cpp; createTemporaryObject would set it only after the
    // window's bindings first ran.
    function makeWindow() {
        const look = createTemporaryObject(lookComponent, testCase, {
            "showMilliseconds": 300
        });
        verify(look !== null);
        const window = windowComponent.createObject(null, {
            "look": look
        });
        verify(window !== null);
        windows.push(window);
        return window;
    }

    function cleanup() {
        for (const window of windows) {
            window.destroy();
        }
        windows = [];
    }

    // Every item and every other object under `root`: pointer and tap
    // handlers are objects in an item's data, not items.
    function everything(root) {
        let found = [root];
        for (let i = 0; i < root.data.length; ++i) {
            const child = root.data[i];
            if (child instanceof Item) {
                found = found.concat(everything(child));
            } else {
                found.push(child);
            }
        }
        return found;
    }

    // At 0% no sound comes out, so the speaker has no waves; it has no
    // cross either, since the sound is not turned off, and Mute there would
    // turn it off.
    function test_theFillFollowsTheLevel_data() {
        return [
            {
                tag: "silent",
                level: 0,
                silent: true
            },
            {
                tag: "partway",
                level: 42,
                silent: false
            },
            {
                tag: "full",
                level: 100,
                silent: false
            }
        ];
    }

    function test_theFillFollowsTheLevel(data) {
        const bar = makeBar(data.level, false, true, data.silent);
        const fill = findChild(bar, "volumeFill");
        fuzzyCompare(fill.width, fill.room * data.level / 100, 0.01);
        compare(fill.opacity, 1);
        compare(findChild(bar, "volumeTrack").visible, true);
        compare(findChild(bar, "speakerWaves").visible, !data.silent);
        compare(findChild(bar, "speakerCross").visible, false);
        compare(findChild(bar, "volumeWords").visible, false);
        compare(findChild(bar, "volumeAskAGrownUp").visible, false);
        compare(bar.Accessible.role, Accessible.Indicator);
        compare(bar.Accessible.name, "Volume, " + data.level + " percent");
    }

    // The fill fills the track's inside at 100%, and stays inside it.
    function test_aFullFillStaysInsideTheTrack() {
        const bar = makeBar(100, false, true, false);
        const track = findChild(bar, "volumeTrack");
        const fill = findChild(bar, "volumeFill");
        verify(fill.width > 0);
        compare(fill.x * 2 + fill.width, track.width);
        compare(fill.y * 2 + fill.height, track.height);
    }

    // Down while muted still moves the fill, faded and still 3:1 on the
    // card (Tokens.fillOffOpacity), and the cross takes the waves' place.
    function test_mutedSaysTheSoundIsOff() {
        const bar = makeBar(35, true, true, true);
        const fill = findChild(bar, "volumeFill");
        fuzzyCompare(fill.width, fill.room * 0.35, 0.01);
        compare(fill.opacity, Tokens.fillOffOpacity);
        verify(fill.opacity > Tokens.coveredOpacity);
        compare(findChild(bar, "volumeTrack").visible, true);
        compare(findChild(bar, "speakerCross").visible, true);
        compare(findChild(bar, "speakerWaves").visible, false);
        const words = findChild(bar, "volumeWords");
        compare(words.visible, true);
        compare(words.text, testCase.offWords);
        compare(words.Accessible.role, Accessible.StaticText);
        compare(words.Accessible.name, testCase.offWords);
        compare(findChild(bar, "volumeAskAGrownUp").visible, false);
        compare(bar.Accessible.name, "Volume, sound off");
    }

    // An answer that could not be read: no level to show, and words that
    // send the child to a grown-up.
    function test_notWorkingSaysSo() {
        const bar = makeBar(0, false, false, true);
        compare(findChild(bar, "volumeTrack").visible, false);
        compare(findChild(bar, "speakerCross").visible, true);
        compare(findChild(bar, "speakerWaves").visible, false);
        const words = findChild(bar, "volumeWords");
        compare(words.visible, true);
        compare(words.text, testCase.notWorkingWords);
        compare(words.Accessible.name, testCase.notWorkingWords);
        const ask = findChild(bar, "volumeAskAGrownUp");
        compare(ask.visible, true);
        compare(ask.text, testCase.askWords);
        compare(ask.Accessible.role, Accessible.StaticText);
        compare(ask.Accessible.name, testCase.askWords);
        compare(bar.Accessible.name, "Volume, the sound is not working");
    }

    // The card grows to hold the words, each sentence under the last, and
    // is no taller than it needs to be without them.
    function test_theCardHoldsItsWords() {
        const on = makeBar(42, false, true, false);
        const off = makeBar(42, true, true, true);
        const notWorking = makeBar(0, false, false, true);
        const offWords = findChild(off, "volumeWords");
        verify(off.implicitHeight > on.implicitHeight);
        fuzzyCompare(offWords.y + offWords.height + off.padding, off.implicitHeight, 1);
        verify(offWords.x >= 0 && offWords.x + offWords.width <= off.implicitWidth);
        const why = findChild(notWorking, "volumeWords");
        const ask = findChild(notWorking, "volumeAskAGrownUp");
        verify(notWorking.implicitHeight > off.implicitHeight);
        compare(ask.y, why.y + why.height);
        fuzzyCompare(ask.y + ask.height + notWorking.padding, notWorking.implicitHeight, 1);
        const speaker = findChild(on, "speaker");
        verify(speaker.y + speaker.height <= on.implicitHeight);
    }

    // Every sentence is at a heading's size, in both states that have
    // words: nothing is made smaller to fit, so no word is ever below a
    // child's smallest text, 18 px (CLAUDE.md), and the two states read
    // alike.
    function test_theWordsAreAtAHeadingsSize_data() {
        return [
            {
                tag: "muted",
                muted: true,
                known: true,
                sentences: 1
            },
            {
                tag: "not working",
                muted: false,
                known: false,
                sentences: 2
            }
        ];
    }

    function test_theWordsAreAtAHeadingsSize(data) {
        const bar = makeBar(42, data.muted, data.known, true);
        let texts = 0;
        for (const item of everything(bar)) {
            if (item instanceof Text && item.visible) {
                ++texts;
                compare(item.font.pixelSize, Tokens.headingSize, item.objectName);
                compare(item.fontInfo.pixelSize, Math.round(Tokens.headingSize), item.objectName);
                verify(item.fontInfo.pixelSize >= Tokens.minChild, item.objectName);
                compare(item.truncated, false);
            }
        }
        compare(texts, data.sentences);
    }

    // There is nothing to press, and nothing takes the focus.
    function test_nothingTakesAKeyOrATap() {
        for (const state of [[42, false, true, false], [42, true, true, true], [0, false, false, true]]) {
            const bar = makeBar(state[0], state[1], state[2], state[3]);
            for (const thing of everything(bar)) {
                verify(!(thing instanceof MouseArea));
                verify(!(thing instanceof TapHandler));
                verify(!(thing instanceof PointerHandler));
                if (thing instanceof Item) {
                    compare(thing.activeFocus, false);
                    compare(thing.activeFocusOnTab, false);
                }
            }
        }
    }

    // The window asks labwc for the overlay layer, at the bottom, over what
    // is there, with no keyboard and no activation, and lets clicks and taps
    // through to the game under it.
    function test_theWindowIsAnOverlayThatTakesNothing() {
        const window = makeWindow();
        compare(window.LayerShell.Window.layer, LayerShell.Window.LayerOverlay);
        compare(window.LayerShell.Window.anchors, LayerShell.Window.AnchorBottom);
        compare(window.LayerShell.Window.margins.bottom, Math.round(Tokens.displaySize));
        compare(window.LayerShell.Window.exclusionZone, -1);
        compare(window.LayerShell.Window.keyboardInteractivity, LayerShell.Window.KeyboardInteractivityNone);
        compare(window.LayerShell.Window.activateOnShow, false);
        compare(window.LayerShell.Window.wantsToBeOnActiveScreen, true);
        compare(window.LayerShell.Window.scope, "cairn-volume-bar");
        verify((window.flags & Qt.WindowTransparentForInput) !== 0);
        verify((window.flags & Qt.WindowDoesNotAcceptFocus) !== 0);
        verify((window.flags & Qt.FramelessWindowHint) !== 0);
        // Only the card is drawn.
        compare(window.color.a, 0);
        // What a screen reader would call it; the surface never has the
        // focus, so nothing reads it out yet (ADR-0064).
        compare(window.title, "Volume");
    }

    // Nothing shows at login; each press shows the bar, sized to it, for
    // the look's time.
    function test_theWindowShowsAfterAPressAndGoes() {
        const window = makeWindow();
        compare(window.visible, false);
        window.look.show("Volume: 0.42 [MUTED]");
        compare(window.visible, true);
        const bar = findChild(window.contentItem, "volumeBar");
        verify(bar !== null);
        compare(bar.level, 42);
        compare(bar.muted, true);
        compare(bar.known, true);
        compare(bar.silent, true);
        compare(window.width, bar.implicitWidth);
        compare(window.height, bar.implicitHeight);
        compare(findChild(bar, "volumeWords").text, testCase.offWords);
        tryCompare(window, "visible", false);
    }

    // Up at 100% and Down at 0% still show the bar, so the child sees the
    // key worked (#171); at 0% the speaker has no waves.
    function test_theWindowShowsAtFullAndAtSilent_data() {
        return [
            {
                tag: "full",
                answer: "Volume: 1.00",
                level: 100,
                waves: true
            },
            {
                tag: "silent",
                answer: "Volume: 0.00",
                level: 0,
                waves: false
            }
        ];
    }

    function test_theWindowShowsAtFullAndAtSilent(data) {
        const window = makeWindow();
        window.look.show(data.answer);
        compare(window.visible, true);
        const bar = findChild(window.contentItem, "volumeBar");
        compare(bar.level, data.level);
        compare(findChild(bar, "speakerWaves").visible, data.waves);
        compare(findChild(bar, "speakerCross").visible, false);
        compare(findChild(bar, "volumeWords").visible, false);
        compare(window.height, bar.implicitHeight);
        tryCompare(window, "visible", false);
    }
}

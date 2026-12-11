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
    readonly property string notWorkingWords: "The sound is not working. Ask a grown-up."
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

    function makeBar(level, muted, known) {
        const bar = createTemporaryObject(barComponent, stage.contentItem, {
            "level": level,
            "muted": muted,
            "known": known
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

    function test_theFillFollowsTheLevel_data() {
        return [
            {
                tag: "silent",
                level: 0
            },
            {
                tag: "partway",
                level: 42
            },
            {
                tag: "full",
                level: 100
            }
        ];
    }

    function test_theFillFollowsTheLevel(data) {
        const bar = makeBar(data.level, false, true);
        const fill = findChild(bar, "volumeFill");
        fuzzyCompare(fill.width, fill.room * data.level / 100, 0.01);
        compare(fill.opacity, 1);
        compare(findChild(bar, "volumeTrack").visible, true);
        compare(findChild(bar, "speakerWaves").visible, true);
        compare(findChild(bar, "speakerCross").visible, false);
        compare(findChild(bar, "volumeWords").visible, false);
        compare(bar.Accessible.role, Accessible.Indicator);
        compare(bar.Accessible.name, "Volume, " + data.level + " percent");
    }

    // The fill fills the track's inside at 100%, and stays inside it.
    function test_aFullFillStaysInsideTheTrack() {
        const bar = makeBar(100, false, true);
        const track = findChild(bar, "volumeTrack");
        const fill = findChild(bar, "volumeFill");
        verify(fill.width > 0);
        compare(fill.x * 2 + fill.width, track.width);
        compare(fill.y * 2 + fill.height, track.height);
    }

    // Down while muted still moves the fill, under a cover, and the cross
    // takes the waves' place.
    function test_mutedSaysTheSoundIsOff() {
        const bar = makeBar(35, true, true);
        const fill = findChild(bar, "volumeFill");
        fuzzyCompare(fill.width, fill.room * 0.35, 0.01);
        compare(fill.opacity, Tokens.coveredOpacity);
        compare(findChild(bar, "volumeTrack").visible, true);
        compare(findChild(bar, "speakerCross").visible, true);
        compare(findChild(bar, "speakerWaves").visible, false);
        const words = findChild(bar, "volumeWords");
        compare(words.visible, true);
        compare(words.text, testCase.offWords);
        compare(words.Accessible.role, Accessible.StaticText);
        compare(words.Accessible.name, testCase.offWords);
        compare(bar.Accessible.name, "Volume, sound off");
    }

    // An answer that could not be read: no level to show, and words that
    // send the child to a grown-up.
    function test_notWorkingSaysSo() {
        const bar = makeBar(0, false, false);
        compare(findChild(bar, "volumeTrack").visible, false);
        compare(findChild(bar, "speakerCross").visible, true);
        compare(findChild(bar, "speakerWaves").visible, false);
        const words = findChild(bar, "volumeWords");
        compare(words.visible, true);
        compare(words.text, testCase.notWorkingWords);
        compare(words.Accessible.name, testCase.notWorkingWords);
        compare(bar.Accessible.name, "Volume, the sound is not working");
    }

    // The card grows to hold the words, and is no taller than it needs to
    // be without them.
    function test_theCardHoldsItsWords() {
        const on = makeBar(42, false, true);
        const off = makeBar(42, true, true);
        const words = findChild(off, "volumeWords");
        verify(off.implicitHeight > on.implicitHeight);
        verify(words.y + words.height <= off.implicitHeight);
        verify(words.x >= 0 && words.x + words.width <= off.implicitWidth);
        const speaker = findChild(on, "speaker");
        verify(speaker.y + speaker.height <= on.implicitHeight);
    }

    // A child's smallest text is 18 px (CLAUDE.md), even when the words are
    // made smaller to fit.
    function test_noWordsAreSmallerThanAChildsSmallest_data() {
        return [
            {
                tag: "muted",
                muted: true,
                known: true
            },
            {
                tag: "not working",
                muted: false,
                known: false
            }
        ];
    }

    function test_noWordsAreSmallerThanAChildsSmallest(data) {
        const bar = makeBar(42, data.muted, data.known);
        let texts = 0;
        for (const item of everything(bar)) {
            if (item instanceof Text && item.visible) {
                ++texts;
                verify(item.font.pixelSize >= Tokens.minChild, item.objectName);
                verify(item.minimumPixelSize >= Tokens.minChild, item.objectName);
                verify(item.fontInfo.pixelSize >= Tokens.minChild, item.objectName);
                verify(item.lineCount <= 2, item.objectName);
                compare(item.truncated, false);
            }
        }
        compare(texts, 1);
    }

    // There is nothing to press, and nothing takes the focus.
    function test_nothingTakesAKeyOrATap() {
        for (const state of [[42, false, true], [42, true, true], [0, false, false]]) {
            const bar = makeBar(state[0], state[1], state[2]);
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
        compare(window.width, bar.implicitWidth);
        compare(window.height, bar.implicitHeight);
        compare(findChild(bar, "volumeWords").text, testCase.offWords);
        tryCompare(window, "visible", false);
    }
}

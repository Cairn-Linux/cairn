// SPDX-License-Identifier: Apache-2.0
import QtQuick
import Cairn.Brand

// Restart and Power off along the bottom of the login screen (ADR-0063).
// Anyone may press them, so each asks once before it acts, and the
// question starts on Back: a stray key does nothing.
//
// After the yes, the computer takes a few seconds to go. The screen says
// so and has nothing left to press, as the launcher's Log out does: on
// the laptop (2026-10-18) a screen that stayed the same read as a press
// that did nothing, and a child pressed again and again. If the screen is
// still here when the wait runs out, the computer did not go, and the
// tiles come back.
Item {
    id: power

    // What SDDM says this computer can do.
    property bool canRestart: false
    property bool canPowerOff: false
    // How long the screen waits for the computer to go. Tests set it short.
    property int waitMilliseconds: 30000
    // The question showing: "restart", "powerOff", or "" for none.
    property string asking: ""
    // After the yes, until the computer goes or the wait runs out:
    // "restart", "powerOff", or "" for neither.
    property string going: ""
    // What had the focus before the question: the button itself after a
    // key, or the tile or password field that had it before a tap.
    property Item cameFrom: null
    // The height along the bottom that the rest of the screen keeps clear:
    // a row of buttons, the margin under it and as much again above it.
    readonly property real keptClear: Tokens.headingSize * 4

    signal restartConfirmed
    signal powerOffConfirmed
    // The wait ran out and the screen is still here.
    signal didNotFinish(string what)

    // A screen reader can press a hidden button: nothing asks again while
    // a question shows or the computer goes.
    function ask(what, from) {
        if (power.asking !== "" || power.going !== "")
            return;
        power.cameFrom = power.Window.activeFocusItem ?? from;
        power.asking = what;
        backButton.forceActiveFocus();
    }

    // Back and Escape: the focus goes back where it was.
    function stopAsking() {
        if (power.asking === "")
            return;
        const back = power.cameFrom;
        power.asking = "";
        power.cameFrom = null;
        if (back && back.visible && back.enabled)
            back.forceActiveFocus();
    }

    // The question closes, and the screen says what is happening, in the
    // same press that calls SDDM. A second press or a held key finds
    // nothing left to press. Nothing calls SDDM during a login, whatever
    // pressed the button.
    function confirm() {
        if (!power.enabled || power.asking === "")
            return;
        const what = power.asking;
        power.going = what;
        power.asking = "";
        power.cameFrom = null;
        goingWords.forceActiveFocus();
        waiting.start();
        if (what === "restart")
            power.restartConfirmed();
        else
            power.powerOffConfirmed();
    }

    Timer {
        id: waiting

        interval: power.waitMilliseconds
        onTriggered: {
            const what = power.going;
            power.going = "";
            power.didNotFinish(what);
        }
    }

    // Bottom right. Hidden while a question shows, so a second tap here
    // lands on bare ground.
    Row {
        objectName: "powerButtons"
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Tokens.headingSize
        spacing: Tokens.headingSize
        visible: power.asking === "" && power.going === ""

        TextButton {
            id: restartButton

            objectName: "restartButton"
            text: qsTr("Restart")
            visible: power.canRestart
            onActivated: power.ask("restart", restartButton)
        }

        TextButton {
            id: powerOffButton

            objectName: "powerOffButton"
            text: qsTr("Power off")
            visible: power.canPowerOff
            onActivated: power.ask("powerOff", powerOffButton)
        }
    }

    // Bottom left, away from the buttons that opened it, so a double tap
    // never reaches its second button. The tiles stay. The question closes
    // once the focus goes elsewhere: by Tab, by a tap on a tile or the
    // password field, or when a login starts and turns the buttons off. So
    // it never waits behind a login.
    FocusScope {
        id: question

        objectName: "powerQuestion"
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: Tokens.headingSize
        width: questionRow.width
        height: questionRow.height
        visible: power.asking !== ""

        Accessible.role: Accessible.Dialog
        Accessible.name: questionText.text

        Keys.onEscapePressed: power.stopAsking()

        onActiveFocusChanged: {
            if (!question.activeFocus)
                power.asking = "";
        }

        Row {
            id: questionRow

            spacing: Tokens.headingSize

            Text {
                id: questionText

                objectName: "powerQuestionText"
                anchors.verticalCenter: parent.verticalCenter
                text: power.asking === "restart" ? qsTr("Restart the computer?") : qsTr("Power off the computer?")
                font.family: Tokens.fontFamily
                font.pixelSize: Tokens.headingSize
                font.weight: Tokens.weightBold
                color: Tokens.inkLabel
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }

            TextButton {
                id: backButton

                objectName: "powerBackButton"
                text: qsTr("Back")
                accessibleName: power.asking === "restart" ? qsTr("Back, do not restart") : qsTr("Back, do not power off")
                onActivated: power.stopAsking()
            }

            TextButton {
                objectName: "powerConfirmButton"
                text: power.asking === "restart" ? qsTr("Restart") : qsTr("Power off")
                onActivated: power.confirm()
            }
        }
    }

    // In place of the tiles after the yes. It has the focus, so keys land
    // here and do nothing.
    Text {
        id: goingWords

        objectName: "powerGoing"
        anchors.centerIn: parent
        width: parent.width - Tokens.headingSize * 2
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        visible: power.going !== ""
        text: power.going === "restart" ? qsTr("Restarting.") : qsTr("Powering off.")
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.displaySize
        font.weight: Tokens.weightBold
        color: Tokens.linkOnInk
        Accessible.role: Accessible.StaticText
        Accessible.name: text
    }
}

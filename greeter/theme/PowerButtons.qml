// SPDX-License-Identifier: Apache-2.0
import QtQuick
import Cairn.Brand

// Restart and Power off along the bottom of the login screen (ADR-0061).
// Anyone may press them, so each asks once before it acts, and the
// question starts on Back: a stray tap or key does nothing.
Item {
    id: power

    // What SDDM says this computer can do.
    property bool canRestart: false
    property bool canPowerOff: false
    // The question showing: "restart", "powerOff", or "" for none.
    property string asking: ""
    // The button that asked, which gets the focus back afterwards.
    property Item askedFrom: null

    signal restartConfirmed
    signal powerOffConfirmed

    function ask(what, from) {
        power.asking = what;
        power.askedFrom = from;
        backButton.forceActiveFocus();
    }

    function stopAsking() {
        power.asking = "";
        if (power.askedFrom)
            power.askedFrom.forceActiveFocus();
    }

    // The question closes before the call, so a second press or a held
    // key lands on a button that only asks again.
    function confirm() {
        const what = power.asking;
        power.stopAsking();
        if (what === "restart")
            power.restartConfirmed();
        else if (what === "powerOff")
            power.powerOffConfirmed();
    }

    // Bottom right. Hidden while a question shows, so the question is the
    // only thing to answer, and a second tap here lands on bare ground.
    Row {
        objectName: "powerButtons"
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Tokens.headingSize
        spacing: Tokens.headingSize
        visible: power.asking === ""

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
    // never reaches its second button.
    Row {
        objectName: "powerQuestion"
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: Tokens.headingSize
        spacing: Tokens.headingSize
        visible: power.asking !== ""

        Accessible.role: Accessible.Grouping
        Accessible.name: question.text

        Keys.onEscapePressed: power.stopAsking()

        Text {
            id: question

            objectName: "powerQuestionText"
            anchors.verticalCenter: parent.verticalCenter
            text: power.asking === "restart" ? qsTr("Restart the computer?") : qsTr("Power off the computer?")
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.minChild
            color: Tokens.inkLabel
            Accessible.role: Accessible.StaticText
            Accessible.name: text
        }

        TextButton {
            id: backButton

            objectName: "powerBackButton"
            text: qsTr("Back")
            onActivated: power.stopAsking()
        }

        TextButton {
            objectName: "powerConfirmButton"
            text: power.asking === "restart" ? qsTr("Restart") : qsTr("Power off")
            onActivated: power.confirm()
        }
    }
}

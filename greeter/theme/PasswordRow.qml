// SPDX-License-Identifier: Apache-2.0
import QtQuick
import Cairn.Brand

// The password field under a tile that asks for one, with a way in and a way
// back. Parent-facing, so plain and a little longer is fine.
Column {
    id: row

    required property string displayName

    signal submitted(string password)
    signal cancelled

    spacing: Tokens.headingSize / 2

    Accessible.role: Accessible.Grouping
    Accessible.name: qsTr("Password for %1").arg(row.displayName)

    function takeFocus() {
        field.forceActiveFocus();
    }

    function clear() {
        field.text = "";
    }

    // An empty field is not a try: sending it would count as a wrong
    // password towards the lockout.
    function submit() {
        if (field.text.length > 0)
            row.submitted(field.text);
    }

    Rectangle {
        objectName: "passwordBox"
        anchors.horizontalCenter: parent.horizontalCenter
        width: Tokens.displaySize * 8
        height: Tokens.headingSize * 2
        radius: Tokens.radiusSm
        color: Tokens.card
        border.color: field.activeFocus ? Tokens.focusOnInk : Tokens.line
        border.width: Tokens.focusWidth

        TextInput {
            id: field

            // The keys pressed in this field since it got the focus. A key
            // can come here already held: on Restart's or Power off's Back,
            // or on a tile. Its repeats are not the field's, so they do not
            // send the password, add to it or close the row.
            property var pressedHere: []

            objectName: "passwordField"
            anchors.fill: parent
            anchors.leftMargin: Tokens.headingSize / 2
            anchors.rightMargin: Tokens.headingSize / 2
            verticalAlignment: TextInput.AlignVCenter
            echoMode: TextInput.Password
            activeFocusOnTab: true
            font.family: Tokens.fontFamily
            font.pixelSize: Tokens.headingSize
            color: Tokens.paperLabel
            clip: true

            Accessible.role: Accessible.EditableText
            Accessible.name: qsTr("Password for %1").arg(row.displayName)
            Accessible.passwordEdit: true

            onActiveFocusChanged: field.pressedHere = []
            Keys.onPressed: event => {
                if (!event.isAutoRepeat)
                    field.pressedHere.push(event.key);
                // A held Tab goes on past the field.
                if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)
                    return;
                event.accepted = true;
                if (!field.pressedHere.includes(event.key))
                    return;
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                    row.submit();
                else if (event.key === Qt.Key_Escape)
                    row.cancelled();
                else
                    event.accepted = false;
            }

            // As wide as the field, so a long name ends in an ellipsis
            // instead of being cut off at the field's edge.
            Text {
                objectName: "passwordPlaceholder"
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                elide: Text.ElideRight
                text: qsTr("Password for %1").arg(row.displayName)
                font: field.font
                color: Tokens.fjord
                visible: field.text.length === 0
            }
        }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Tokens.headingSize

        TextButton {
            objectName: "backButton"
            text: qsTr("Back")
            onActivated: row.cancelled()
        }

        TextButton {
            objectName: "logInButton"
            text: qsTr("Log in")
            onActivated: row.submit()
        }
    }
}

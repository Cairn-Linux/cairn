// SPDX-License-Identifier: Apache-2.0
import QtQuick
import Cairn.Brand

// A plain word on the dark ground that does one thing.
Rectangle {
    id: button

    property alias text: label.text
    // What a screen reader says: the word on the button, unless another
    // button on the screen has the same word.
    property string accessibleName: label.text

    signal activated

    // A held key repeats. Only the first press counts, so a held key
    // presses one button once, never the next button the focus moves to.
    function keyPressed(event) {
        if (!event.isAutoRepeat)
            button.activated();
    }

    width: label.implicitWidth + Tokens.headingSize * 2
    height: Tokens.headingSize * 2
    radius: Tokens.radiusSm
    color: Tokens.fjord
    border.color: Tokens.focusOnInk
    border.width: button.activeFocus ? Tokens.focusWidth : 0
    activeFocusOnTab: true

    Accessible.role: Accessible.Button
    Accessible.name: button.accessibleName
    // A screen reader's press does not check `enabled` by itself.
    Accessible.onPressAction: {
        if (button.enabled)
            button.activated();
    }

    Keys.onReturnPressed: event => button.keyPressed(event)
    Keys.onEnterPressed: event => button.keyPressed(event)
    Keys.onSpacePressed: event => button.keyPressed(event)

    Text {
        id: label

        anchors.centerIn: parent
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.minChild
        font.weight: Tokens.weightBold
        color: Tokens.machineLabel
    }

    MouseArea {
        anchors.fill: parent
        onClicked: button.activated()
    }
}

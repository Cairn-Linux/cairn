// SPDX-License-Identifier: Apache-2.0
import QtQuick
import Cairn.Brand

// A sentence or two on the Notices page outside its cards; gone when empty.
Text {
    id: words

    // Whether the keyboard stops here, as at a notice: for the words at an
    // end of the page, or in place of a list with nothing in it.
    property bool stop: false

    // A key pressed while the keyboard is here, for the page.
    signal keyPressed(var event)

    visible: text !== ""
    wrapMode: Text.WordWrap
    textFormat: Text.PlainText
    font.family: Tokens.fontFamily
    font.pixelSize: Tokens.bodySize
    lineHeight: Tokens.bodyLineHeight
    color: Tokens.paperLabel
    activeFocusOnTab: words.stop
    Accessible.role: Accessible.StaticText
    Accessible.name: words.text
    Accessible.focusable: words.stop
    Keys.onPressed: event => words.keyPressed(event)

    Rectangle {
        anchors.fill: parent
        anchors.margins: -Tokens.focusOffset - Tokens.focusWidth
        radius: Tokens.radiusSm
        color: Qt.alpha(Tokens.focus, 0)
        border.width: Tokens.focusWidth
        border.color: Tokens.focus
        visible: words.activeFocus
        Accessible.ignored: true
    }
}

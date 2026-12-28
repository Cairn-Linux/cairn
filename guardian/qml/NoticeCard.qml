// SPDX-License-Identifier: Apache-2.0
import QtQuick
import Cairn.Brand

// One notice on the Notices page (ADR-0054): a few sentences in a box the
// keyboard can stop at. Its words are plain text, never markup.
Rectangle {
    id: card

    required property string modelData

    // A key pressed on the card, for the page to scroll or go on with.
    signal keyPressed(var event)

    height: words.implicitHeight + Tokens.bodySize * 2
    radius: Tokens.radiusSm
    color: Tokens.card
    border.color: Tokens.line
    border.width: Tokens.strokeHairline
    activeFocusOnTab: true
    Accessible.role: Accessible.StaticText
    Accessible.name: card.modelData
    Accessible.focusable: true
    Keys.onPressed: event => card.keyPressed(event)

    Rectangle {
        anchors.fill: parent
        anchors.margins: -Tokens.focusOffset - Tokens.focusWidth
        radius: card.radius + Tokens.focusOffset + Tokens.focusWidth
        color: Qt.alpha(Tokens.focus, 0)
        border.width: Tokens.focusWidth
        border.color: Tokens.focus
        visible: card.activeFocus
        Accessible.ignored: true
    }

    Text {
        id: words

        objectName: "noticeText"
        x: Tokens.bodySize
        y: Tokens.bodySize
        width: parent.width - Tokens.bodySize * 2
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        text: card.modelData
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.bodySize
        lineHeight: Tokens.bodyLineHeight
        color: Tokens.text
        Accessible.ignored: true
    }
}

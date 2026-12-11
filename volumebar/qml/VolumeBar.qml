// SPDX-License-Identifier: Apache-2.0
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Cairn.Brand

// What the volume bar draws (ADR-0064, #171): a drawn speaker, a track whose
// fill shows how loud the sound is, and words only when the sound is off or
// not working. A child who cannot read sees the fill, and the speaker's
// waves only while sound comes out: none at 0%, and a cross in their place
// while the sound is off or not working, as on a phone or a tablet. The
// words are for children who read and for grown-ups. Nothing moves, flashes
// or changes colour (ADR-0028), and there is nothing to press.
Rectangle {
    id: bar

    // From VolumeLook: how loud, from 0 to 100, whether the sound is off,
    // whether wpctl's answer could be read at all, and whether any sound
    // comes out.
    required property int level
    required property bool muted
    required property bool known
    required property bool silent

    readonly property real padding: Tokens.headingSize / 2
    readonly property bool saysWhy: muted || !known
    readonly property real wordsHeight: why.implicitHeight + (known ? 0 : ask.implicitHeight)

    implicitWidth: Tokens.headingSize * 14
    // In whole pixels: it sizes the window, which has no half pixels.
    implicitHeight: Math.ceil(padding + speaker.height + (saysWhy ? padding + wordsHeight : 0) + padding)
    color: Tokens.darkGround
    radius: Tokens.radiusCard

    Accessible.role: Accessible.Indicator
    Accessible.name: {
        if (!known) {
            //: Read out for the volume bar when the computer could not tell how loud the sound is.
            return qsTr("Volume, the sound is not working");
        }
        if (muted) {
            //: Read out for the volume bar when the sound is turned off.
            return qsTr("Volume, sound off");
        }
        //: Read out for the volume bar. %1 is how loud the sound is, from 0 to 100.
        return qsTr("Volume, %1 percent").arg(level);
    }

    // A speaker facing right: a box and a cone, then its waves while sound
    // comes out, or a cross in their place while it is off or not working.
    Item {
        id: speaker

        objectName: "speaker"
        x: bar.padding
        y: bar.padding
        width: Tokens.headingSize * 1.25
        height: Tokens.headingSize

        Shape {
            anchors.fill: parent
            antialiasing: true

            ShapePath {
                strokeWidth: -1
                fillColor: Tokens.inkLabel
                startX: 0
                startY: speaker.height * 0.32

                PathLine {
                    x: speaker.height * 0.25
                    y: speaker.height * 0.32
                }
                PathLine {
                    x: speaker.height * 0.6
                    y: speaker.height * 0.05
                }
                PathLine {
                    x: speaker.height * 0.6
                    y: speaker.height * 0.95
                }
                PathLine {
                    x: speaker.height * 0.25
                    y: speaker.height * 0.68
                }
                PathLine {
                    x: 0
                    y: speaker.height * 0.68
                }
                PathLine {
                    x: 0
                    y: speaker.height * 0.32
                }
            }
        }

        // Two arcs around the cone's mouth, each a quarter of a circle.
        Shape {
            objectName: "speakerWaves"
            anchors.fill: parent
            antialiasing: true
            visible: !bar.silent

            ShapePath {
                id: innerWave

                readonly property real radius: speaker.height * 0.3
                readonly property real reach: radius * Math.SQRT1_2

                strokeWidth: Tokens.strokeHairline
                strokeColor: Tokens.inkLabel
                fillColor: Qt.alpha(Tokens.inkLabel, 0)
                capStyle: ShapePath.RoundCap
                startX: speaker.height * 0.6 + reach
                startY: speaker.height * 0.5 - reach

                PathArc {
                    x: speaker.height * 0.6 + innerWave.reach
                    y: speaker.height * 0.5 + innerWave.reach
                    radiusX: innerWave.radius
                    radiusY: innerWave.radius
                }
            }

            ShapePath {
                id: outerWave

                readonly property real radius: speaker.height * 0.55
                readonly property real reach: radius * Math.SQRT1_2

                strokeWidth: Tokens.strokeHairline
                strokeColor: Tokens.inkLabel
                fillColor: Qt.alpha(Tokens.inkLabel, 0)
                capStyle: ShapePath.RoundCap
                startX: speaker.height * 0.6 + reach
                startY: speaker.height * 0.5 - reach

                PathArc {
                    x: speaker.height * 0.6 + outerWave.reach
                    y: speaker.height * 0.5 + outerWave.reach
                    radiusX: outerWave.radius
                    radiusY: outerWave.radius
                }
            }
        }

        Item {
            objectName: "speakerCross"
            x: speaker.height * 0.95 - width / 2
            y: speaker.height * 0.5 - height / 2
            width: speaker.height * 0.55
            height: width
            visible: bar.saysWhy

            Repeater {
                model: [45, -45]

                Rectangle {
                    required property real modelData

                    anchors.centerIn: parent
                    width: parent.width
                    height: 2 * Tokens.strokeHairline
                    radius: Tokens.strokeHairline
                    rotation: modelData
                    antialiasing: true
                    color: Tokens.inkLabel
                }
            }
        }
    }

    // The track and its fill, which grows with the level. There is no level
    // to show when the answer could not be read.
    Rectangle {
        id: track

        objectName: "volumeTrack"
        anchors.left: speaker.right
        anchors.leftMargin: bar.padding
        anchors.right: parent.right
        anchors.rightMargin: bar.padding
        anchors.verticalCenter: speaker.verticalCenter
        height: Tokens.headingSize / 2
        radius: Tokens.radiusPill
        color: Qt.alpha(Tokens.inkLabel, 0)
        border.width: Tokens.strokeHairline
        border.color: Tokens.inkLabel
        visible: bar.known

        Rectangle {
            objectName: "volumeFill"
            // The inside of the outline, less a gap as wide as the outline.
            readonly property real room: track.width - 4 * Tokens.strokeHairline

            x: 2 * Tokens.strokeHairline
            y: 2 * Tokens.strokeHairline
            width: room * bar.level / 100
            height: track.height - 4 * Tokens.strokeHairline
            radius: Tokens.radiusPill
            color: Tokens.inkLabel
            // Faded while the sound is off, and still 3:1 on the card, so
            // Down still moves a fill a child can see.
            opacity: bar.muted ? Tokens.fillOffOpacity : 1
        }
    }

    // The words under the speaker and the track, one sentence on each line,
    // at a heading's size. A line wraps only when a translation is longer
    // than the card is wide, and the card grows to hold it; nothing shrinks.
    Text {
        id: why

        objectName: "volumeWords"
        x: bar.padding
        y: speaker.y + speaker.height + bar.padding
        width: bar.width - 2 * bar.padding
        visible: bar.saysWhy
        text: {
            if (bar.known) {
                //: On the volume bar, after a volume key, while the sound is turned off.
                return qsTr("The sound is off.");
            }
            //: On the volume bar, after a volume key, when the computer could not tell how loud the sound is, as when it has no speaker yet. "Ask a grown-up." follows on a line of its own.
            return qsTr("The sound is not working.");
        }
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        lineHeight: Tokens.headingLineHeight
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.headingSize
        font.weight: Tokens.weightRegular
        color: Tokens.inkLabel

        Accessible.role: Accessible.StaticText
        Accessible.name: text
    }

    // The one thing to do, on a line of its own, so it is never split.
    Text {
        id: ask

        objectName: "volumeAskAGrownUp"
        x: why.x
        y: why.y + why.height
        width: why.width
        visible: !bar.known
        //: On the volume bar, on a line of its own under "The sound is not working.".
        text: qsTr("Ask a grown-up.")
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        lineHeight: Tokens.headingLineHeight
        font.family: Tokens.fontFamily
        font.pixelSize: Tokens.headingSize
        font.weight: Tokens.weightRegular
        color: Tokens.inkLabel

        Accessible.role: Accessible.StaticText
        Accessible.name: text
    }
}

// SPDX-License-Identifier: Apache-2.0
import QtQuick
import org.kde.layershell as LayerShell
import Cairn.Brand
import Cairn.VolumeBar

// The volume bar's own surface (ADR-0064): a wlr-layer-shell surface on the
// overlay layer, at the bottom of the screen, which labwc draws above every
// window, a game that fills the screen included. It takes no key, click or
// tap, and asks for nothing when it shows. While hidden it has no surface at
// all, so the game under it is as it was.
Window {
    id: window

    required property VolumeLook look

    //: The volume bar's window, as a screen reader names it.
    title: qsTr("Volume")
    width: bar.implicitWidth
    height: bar.implicitHeight
    visible: look.shown
    // Only the card is drawn; its corners show the game behind.
    color: Qt.alpha(Tokens.darkGround, 0)
    flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus

    // labwc hides the top layer under a window that fills the screen, never
    // the overlay layer.
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.scope: "cairn-volume-bar"
    LayerShell.Window.anchors: LayerShell.Window.AnchorBottom
    LayerShell.Window.margins.bottom: Math.round(Tokens.displaySize)
    // Over what is there, never pushing a window aside.
    LayerShell.Window.exclusionZone: -1
    // LayerShellQt's defaults would hand the bar the keys each time it shows.
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.activateOnShow: false
    LayerShell.Window.wantsToBeOnActiveScreen: true

    VolumeBar {
        id: bar

        objectName: "volumeBar"
        anchors.fill: parent
        level: window.look.level
        muted: window.look.muted
        known: window.look.known
        silent: window.look.silent
    }
}

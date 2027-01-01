// SPDX-License-Identifier: Apache-2.0
import QtQuick
import Cairn.Brand
import Cairn.Family

// The Guardian tool, "Family" in the menu (ADR-0040). Five pages,
// Children, Games, Your account (ADR-0043), Notices (ADR-0054, ADR-0065) and About,
// with a switch between them above the page, which stays in place while
// the page scrolls.
Window {
    id: window

    required property ChildrenPage page
    required property GamesPage gamesPage
    required property AccountPage accountPage
    required property NoticesPage noticesPage
    required property SteamNoticesPage steamNoticesPage
    required property AboutPage aboutPage

    // The page that shows: "children", "games", "account", "notices" or
    // "about".
    property string showing: "children"
    readonly property Item shownView: window.showing === "games" ? gamesView : window.showing === "account" ? accountView : window.showing === "notices" ? noticesView : window.showing === "about" ? aboutView : childrenView

    // The item the keyboard is on, kept while another window has it.
    property Item keyboardItem: null

    readonly property int margin: Tokens.headingSize

    // A game card being turned, and where it was in the window before the
    // change, until the page is laid out again (#219).
    property Item heldCard: null
    property real heldCardY: 0

    title: qsTr("Family")
    width: Tokens.headingSize * 26
    height: Tokens.headingSize * 34
    // Wide enough for the first four page buttons on one line. About,
    // the fifth, goes on to a second line there.
    minimumWidth: Tokens.headingSize * 22
    minimumHeight: Tokens.headingSize * 12
    color: Tokens.ground
    visible: true

    // Shows a page from its top. Each page reads what it shows again, so a
    // child just added or removed, or a game just listed, is there.
    function show(name) {
        if (window.showing === name)
            return;
        if (name === "children")
            window.page.shown();
        if (name === "games")
            window.gamesPage.reload();
        if (name === "account")
            window.accountPage.reload();
        if (name === "notices") {
            window.steamNoticesPage.reload();
            window.noticesPage.reload();
        }
        window.showing = name;
        // A card turned just before is on the page left behind.
        window.heldCard = null;
        flickable.contentY = 0;
    }

    // Scrolls just enough that the item shows whole, with a little room
    // around it; its top wins when it is taller than the window, unless it
    // already fills the window, which a page key may have just scrolled
    // into. Only an item on the page scrolls; the switch above it is
    // always in sight.
    function showItem(item) {
        let inPage = item;
        while (inPage && inPage !== flickable.contentItem)
            inPage = inPage.parent;
        if (!inPage || !item.visible)
            return;
        const itemTop = item.mapToItem(flickable.contentItem, 0, 0).y;
        if (itemTop <= flickable.contentY &&
                itemTop + item.height >= flickable.contentY + flickable.height)
            return;
        const room = Tokens.bodySize;
        const top = itemTop - room;
        const bottom = top + item.height + room * 2;
        let y = flickable.contentY;
        if (bottom > y + flickable.height)
            y = bottom - flickable.height;
        if (top < y)
            y = top;
        window.scrollTo(y);
    }

    // Scrolls the page to y, or as far as it goes.
    function scrollTo(y) {
        const lowest = Math.max(0, flickable.contentHeight - flickable.height);
        flickable.contentY = Math.max(0, Math.min(y, lowest));
    }

    // The keyboard never lands on something out of sight: each time it
    // moves to another item, the page scrolls to show it. A control that
    // waits while a change runs hands the keyboard to the window, so its
    // return is a move too. While another window is in front, such as KDE
    // Wallet's box, nothing here has the keyboard; when Family comes back
    // to the front, the keyboard comes back to the item it was on, and the
    // page stays where it was. A button may have scrolled it on purpose,
    // to show what the button changed.
    onActiveFocusItemChanged: {
        const item = window.activeFocusItem;
        if (item === null || item === window.keyboardItem)
            return;
        window.keyboardItem = item;
        window.showItem(item);
    }

    // The family may have been changed in another window, a terminal's
    // say, while Family was behind it. So the Children page is told each
    // time Family comes back to the front with it showing. The page makes
    // its list again only when the family differs, so a password box that
    // closes, which brings Family to the front too, changes nothing here.
    onActiveChanged: {
        if (window.active && window.showing === "children")
            window.page.shown();
    }

    // In each frame the window first lays out what changed, then says so
    // here, then draws. A held card has moved by as much as the page grew
    // or shrank above it, and by any scroll its tap's focus made, so the
    // page scrolls by as much, and the card is drawn where it was (#219).
    onAfterAnimating: {
        const card = window.heldCard;
        if (!card)
            return;
        window.heldCard = null;
        window.scrollTo(flickable.contentY + card.mapToItem(window.contentItem, 0, 0).y - window.heldCardY);
    }

    // A child added on the Children page is on the Games page too.
    Connections {
        target: window.page

        function onListedChildrenChanged() {
            window.gamesPage.reload();
        }
    }

    Rectangle {
        id: switchBar

        width: window.width
        height: tabs.height + window.margin
        color: Tokens.ground

        // The window as it opens has room for the five buttons on one
        // line, and its minimum width for the first four. A button with
        // no room, About in a narrow window or longer words from a
        // translation or larger text, goes on to the next line rather
        // than out of sight.
        Flow {
            id: tabs

            objectName: "pageSwitch"
            x: window.margin
            y: window.margin / 2
            width: window.width - window.margin * 2
            spacing: Tokens.bodySize / 2

            Accessible.role: Accessible.PageTabList
            Accessible.name: qsTr("Pages")

            // The keyboard starts here, on the button of the page the
            // window opens on, so its ring shows and Tab and Shift+Tab go
            // on from it (#242).
            TextButton {
                id: childrenTab

                objectName: "childrenTab"
                focus: true
                text: qsTr("Children")
                quiet: window.showing !== "children"
                Accessible.role: Accessible.PageTab
                Accessible.checkable: true
                Accessible.checked: window.showing === "children"
                KeyNavigation.right: gamesTab
                onActivated: window.show("children")
            }

            TextButton {
                id: gamesTab

                objectName: "gamesTab"
                text: qsTr("Games")
                quiet: window.showing !== "games"
                Accessible.role: Accessible.PageTab
                Accessible.checkable: true
                Accessible.checked: window.showing === "games"
                KeyNavigation.left: childrenTab
                KeyNavigation.right: accountTab
                onActivated: window.show("games")
            }

            TextButton {
                id: accountTab

                objectName: "accountTab"
                text: qsTr("Your account")
                quiet: window.showing !== "account"
                Accessible.role: Accessible.PageTab
                Accessible.checkable: true
                Accessible.checked: window.showing === "account"
                KeyNavigation.left: gamesTab
                KeyNavigation.right: noticesTab
                onActivated: window.show("account")
            }

            TextButton {
                id: noticesTab

                objectName: "noticesTab"
                text: qsTr("Notices")
                quiet: window.showing !== "notices"
                Accessible.role: Accessible.PageTab
                Accessible.checkable: true
                Accessible.checked: window.showing === "notices"
                KeyNavigation.left: accountTab
                KeyNavigation.right: aboutTab
                onActivated: window.show("notices")
            }

            TextButton {
                id: aboutTab

                objectName: "aboutTab"
                text: qsTr("About")
                quiet: window.showing !== "about"
                Accessible.role: Accessible.PageTab
                Accessible.checkable: true
                Accessible.checked: window.showing === "about"
                KeyNavigation.left: noticesTab
                onActivated: window.show("about")
            }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: Tokens.strokeHairline
            color: Tokens.line
            Accessible.ignored: true
        }
    }

    // The page scrolls when there is more on it than fits.
    Flickable {
        id: flickable

        objectName: "scroller"
        y: switchBar.height
        width: window.width
        height: window.height - switchBar.height
        contentWidth: width
        contentHeight: window.shownView.implicitHeight + window.margin * 2
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        ChildrenView {
            id: childrenView

            objectName: "childrenView"
            x: window.margin
            y: window.margin
            width: window.width - window.margin * 2
            visible: window.showing === "children"
            page: window.page

            // Where focus went, and what the change did, which wins when
            // the window is too short for both.
            onOutcomeShown: {
                childrenView.forceLayout();
                window.showItem(window.activeFocusItem);
                window.showItem(childrenView.outcomeBox);
            }
            // What has the keyboard may have moved with the rows, the
            // Add a child field under them too.
            onRowsMadeAgain: window.showItem(window.activeFocusItem)
        }

        GamesView {
            id: gamesView

            objectName: "gamesView"
            x: window.margin
            y: window.margin
            width: window.width - window.margin * 2
            visible: window.showing === "games"
            page: window.gamesPage

            // Where the card is before the change, to keep it there.
            onCardTurning: card => {
                window.heldCard = card;
                window.heldCardY = card.mapToItem(window.contentItem, 0, 0).y;
            }
        }

        AccountView {
            id: accountView

            objectName: "accountView"
            x: window.margin
            y: window.margin
            width: window.width - window.margin * 2
            visible: window.showing === "account"
            page: window.accountPage

            // What the change did, after focus has gone back.
            onOutcomeShown: box => {
                accountView.forceLayout();
                Qt.callLater(window.showItem, box);
            }
        }

        NoticesView {
            id: noticesView

            objectName: "noticesView"
            x: window.margin
            y: window.margin
            width: window.width - window.margin * 2
            visible: window.showing === "notices"
            page: window.noticesPage
            steamPage: window.steamNoticesPage
            flickable: flickable

            onShowRequested: item => window.showItem(item)
        }

        AboutView {
            id: aboutView

            objectName: "aboutView"
            x: window.margin
            y: window.margin
            width: window.width - window.margin * 2
            visible: window.showing === "about"
            page: window.aboutPage
            flickable: flickable

            // The words under a button whose press opened nothing.
            onShowRequested: item => window.showItem(item)
        }
    }

    // Where the window is on the page, when the page is longer than it.
    ScrollMark {
        objectName: "scrollIndicator"
        flickable: flickable
        x: window.width - width - Tokens.focusOffset
    }

    // A Save's own window, over everything else, the page switch too.
    SaveProgress {
        objectName: "saveProgress"
        anchors.fill: parent
        saving: window.gamesPage.saving
        onClosed: Qt.callLater(gamesView.restoreFocus)
    }
}

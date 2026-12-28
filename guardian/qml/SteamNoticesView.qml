// SPDX-License-Identifier: Apache-2.0
pragma ComponentBehavior: Bound
import QtQuick
import Cairn.Brand
import Cairn.Family

// The first part of the Notices page (ADR-0065): Steam games that did not
// start for a child, and what Steam said about each. The child's launcher
// writes the record, so a program in the child's login can write a false one,
// and the page says so before the first notice. The keyboard stops at those
// words, or at the ones in place of the notices when there are none, then at
// each notice, so it can always reach the top of the page.
Column {
    id: view

    required property SteamNoticesPage page
    // The part under this one has notices about wrong passwords. Those come
    // from the system's own record, so these must not hide them.
    required property bool passwordsBelow

    // A key pressed on a notice, for the page.
    signal keyPressed(var event, Item item)

    readonly property bool ready: view.page.state === SteamNoticesPage.Ready

    spacing: Tokens.bodySize

    // The words over the notices or in their place, the notices, then what
    // is said of a child under them, as the keyboard visits them.
    function stops() {
        const list = [status, source].filter(words => words.visible);
        for (let i = 0; i < rows.count; ++i)
            list.push(rows.itemAt(i));
        for (let i = 0; i < remarks.count; ++i)
            list.push(remarks.itemAt(i));
        return list;
    }

    // What this part says when it has no notice to show.
    function statusWords() {
        switch (view.page.state) {
        case SteamNoticesPage.Reading:
            return qsTr("Reading this computer's record of the children's Steam games.");
        case SteamNoticesPage.Unreadable:
            return qsTr("Family cannot read this computer's record of the children's Steam games from your account. An account in the wheel group can.");
        case SteamNoticesPage.Failed:
            return qsTr("Family could not read this computer's record of the children's Steam games. The reason is in the system log. In a terminal: journalctl -t cairn-guardian");
        }
        if (view.page.notices.length > 0 || view.page.remarks.length > 0)
            return "";
        if (!view.page.recorded)
            return qsTr("In the last %1 days this computer has no record of a child starting a Steam game.").arg(view.page.days);
        return qsTr("No Steam game is waiting for a grown-up, as far as this computer's record of the last %1 days shows.").arg(view.page.days);
    }

    NoticeHeading {
        objectName: "steamNoticesHeading"
        width: view.width
        text: qsTr("Steam games that did not start")
    }

    NoticeWords {
        id: status

        objectName: "steamNoticesStatus"
        width: view.width
        text: view.statusWords()
        color: Tokens.text
        stop: true
        onKeyPressed: event => view.keyPressed(event, status)
    }

    NoticeWords {
        id: source

        objectName: "steamNoticesSource"
        width: view.width
        text: view.ready && view.page.notices.length > 0 ? qsTr("These come from each child's own login, so a program there could write a false one. If one looks odd, ask your child before you do what it says.") : ""
        stop: true
        onKeyPressed: event => view.keyPressed(event, source)
    }

    NoticeWords {
        objectName: "steamNoticesPasswordsBelow"
        width: view.width
        text: view.ready && view.page.notices.length > 0 && view.passwordsBelow ? qsTr("There are notices about wrong passwords too, further down.") : ""
        color: Tokens.text
    }

    Repeater {
        id: rows

        objectName: "steamNoticeRows"
        model: view.ready ? view.page.notices : []

        NoticeCard {
            id: card

            objectName: "steamNoticeCard"
            width: view.width
            onKeyPressed: event => view.keyPressed(event, card)
        }
    }

    Repeater {
        id: remarks

        objectName: "steamNoticeRemarks"
        model: view.ready ? view.page.remarks : []

        NoticeWords {
            id: remark

            required property string modelData

            objectName: "steamNoticeRemark"
            width: view.width
            text: modelData
            stop: true
            onKeyPressed: event => view.keyPressed(event, remark)
        }
    }
}

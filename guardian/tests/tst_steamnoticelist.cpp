// SPDX-License-Identifier: Apache-2.0
#include "SteamNoticeList.h"

#include <QTest>

namespace {

using Kind = SteamRecord::Kind;
using Reason = SteamRecord::Reason;

SteamRecord notStarted(qint64 time, const QString& appId, Reason reason = Reason::Licence) {
    return {.time = time,
            .appId = appId,
            .kind = Kind::NotStarted,
            .reason = reason,
            .error = std::nullopt};
}

SteamRecord cleared(qint64 time, const QString& appId, Kind kind) {
    return {.time = time, .appId = appId, .kind = kind, .reason = {}, .error = std::nullopt};
}

SteamNoticeList fourGames() {
    return SteamNoticeList({{"1", "One"}, {"2", "Two"}, {"3", "Three"}, {"4", "Four"}});
}

QStringList titles(const SteamNoticeList::Notices& notices) {
    QStringList shown;
    for (const SteamNotice& notice : notices.shown) {
        shown << notice.title;
    }
    return shown;
}

// One child's launches, down to the games that still have not started.
class SteamNoticeListTest : public QObject {
    Q_OBJECT

private slots:
    void theLastWordOnAGameCounts() {
        SteamNoticeList list = fourGames();
        list.add(notStarted(1, "1", Reason::Licence));
        list.add(notStarted(2, "2"));
        list.add(notStarted(3, "1", Reason::LaunchOption));
        const SteamNoticeList::Notices notices = list.take(3);
        QCOMPARE(titles(notices), (QStringList{"One", "Two"}));
        QCOMPARE(notices.shown[0].record.reason, Reason::LaunchOption);
        QCOMPARE(notices.shown[0].record.time, 3);
        QCOMPARE(notices.notShown, 0);
    }

    // A game that opened since is gone, and so is one whose window came and
    // went: something of it came on the screen. It is back if it fails again.
    void aGameThatStartedSinceIsGone() {
        SteamNoticeList list = fourGames();
        list.add(notStarted(1, "1"));
        list.add(notStarted(2, "2"));
        list.add(cleared(3, "1", Kind::Opened));
        list.add(cleared(4, "2", Kind::Closed));
        QVERIFY(list.take(3).shown.empty());
        list.add(notStarted(5, "1"));
        QCOMPARE(titles(list.take(3)), QStringList{"One"});
    }

    void aGameNotOnTheChildsListIsNeverShown() {
        SteamNoticeList list = fourGames();
        list.add(notStarted(1, "5"));
        QVERIFY(list.take(3).shown.empty());
        QCOMPARE(list.take(3).notShown, 0);
    }

    void onlyTheNewestAreShown() {
        SteamNoticeList list = fourGames();
        for (int i = 1; i <= 4; ++i) {
            list.add(notStarted(i, QString::number(i)));
        }
        const SteamNoticeList::Notices notices = list.take(3);
        QCOMPARE(titles(notices), (QStringList{"Four", "Three", "Two"}));
        QCOMPARE(notices.notShown, 1);
    }
};

} // namespace

QTEST_GUILESS_MAIN(SteamNoticeListTest)
#include "tst_steamnoticelist.moc"

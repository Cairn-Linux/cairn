// SPDX-License-Identifier: Apache-2.0
#include "SteamNoticeWords.h"

#include <QTest>

namespace {

using Reason = SteamRecord::Reason;

const Account ben{.uid = 1002, .groups = {}, .login = "ben", .fullName = "Ben"};

SteamNoticeWords words() {
    return SteamNoticeWords(QTimeZone::utc(), QLocale(QLocale::English, QLocale::Australia));
}

QString sentence(Reason reason, std::optional<int> error = std::nullopt,
                 const QString& title = QStringLiteral("Freddi Fish 2")) {
    return words().sentence(ben, {.title = title,
                                  .record = {.time = 1793808120LL * 1000000,
                                             .appId = "294530",
                                             .kind = SteamRecord::Kind::NotStarted,
                                             .reason = reason,
                                             .error = error}});
}

// What Family says about a game that did not start (ADR-0065).
class SteamNoticeWordsTest : public QObject {
    Q_OBJECT

private slots:
    void theGameTheChildWhenAndWhatToDo() {
        const QString said = sentence(Reason::LaunchOption);
        QVERIFY2(said.startsWith("Freddi Fish 2 did not start for Ben (ben) on "),
                 qPrintable(said));
        QVERIFY2(said.contains(", and has not started since. Steam asks which way to start the "
                               "game, such as the game itself or its editor. On the Games page, "
                               "choose Ben and press Open Steam for Ben. Start the game there, "
                               "choose, and tick \"Always use this option\". Then quit the game "
                               "and press Done."),
                 qPrintable(said));
    }

    // Each reason has words of its own, and only the ones nobody has tried
    // answering say so.
    void everyReasonHasItsOwnWords() {
        const QList<Reason> untried{Reason::CloudConflict, Reason::CloudPending,  Reason::Licence,
                                    Reason::Notice,        Reason::InstallScript, Reason::Question};
        QStringList all;
        for (int i = 0; i <= static_cast<int>(Reason::NoReason); ++i) {
            const auto reason = static_cast<Reason>(i);
            const QString said = sentence(reason);
            QVERIFY2(!all.contains(said), qPrintable(said));
            QCOMPARE(said.contains("We have not tested answering this one"),
                     untried.contains(reason));
            QVERIFY2(!said.contains('%'), qPrintable(said));
            all << said;
        }
    }

    void steamsErrorNumbers() {
        QVERIFY(sentence(Reason::Refused, 12).contains("not enough free space"));
        QVERIFY(sentence(Reason::Refused, 18).contains("not installed for Ben."));
        QVERIFY(sentence(Reason::Refused, 33).contains("Someone else in the family"));
        QVERIFY(sentence(Reason::Refused, 45).contains("parental controls"));
        QVERIFY(sentence(Reason::Refused, 7).endsWith("gave error number 7."));
        QVERIFY(sentence(Reason::Refused).endsWith("Steam would not start it."));
    }

    // The sign-in notice sends a grown-up to a window in the child's login,
    // so it says whose account to type there, and what never to type.
    void theSignInNoticeSaysWhichPassword() {
        const QString said = sentence(Reason::SignIn);
        QVERIFY(said.contains("Cairn asks for your computer password before it opens; Steam's own "
                              "window never needs it."));
        QVERIFY(said.endsWith("Sign in there with Ben's Steam account, then press Done."));
    }

    // A title comes from Steam's file, so what cannot be seen is dropped.
    void anOddTitle() {
        QVERIFY(sentence(Reason::Stalled, {}, QStringLiteral("Fish\u202E\n2"))
                    .startsWith("Fish2 did not start for Ben (ben) on "));
        QVERIFY(sentence(Reason::Stalled, {}, QStringLiteral("\u202E"))
                    .startsWith("A game did not start for Ben (ben) on "));
    }

    void theWordsUnderTheNotices() {
        QCOMPARE(words().notShown(ben, 0), QString());
        QCOMPARE(words().notShown(ben, 1),
                 QStringLiteral("One more game did not start for Ben (ben)."));
        QCOMPARE(words().notShown(ben, 1200),
                 QStringLiteral("1,200 more games did not start for Ben (ben)."));
        QCOMPARE(SteamNoticeWords::unread(ben),
                 QStringLiteral("Family could not read the record of Ben (ben)'s games."));
    }
};

} // namespace

QTEST_GUILESS_MAIN(SteamNoticeWordsTest)
#include "tst_steamnoticewords.moc"

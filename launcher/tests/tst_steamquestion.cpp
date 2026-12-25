// SPDX-License-Identifier: Apache-2.0
#include "SteamQuestion.h"

#include <QTest>

namespace {

using Kind = SteamQuestion::Kind;

// A line as Steam writes it when it asks something about the game 294650.
QByteArray asks(const QByteArray& what) {
    return "[2026-12-24 16:44:35] GameAction [AppID 294650, ActionID 1] : LaunchApp waiting for "
           "user response to " +
           what;
}

// Which question Steam asks about a game, and the journal's words for it
// (ADR-0036).
class SteamQuestionTest : public QObject {
    Q_OBJECT

private slots:
    // The cloud's "syncfailed", ShowInterstitials, CreatingProcess and
    // ProcessingShaderCache are from saved logs. The others are the names
    // Steam's own client handles, not seen in a log yet.
    void eachNameIsAQuestion_data() {
        QTest::addColumn<QByteArray>("what");
        QTest::addColumn<Kind>("kind");
        QTest::newRow("cloud not checked")
            << QByteArray("SynchronizingCloud \"syncfailed\"") << Kind::CloudNotChecked;
        QTest::newRow("cloud conflict")
            << QByteArray("SynchronizingCloud \"cloudconflict\"") << Kind::CloudConflict;
        QTest::newRow("cloud pending")
            << QByteArray("SynchronizingCloud \"pendingcloudsessions\"") << Kind::CloudPending;
        QTest::newRow("licence") << QByteArray("ShowEula \"\"") << Kind::Licence;
        QTest::newRow("launch option") << QByteArray("ShowLaunchOption \"\"") << Kind::LaunchOption;
        QTest::newRow("notice") << QByteArray("ShowInterstitials \"\"") << Kind::Notice;
        QTest::newRow("other session")
            << QByteArray("KickingOtherSession \"a computer\"") << Kind::OtherSession;
        QTest::newRow("install script")
            << QByteArray("RunningInstallScript \"\"") << Kind::InstallScriptFailed;
        QTest::newRow("shaders") << QByteArray("ProcessingShaderCache \"\"") << Kind::Shaders;
        QTest::newRow("the process") << QByteArray("CreatingProcess \"\"") << Kind::Other;
    }

    void eachNameIsAQuestion() {
        QFETCH(const QByteArray, what);
        QFETCH(const Kind, kind);
        QCOMPARE(SteamQuestion::askedIn(asks(what)), std::optional<Kind>(kind));
    }

    // A name Steam may use one day, or a cut line, is still a question, but
    // never one the journal would put words to.
    void anUnknownNameIsAnotherQuestion_data() {
        QTest::addColumn<QByteArray>("what");
        QTest::newRow("new") << QByteArray("ShowSomethingNew \"\"");
        QTest::newRow("new detail") << QByteArray("SynchronizingCloud \"somethingnew\"");
        QTest::newRow("a controller's settings")
            << QByteArray("SynchronizingControllerConfig \"syncfailed\"");
        QTest::newRow("a longer name") << QByteArray("ShowEulaAgain \"\"");
        QTest::newRow("the name in the detail") << QByteArray("SomethingNew \"ShowEula\"");
        QTest::newRow("no detail") << QByteArray("SynchronizingCloud");
        QTest::newRow("nothing") << QByteArray();
    }

    void anUnknownNameIsAnotherQuestion() {
        QFETCH(const QByteArray, what);
        QCOMPARE(SteamQuestion::askedIn(asks(what)), std::optional<Kind>(Kind::Other));
        QVERIFY(SteamQuestion::sentence(Kind::Other).isEmpty());
    }

    void aLineThatAsksNothingIsNoQuestion_data() {
        QTest::addColumn<QByteArray>("line");
        const QByteArray launch = "[2026-12-24 16:44:35] GameAction [AppID 294650, ActionID 1] : ";
        QTest::newRow("a step") << launch +
                                       "LaunchApp changed task to SynchronizingCloud with \"\"";
        QTest::newRow("an answer")
            << launch + "LaunchApp continues with user response \"ShowEula\"";
        QTest::newRow("not a launch")
            << launch + "InstallApp waiting for user response to ShowEula \"\"";
        QTest::newRow("another line") << QByteArray("[2026-12-24 16:44:35] ShowEula");
        QTest::newRow("empty") << QByteArray();
    }

    void aLineThatAsksNothingIsNoQuestion() {
        QFETCH(const QByteArray, line);
        QCOMPARE(SteamQuestion::askedIn(line), std::optional<Kind>());
    }

    // Only the shaders end by themselves; every other question that has a
    // name has words, and they end as a sentence does.
    void everyNamedQuestionThatNeedsAnAnswerHasWords_data() {
        QTest::addColumn<Kind>("kind");
        QTest::newRow("cloud not checked") << Kind::CloudNotChecked;
        QTest::newRow("cloud conflict") << Kind::CloudConflict;
        QTest::newRow("cloud pending") << Kind::CloudPending;
        QTest::newRow("licence") << Kind::Licence;
        QTest::newRow("launch option") << Kind::LaunchOption;
        QTest::newRow("notice") << Kind::Notice;
        QTest::newRow("other session") << Kind::OtherSession;
        QTest::newRow("install script") << Kind::InstallScriptFailed;
    }

    void everyNamedQuestionThatNeedsAnAnswerHasWords() {
        QFETCH(const Kind, kind);
        const QString sentence = SteamQuestion::sentence(kind);
        QVERIFY(sentence.startsWith(QStringLiteral("It ")));
        QVERIFY(sentence.endsWith(QLatin1Char('.')));
        QVERIFY(!SteamQuestion::endsByItself(kind));
    }

    void onlyTheShadersEndByThemselves() {
        QVERIFY(SteamQuestion::endsByItself(Kind::Shaders));
        QVERIFY(!SteamQuestion::endsByItself(Kind::Other));
        QVERIFY(SteamQuestion::sentence(Kind::Shaders).isEmpty());
    }
};

} // namespace

QTEST_GUILESS_MAIN(SteamQuestionTest)
#include "tst_steamquestion.moc"

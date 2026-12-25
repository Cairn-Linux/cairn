// SPDX-License-Identifier: Apache-2.0
#include "SteamRefusal.h"

#include <QTest>

namespace {

// A line as Steam writes it about launching the game 294650.
QByteArray launch(const QByteArray& says) {
    return "[2026-12-24 16:44:35] GameAction [AppID 294650, ActionID 1] : LaunchApp " + says;
}

// Why Steam refused to start a game, from the number in its log (ADR-0036).
class SteamRefusalTest : public QObject {
    Q_OBJECT

private slots:
    void theNumberIsRead_data() {
        QTest::addColumn<QByteArray>("line");
        QTest::addColumn<std::optional<int>>("number");
        const std::optional<int> none;
        QTest::newRow("shared library locked")
            << launch("failed with AppError_33 with \"\"") << std::optional<int>(33);
        // The development laptop's log has the program's path here.
        QTest::newRow("with a path")
            << launch("failed with AppError_28 with \"/home/ada/A Game/game 12.x86_64\"")
            << std::optional<int>(28);
        QTest::newRow("the failed step after it")
            << launch("changed task to Failed with \"\"") << none;
        QTest::newRow("no number") << launch("failed with AppError_ with \"\"") << none;
        QTest::newRow("not a number") << launch("failed with AppError_3x with \"\"") << none;
        QTest::newRow("not a refusal's number")
            << launch("failed with AppError_-3 with \"\"") << none;
        QTest::newRow("too long a number")
            << launch("failed with AppError_99999999999999999999 with \"\"") << none;
        QTest::newRow("another failure") << launch("failed with Timeout with \"\"") << none;
        QTest::newRow("only in the text")
            << launch("changed task to Failed with \"AppError_33 \"") << none;
        QTest::newRow("empty") << QByteArray() << none;
    }

    void theNumberIsRead() {
        QFETCH(const QByteArray, line);
        QFETCH(const std::optional<int>, number);
        QCOMPARE(SteamRefusal::numberIn(line), number);
    }

    // The words are for the numbers whose meaning Steam's own texts give; any
    // other is named by its number alone.
    void onlyKnownNumbersHaveWords() {
        QCOMPARE(SteamRefusal::sentence(33),
                 QStringLiteral("Someone else in the family is playing it."));
        QCOMPARE(SteamRefusal::sentence(18),
                 QStringLiteral("It is not installed in this child's Steam."));
        QCOMPARE(SteamRefusal::sentence(12),
                 QStringLiteral("There is not enough free disk space for it."));
        QCOMPARE(SteamRefusal::sentence(45), QStringLiteral("Steam's parental controls block it."));
        QCOMPARE(SteamRefusal::sentence(28), QString());
        QCOMPARE(SteamRefusal::sentence(0), QString());
    }
};

} // namespace

QTEST_GUILESS_MAIN(SteamRefusalTest)
#include "tst_steamrefusal.moc"

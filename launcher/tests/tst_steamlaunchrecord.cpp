// SPDX-License-Identifier: Apache-2.0
#include "SteamLaunchRecord.h"

#include <QFile>
#include <QTemporaryDir>
#include <QTest>

namespace {

using Kind = SteamQuestion::Kind;
using Said = SteamJournalNote::Said;
using SignIn = SteamSignIn::Now;
using Step = SteamLaunchLog::Step;

QString freddiFish2() {
    return QStringLiteral("294530");
}

QString notStarted(const Said& said) {
    return SteamLaunchRecord::notStarted(freddiFish2(), said);
}

QString asked(Kind kind) {
    return notStarted({.lastStep = Step::WaitingForAnswer, .question = kind, .stallNote = {}});
}

QString aStallNote() {
    return QStringLiteral("Steam stopped getting Freddi Fish 2 ready, so it did not start.");
}

// The record of one Steam launch, which Family's Notices page reads
// (ADR-0065). Which step gives which reason is SteamJournalNote's rule too.
class SteamLaunchRecordTest : public QObject {
    Q_OBJECT

private slots:
    // The lines Family is tested against are the ones the launcher writes:
    // no more and no fewer.
    void everyRecordIsInTheFixture() {
        QStringList written{SteamLaunchRecord::opened(freddiFish2()),
                            SteamLaunchRecord::closed(freddiFish2()),
                            notStarted({.signInRefused = true, .stallNote = {}}),
                            notStarted({.signIn = SignIn::NoConnection, .stallNote = {}})};
        for (const Kind kind : {Kind::CloudNotChecked, Kind::CloudConflict, Kind::CloudPending,
                                Kind::Licence, Kind::LaunchOption, Kind::Notice, Kind::OtherSession,
                                Kind::InstallScriptFailed, Kind::Shaders, Kind::Other}) {
            const QString line = asked(kind);
            if (!written.contains(line)) {
                written << line;
            }
        }
        written << notStarted({.lastStep = Step::Refused, .stallNote = {}})
                << notStarted({.lastStep = Step::Refused, .refusal = 33, .stallNote = {}})
                << notStarted({.stallNote = aStallNote()})
                << notStarted({.lastStep = Step::Working, .stallNote = {}})
                << notStarted({.stallNote = {}});
        QFile fixture(QStringLiteral(FIXTURES "/steam-launch-records.txt"));
        QVERIFY(fixture.open(QIODevice::ReadOnly));
        const QStringList expected =
            QString::fromUtf8(fixture.readAll()).split('\n', Qt::SkipEmptyParts);
        QCOMPARE(written, expected);
    }

    // A refused sign-in comes before everything else, and no internet before
    // a stall, as in the journal's sentence.
    void theReasonIsTheJournalNotes() {
        QCOMPARE(notStarted({.signInRefused = true,
                             .lastStep = Step::WaitingForAnswer,
                             .question = Kind::Licence,
                             .stallNote = aStallNote()}),
                 QStringLiteral("not-started 294530 sign-in"));
        QCOMPARE(notStarted({.signIn = SignIn::NoConnection, .stallNote = aStallNote()}),
                 QStringLiteral("not-started 294530 no-internet"));
        QCOMPARE(notStarted({.offline = true,
                             .lastStep = Step::WaitingForAnswer,
                             .question = Kind::CloudNotChecked,
                             .stallNote = {}}),
                 QStringLiteral("not-started 294530 cloud-not-checked"));
        QCOMPARE(notStarted({.lastStep = Step::WaitingForAnswer, .stallNote = {}}),
                 QStringLiteral("not-started 294530 question"));
        QCOMPARE(notStarted({.lastStep = Step::Working, .stallNote = aStallNote()}),
                 QStringLiteral("not-started 294530 stalled"));
    }

    // The line reaches the program whole, under the records' own name.
    void theLineGoesToLogger() {
        const QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString asked = dir.filePath(QStringLiteral("asked"));
        QFile logger(dir.filePath(QStringLiteral("logger")));
        QVERIFY(logger.open(QIODevice::WriteOnly));
        logger.write("#!/bin/sh\nprintf '%s\\n' \"$@\" > '" + asked.toUtf8() + ".new'\nmv '" +
                     asked.toUtf8() + ".new' '" + asked.toUtf8() + "'\n");
        logger.close();
        QVERIFY(logger.setPermissions(QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner));
        SteamLaunchRecord::write(logger.fileName(), asked + QStringLiteral(" one line"));
        QTRY_VERIFY(QFile::exists(asked));
        QFile got(asked);
        QVERIFY(got.open(QIODevice::ReadOnly));
        QCOMPARE(QString::fromUtf8(got.readAll()),
                 QStringLiteral("--tag\ncairn-steam-launch\n--\n%1 one line\n").arg(asked));
    }

    void aMissingLoggerIsSaidAndNothingMore() {
        QTest::ignoreMessage(QtWarningMsg, "Could not write \"opened 294530\" to the journal, so "
                                           "Family will not show it.");
        SteamLaunchRecord::write(QStringLiteral("/nonexistent/logger"),
                                 SteamLaunchRecord::opened(freddiFish2()));
    }
};

} // namespace

QTEST_GUILESS_MAIN(SteamLaunchRecordTest)
#include "tst_steamlaunchrecord.moc"

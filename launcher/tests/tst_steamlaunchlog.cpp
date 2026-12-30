// SPDX-License-Identifier: Apache-2.0
#include "SteamLaunchLog.h"

#include <QDateTime>
#include <QFile>
#include <QTemporaryDir>
#include <QTest>

namespace {

using Kind = SteamQuestion::Kind;
using Step = SteamLaunchLog::Step;

// A line as Steam writes it for the game 294650.
QByteArray line(const QByteArray& says, const QByteArray& appId = "294650") {
    return "[2026-10-20 15:30:43] GameAction [AppID " + appId + ", ActionID 1] : LaunchApp " +
           says + '\n';
}

// The command line Steam says it was given, as it writes it.
QByteArray commandLine(const QByteArray& arguments) {
    return "[2026-10-20 21:32:29] ExecCommandLine: \"'/var/home/child/.local/share/Steam/"
           "ubuntu12_32/steam' " +
           arguments + "\"\n";
}

// The line Steam writes when the game's own process starts, or ends, as on
// the test VM (2026-11-07), for the game `appId`.
QByteArray gameProcess(const QByteArray& what, const QByteArray& appId = "294650") {
    return "[2026-11-07 20:42:42] Game process " + what + ": AppID " + appId +
           " \"/var/home/child/.local/share/Steam/ubuntu12_32/steam-launch-wrapper -- "
           "/var/home/child/.local/share/Steam/ubuntu12_32/reaper SteamLaunch AppId=" +
           appId + " -- ...\", ProcID 4050\n";
}

QByteArray processAdded(const QByteArray& appId = "294650") {
    return gameProcess("added ", appId);
}

QByteArray processRemoved(const QByteArray& appId = "294650") {
    return gameProcess("removed", appId);
}

void append(const QString& path, const QByteArray& text) {
    QFile log(path);
    QVERIFY(log.open(QIODevice::WriteOnly | QIODevice::Append));
    log.write(text);
}

// When the test reads the log: the morning after its lines. It matters only
// for a time in an hour the clocks change in, which tst_steamlogtime tests.
QDateTime nextMorning() {
    return {QDate(2026, 10, 21), QTime(9, 0)};
}

// What Steam's own log says about a launch (ADR-0036).
class SteamLaunchLogTest : public QObject {
    Q_OBJECT

private slots:
    void theAppIdComesFromApplaunch_data() {
        QTest::addColumn<QStringList>("exec");
        QTest::addColumn<QString>("appId");
        QTest::newRow("steam") << QStringList{QStringLiteral("steam"), QStringLiteral("-applaunch"),
                                              QStringLiteral("294650")}
                               << QStringLiteral("294650");
        QTest::newRow("full path")
            << QStringList{QStringLiteral("/usr/bin/steam"), QStringLiteral("-applaunch"),
                           QStringLiteral("70")}
            << QStringLiteral("70");
        QTest::newRow("not steam")
            << QStringList{QStringLiteral("scummvm"), QStringLiteral("-applaunch"),
                           QStringLiteral("70")}
            << QString();
        QTest::newRow("no app id")
            << QStringList{QStringLiteral("steam"), QStringLiteral("-applaunch")} << QString();
        QTest::newRow("not a number")
            << QStringList{QStringLiteral("steam"), QStringLiteral("-applaunch"),
                           QStringLiteral("x")}
            << QString();
        QTest::newRow("nothing") << QStringList{} << QString();
    }

    void theAppIdComesFromApplaunch() {
        QFETCH(const QStringList, exec);
        QFETCH(const QString, appId);
        QCOMPARE(SteamLaunchLog::appIdOf(exec), appId);
    }

    // Each line is one Steam wrote on the kids' laptop.
    void eachLineSaysAStep_data() {
        QTest::addColumn<QByteArray>("line");
        QTest::addColumn<Step>("step");
        QTest::newRow("downloading")
            << line("changed task to DownloadingDepots with \"\"") << Step::Working;
        QTest::newRow("install script")
            << line("changed task to ProcessingInstallScript with \"\"") << Step::Working;
        QTest::newRow("answered at once")
            << line("continues with user response \"CreatingProcess\"") << Step::Working;
        QTest::newRow("cloud sync failed")
            << line("waiting for user response to SynchronizingCloud \"syncfailed\"")
            << Step::WaitingForAnswer;
        // Steam works on through this one by itself, unless someone skips it.
        QTest::newRow("preparing the shaders")
            << line("waiting for user response to ProcessingShaderCache \"\"") << Step::Working;
        QTest::newRow("refused") << line("failed with AppError_33 with \"\"") << Step::Refused;
        QTest::newRow("failed") << line("changed task to Failed with \"\"") << Step::Refused;
        QTest::newRow("waiting for its window")
            << line("changed task to WaitingGameWindow with \"\"") << Step::GameStarted;
        QTest::newRow("completed")
            << line("changed task to Completed with \"\"") << Step::GameStarted;
        QTest::newRow("another game")
            << line("changed task to DownloadingDepots with \"\"", "70") << Step::Nothing;
        QTest::newRow("a longer app id")
            << line("changed task to DownloadingDepots with \"\"", "2946501") << Step::Nothing;
        QTest::newRow("not a launch step")
            << QByteArray("[2026-10-20 15:31:23] Running install script evaluator for AppID "
                          "294650, 1 step(s)\n")
            << Step::Nothing;
        QTest::newRow("something new") << line("thinks about it") << Step::Nothing;
    }

    void eachLineSaysAStep() {
        QFETCH(const QByteArray, line);
        QFETCH(const Step, step);
        QCOMPARE(SteamLaunchLog::stepOf(line, QStringLiteral("294650")), step);
    }

    // A launch from before the tap, even of the same game, says nothing
    // about this one.
    void onlyLinesAfterTheTapCount() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        append(path, line("changed task to DownloadingDepots with \"\""));
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        QCOMPARE(log.read(nextMorning()), Step::Nothing);
        append(path, line("changed task to SynchronizingCloud with \"\""));
        QCOMPARE(log.read(nextMorning()), Step::Working);
    }

    // The last line about the game decides; lines about others change nothing.
    void theLastLineAboutTheGameDecides() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        append(path,
               line("changed task to DownloadingDepots with \"\"") +
                   line("changed task to Completed with \"\"", "70") +
                   "[2026-10-20 15:30:44] CAPIJobRequestUserStats - Server response failed 2\n");
        QCOMPARE(log.read(nextMorning()), Step::Working);
        QCOMPARE(log.read(nextMorning()), Step::Working);
        append(path, line("changed task to WaitingGameWindow with \"\"") +
                         line("changed task to Completed with \"\""));
        QCOMPARE(log.read(nextMorning()), Step::GameStarted);
    }

    // A launch that stops while Steam says it is downloading is the stall of
    // #206; the last step about the game says which it is.
    void theLastStepSaysWhetherSteamIsDownloading() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        QVERIFY(!log.downloading());
        QCOMPARE(log.step(), Step::Nothing);
        append(path, line("changed task to CheckShaderDepotManifest with \"\"") +
                         line("changed task to DownloadingDepots with \"\""));
        log.read(nextMorning());
        QVERIFY(log.downloading());
        QCOMPARE(log.step(), Step::Working);
        // Another game's download says nothing about this one.
        append(path, line("changed task to RunningInstallScript with \"\"") +
                         line("changed task to DownloadingDepots with \"\"", "70"));
        log.read(nextMorning());
        QVERIFY(!log.downloading());
        QCOMPARE(log.step(), Step::Working);
        append(path, line("changed task to DownloadingDepots with \"\""));
        log.read(nextMorning());
        QVERIFY(log.downloading());
        log.startLaunch(QStringLiteral("294650"));
        QVERIFY(!log.downloading());
        QCOMPARE(log.step(), Step::Nothing);
        // A new, smaller log forgets it too.
        append(path, line("changed task to DownloadingDepots with \"\""));
        log.read(nextMorning());
        QVERIFY(log.downloading());
        QVERIFY(QFile::remove(path));
        append(path, "[2026-10-20 15:31:00] System startup time: 16.79 seconds\n");
        log.read(nextMorning());
        QVERIFY(!log.downloading());
        QCOMPARE(log.step(), Step::Nothing);
    }

    // Which question the last step about the game is. The last step decides;
    // lines about anything else change nothing.
    void theLastStepSaysWhichQuestionSteamAsks_data() {
        QTest::addColumn<QByteArray>("lines");
        QTest::addColumn<Step>("step");
        QTest::addColumn<std::optional<Kind>>("question");
        const std::optional<Kind> none;
        const std::optional<Kind> cloud = Kind::CloudNotChecked;
        const QByteArray question =
            line("waiting for user response to SynchronizingCloud \"syncfailed\"");
        QTest::newRow("cloud sync failed")
            << line("changed task to SynchronizingCloud with \"\"") + question
            << Step::WaitingForAnswer << cloud;
        QTest::newRow("then a line about something else")
            << question +
                   "[2026-10-20 15:30:44] CAPIJobRequestUserStats - Server response failed 2\n"
            << Step::WaitingForAnswer << cloud;
        QTest::newRow("syncing the cloud")
            << line("changed task to SynchronizingCloud with \"\"") << Step::Working << none;
        QTest::newRow("another question")
            << line("changed task to ShowInterstitials with \"\"") +
                   line("waiting for user response to ShowInterstitials \"\"")
            << Step::WaitingForAnswer << std::optional<Kind>(Kind::Notice);
        QTest::newRow("preparing the shaders")
            << line("changed task to ProcessingShaderCache with \"\"") +
                   line("waiting for user response to ProcessingShaderCache \"\"")
            << Step::Working << std::optional<Kind>(Kind::Shaders);
        QTest::newRow("answered") << question + line("changed task to SynchronizingStats with \"\"")
                                  << Step::Working << none;
        QTest::newRow("refused after it")
            << question + line("failed with AppError_33 with \"\"") << Step::Refused << none;
        QTest::newRow("another game's")
            << line("waiting for user response to SynchronizingCloud \"syncfailed\"", "70")
            << Step::Nothing << none;
    }

    void theLastStepSaysWhichQuestionSteamAsks() {
        QFETCH(const QByteArray, lines);
        QFETCH(const Step, step);
        QFETCH(const std::optional<Kind>, question);
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        QVERIFY(!log.question());
        append(path, lines);
        QCOMPARE(log.read(nextMorning()), step);
        QCOMPARE(log.question(), question);
        QCOMPARE(log.read(nextMorning()), step);
        QCOMPARE(log.question(), question);
    }

    // Steam gives a number when it refuses a launch, and then writes that the
    // launch failed, with none: the number stays. Any other step for the game
    // forgets it, and another game's refusal says nothing about this one.
    void aRefusalKeepsItsNumber() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        append(path, line("failed with AppError_18 with \"\"", "70"));
        log.read(nextMorning());
        QCOMPARE(log.refusal(), std::optional<int>());
        append(path, line("failed with AppError_33 with \"\""));
        QCOMPARE(log.read(nextMorning()), Step::Refused);
        QCOMPARE(log.refusal(), std::optional<int>(33));
        append(path, line("changed task to Failed with \"\""));
        QCOMPARE(log.read(nextMorning()), Step::Refused);
        QCOMPARE(log.refusal(), std::optional<int>(33));
        // A failure with no number is not the one before it.
        append(path,
               line("failed with Timeout with \"\"") + line("changed task to Failed with \"\""));
        QCOMPARE(log.read(nextMorning()), Step::Refused);
        QCOMPARE(log.refusal(), std::optional<int>());
        append(path, line("failed with AppError_12 with \"\"") +
                         line("changed task to SynchronizingCloud with \"\""));
        QCOMPARE(log.read(nextMorning()), Step::Working);
        QCOMPARE(log.refusal(), std::optional<int>());
    }

    // A new client that goes on in the same log: the shaders the earlier one
    // was preparing went with it, and so did the tap, unless this tap started
    // the new one. A question it asked still ends this tap.
    void aNewClientForgetsOnlyTheShaders() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        const QByteArray tap = commandLine("'-applaunch' '294650'");
        const QByteArray ownStart = commandLine("'-srt-logger-opened' '-silent'");
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        append(path, tap + line("waiting for user response to ProcessingShaderCache \"\""));
        QCOMPARE(log.read(nextMorning()), Step::Working);
        append(path, ownStart);
        QCOMPARE(log.read(nextMorning()), Step::Nothing);
        QVERIFY(!log.question());
        QVERIFY(!log.reachedSteam());
        append(path, line("waiting for user response to ProcessingShaderCache \"\"") +
                         commandLine("'-srt-logger-opened' '-applaunch' '294650'"));
        QCOMPARE(log.read(nextMorning()), Step::Nothing);
        QVERIFY(log.reachedSteam());
        append(path, line("waiting for user response to ShowEula \"\"") + ownStart);
        QCOMPARE(log.read(nextMorning()), Step::WaitingForAnswer);
        QCOMPARE(log.question(), std::optional<Kind>(Kind::Licence));
        QVERIFY(log.reachedSteam());
    }

    // A new tap forgets the question and the refusal, and so does a new log.
    void aNewTapOrANewLogForgetsWhatSteamSaid_data() {
        QTest::addColumn<QByteArray>("says");
        QTest::addColumn<bool>("asks");
        QTest::newRow("question") << line("waiting for user response to SynchronizingCloud "
                                          "\"syncfailed\"")
                                  << true;
        QTest::newRow("refusal") << line("failed with AppError_33 with \"\"") << false;
    }

    void aNewTapOrANewLogForgetsWhatSteamSaid() {
        QFETCH(const QByteArray, says);
        QFETCH(const bool, asks);
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        append(path, says);
        log.read(nextMorning());
        QCOMPARE(log.question().has_value(), asks);
        QCOMPARE(log.refusal().has_value(), !asks);
        log.startLaunch(QStringLiteral("294650"));
        QVERIFY(!log.question());
        QVERIFY(!log.refusal());
        append(path, says);
        log.read(nextMorning());
        QCOMPARE(log.question().has_value(), asks);
        QCOMPARE(log.refusal().has_value(), !asks);
        QVERIFY(QFile::remove(path));
        append(path, "[2026-10-20 15:31:00] System startup time: 16.79 seconds\n");
        log.read(nextMorning());
        QVERIFY(!log.question());
        QVERIFY(!log.refusal());
        QCOMPARE(log.step(), Step::Nothing);
    }

    // Steam may be part-way through a line; it is read once it is whole.
    void aHalfWrittenLineIsReadWhenWhole() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        const QByteArray whole = line("changed task to DownloadingDepots with \"\"");
        append(path, whole.first(40));
        QCOMPARE(log.read(nextMorning()), Step::Nothing);
        append(path, whole.mid(40));
        QCOMPARE(log.read(nextMorning()), Step::Working);
    }

    // Steam began a new log after the tap: all of it is new.
    void aNewLogIsReadFromTheStart() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        append(path, QByteArray(500, 'x') + '\n');
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        QVERIFY(QFile::remove(path));
        append(path, line("changed task to DownloadingDepots with \"\""));
        QCOMPARE(log.read(nextMorning()), Step::Working);
    }

    // No log at the tap, as before Steam's first start: the log that comes
    // later is read from its start.
    void aLogThatComesLaterIsRead() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        QCOMPARE(log.read(nextMorning()), Step::Nothing);
        append(path, line("changed task to DownloadingDepots with \"\""));
        QCOMPARE(log.read(nextMorning()), Step::Working);
    }

    // A new tap forgets what the last game's launch had got to.
    void eachLaunchStartsAfresh() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        append(path, line("failed with AppError_33 with \"\""));
        QCOMPARE(log.read(nextMorning()), Step::Refused);
        log.startLaunch(QStringLiteral("294650"));
        QCOMPARE(log.read(nextMorning()), Step::Nothing);
    }

    // Steam says the game's process ended: the game is over (ADR-0057).
    void theGameEndingIsSeen() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        append(path, line("changed task to Completed with \"\"") + processAdded());
        log.read(nextMorning());
        QVERIFY(!log.gameEnded());
        append(path, processRemoved());
        QCOMPARE(log.read(nextMorning()), Step::GameStarted);
        QVERIFY(log.gameEnded());
    }

    // An end from before the tap, the end of another game, or of a game
    // whose id starts the same, says nothing about this one.
    void onlyThisGameEndingSinceTheTapCounts() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        append(path, processAdded() + processRemoved());
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        log.read(nextMorning());
        QVERIFY(!log.gameEnded());
        append(path, processRemoved("70") + processRemoved("2946501"));
        log.read(nextMorning());
        QVERIFY(!log.gameEnded());
    }

    // A game given up on just before the tap ends after it, and the game the
    // tap asked for starts after that: it has not ended (ADR-0055).
    void aGameStartedAfterAnEndHasNotEnded() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        append(path, processRemoved() + processAdded());
        log.read(nextMorning());
        QVERIFY(!log.gameEnded());
        append(path, processRemoved());
        log.read(nextMorning());
        QVERIFY(log.gameEnded());
    }

    // A new tap forgets that the last one's game ended, and so does a new
    // log: a new client runs nothing yet.
    void aNewTapOrANewLogForgetsTheEnd() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        append(path, processRemoved());
        log.read(nextMorning());
        QVERIFY(log.gameEnded());
        log.startLaunch(QStringLiteral("294650"));
        QVERIFY(!log.gameEnded());
        append(path, processRemoved());
        log.read(nextMorning());
        QVERIFY(log.gameEnded());
        QVERIFY(QFile::remove(path));
        append(path, "[2026-11-07 20:43:00] System startup time: 16.79 seconds\n");
        log.read(nextMorning());
        QVERIFY(!log.gameEnded());
    }

    void noGameSaysNothing() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        append(path, line("changed task to DownloadingDepots with \"\""));
        SteamLaunchLog log(path);
        QCOMPARE(log.read(nextMorning()), Step::Nothing);
        QCOMPARE(SteamLaunchLog::stepOf(line("changed task to DownloadingDepots with \"\""), {}),
                 Step::Nothing);
    }

    // Steam names the tap the moment it takes it (ADR-0037).
    void theTapReachingSteamIsSeen() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        append(path, commandLine("'-applaunch' '2946501'"));
        log.read(nextMorning());
        QVERIFY(!log.reachedSteam());
        append(path, "[2026-10-20 21:40:13] ExecCommandLine: \"'~/.steam/root/ubuntu12_32/steam' "
                     "'-applaunch' '294650'\"\n");
        log.read(nextMorning());
        QVERIFY(log.reachedSteam());
        QVERIFY(!log.steamStartedAt());
    }

    // A client started after the tap runs its own start command; one that
    // takes no tap with it leaves the tap where it was.
    void aClientStartedAfterTheTapIsSeen() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        append(path, commandLine("'-srt-logger-opened' '-silent'"));
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        log.read(nextMorning());
        QVERIFY(!log.steamStartedAt());
        append(path, commandLine("'-srt-logger-opened' '-silent'"));
        log.read(nextMorning());
        QCOMPARE(log.steamStartedAt(),
                 QDateTime::fromString(QStringLiteral("2026-10-20 21:32:29"),
                                       QStringLiteral("yyyy-MM-dd HH:mm:ss")));
        QVERIFY(!log.reachedSteam());
        log.startLaunch(QStringLiteral("294650"));
        QVERIFY(!log.steamStartedAt());
    }

    // A tap made before any Steam ran starts the client with the game.
    void aClientStartedWithTheGameTookTheTap() {
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        append(path, commandLine("'-srt-logger-opened' '-applaunch' '294650'"));
        log.read(nextMorning());
        QVERIFY(log.reachedSteam());
        QVERIFY(!log.steamStartedAt());
    }

    // A client that starts after the tap is a new one, whether it runs its
    // own start command alone, starts with the tap, or begins a new log
    // (#211). The tap's own line, a step, or a start from before the tap is
    // not.
    void aNewClientIsSeen_data() {
        QTest::addColumn<QByteArray>("lines");
        QTest::addColumn<bool>("newLog");
        QTest::addColumn<bool>("started");
        QTest::newRow("its own start")
            << commandLine("'-srt-logger-opened' '-silent'") << false << true;
        QTest::newRow("started with the tap")
            << commandLine("'-srt-logger-opened' '-applaunch' '294650'") << false << true;
        QTest::newRow("a new log")
            << line("changed task to DownloadingDepots with \"\"") << true << true;
        QTest::newRow("the tap alone") << commandLine("'-applaunch' '294650'") << false << false;
        QTest::newRow("a step") << line("changed task to DownloadingDepots with \"\"") << false
                                << false;
    }

    void aNewClientIsSeen() {
        QFETCH(const QByteArray, lines);
        QFETCH(const bool, newLog);
        QFETCH(const bool, started);
        const QTemporaryDir dir;
        const QString path = dir.filePath(QStringLiteral("console_log.txt"));
        append(path, commandLine("'-srt-logger-opened' '-silent'") + QByteArray(500, 'x') + '\n');
        SteamLaunchLog log(path);
        log.startLaunch(QStringLiteral("294650"));
        log.read(nextMorning());
        QVERIFY(!log.clientStarted());
        if (newLog) {
            QVERIFY(QFile::remove(path));
        }
        append(path, lines);
        log.read(nextMorning());
        QCOMPARE(log.clientStarted(), started);
        log.read(nextMorning());
        QCOMPARE(log.clientStarted(), started);
        log.startLaunch(QStringLiteral("294650"));
        QVERIFY(!log.clientStarted());
    }

    void theTimeOfALine_data() {
        QTest::addColumn<QByteArray>("line");
        QTest::addColumn<bool>("valid");
        QTest::newRow("steam") << QByteArray("[2026-10-20 21:32:28] System startup time: 16.79 "
                                             "seconds")
                               << true;
        QTest::newRow("no time") << QByteArray("Running install script evaluator") << false;
        QTest::newRow("not a time") << QByteArray("[2026-13-45 99:00:00] Startup - ") << false;
        QTest::newRow("not an hour") << QByteArray("[2026-10-20 25:32:28] Startup - ") << false;
        QTest::newRow("not a day") << QByteArray("[2026-02-30 21:32:28] Startup - ") << false;
        QTest::newRow("a T for the space")
            << QByteArray("[2026-10-20T21:32:28] Startup - ") << false;
        QTest::newRow("cut short") << QByteArray("[2026-10-20 21:3") << false;
    }

    void theTimeOfALine() {
        QFETCH(const QByteArray, line);
        QFETCH(const bool, valid);
        QCOMPARE(SteamLaunchLog::timeOf(line, nextMorning()).has_value(), valid);
    }

    void theLogIsInTheChildsSteamFolder() {
        QVERIFY(
            SteamLaunchLog::defaultPath().endsWith(QStringLiteral("/Steam/logs/console_log.txt")));
    }
};

} // namespace

QTEST_GUILESS_MAIN(SteamLaunchLogTest)
#include "tst_steamlaunchlog.moc"

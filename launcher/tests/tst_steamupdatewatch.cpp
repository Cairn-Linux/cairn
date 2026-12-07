// SPDX-License-Identifier: Apache-2.0
#include "SteamUpdateWatch.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <QTimer>

namespace {

// When most cases read the logs: an evening of the dev PC's 2026-10-27
// update. A fixed time, so a case reads the same at any hour of the year.
QDateTime fixedNow() {
    return {QDate(2026, 10, 27), QTime(23, 10)};
}

// The child's home data folder for these tests, so Steam's logs are read
// from a folder of the test's, never from the Steam of whoever runs them.
const QTemporaryDir& dataHome() {
    static const QTemporaryDir home;
    return home;
}

// A line as Steam writes it in one of its logs, at `when`.
void steamLogs(const QString& name, const QDateTime& when, const QByteArray& says) {
    QFile log(dataHome().filePath(QStringLiteral("Steam/logs/") + name));
    QVERIFY(log.open(QIODevice::WriteOnly | QIODevice::Append));
    log.write('[' + when.toString(QStringLiteral("yyyy-MM-dd HH:mm:ss")).toLatin1() + "] " + says +
              '\n');
}

void updaterSays(const QDateTime& when, const QByteArray& says) {
    steamLogs(QStringLiteral("bootstrap_log.txt"), when, says);
}

// What the updater of child A's Steam wrote on the kids' laptop on
// 2026-11-22, word for word, with her login replaced by CHILD_A. Steam
// started at her login with nothing to install, and two minutes later, while
// she played, its background loop downloaded an update of the client
// (410 MB) to install at the next start. Copied from the laptop's journal,
// which carries what the updater writes to bootstrap_log.txt. Only lines
// that were copied whole are here; each gap is named where it is.
namespace laptop20261122 {
// The start at login. Left out after the first line: `Process started with
// command-line: …`, which was copied cut short.
constexpr auto login = R"([2026-11-22 12:24:17] Startup - updater built Oct 21 2026 21:09:45
[2026-11-22 12:24:17] Using update UI: xwin
[2026-11-22 12:24:17] Loading cached metrics from disk (/var/home/CHILD_A/.local/share/Steam/package/steam_client_metrics.bin)
[2026-11-22 12:24:17] Using the following download hosts for Public, Realm steamglobal
[2026-11-22 12:24:17] 1. https://client-update.fastly.steamstatic.com, /, Realm 'steamglobal', weight was 900, source = 'update_hosts_cached.vdf'
[2026-11-22 12:24:17] 2. https://client-update.akamai.steamstatic.com, /, Realm 'steamglobal', weight was 400, source = 'update_hosts_cached.vdf'
[2026-11-22 12:24:17] 3. https://client-update.steamstatic.com, /, Realm 'steamglobal', weight was 1, source = 'baked in'
[2026-11-22 12:24:17] Verifying installation...
[2026-11-22 12:24:17] Verifying file sizes only
[2026-11-22 12:24:17] Set status message: Verifying installation...
[2026-11-22 12:24:18] Verification complete
)";
// The background loop finds the update. Left out after the last line: more
// `Package file … missing or incorrect size` lines, then an `Add pending
// download: …` and a `Manifest download: send request` for each package.
constexpr auto found = R"([2026-11-22 12:26:20] Background update loop checking for update. . .
[2026-11-22 12:26:20] Checking for available updates...
[2026-11-22 12:26:20] Downloading manifest: https://client-update.fastly.steamstatic.com/steam_client_steamrt64
[2026-11-22 12:26:20] Manifest download: send request
[2026-11-22 12:26:21] Manifest download: waiting for download to finish
[2026-11-22 12:26:21] Manifest download: finished
[2026-11-22 12:26:21] Downloaded new manifest: /steam_client_steamrt64 version 1794536281, installed version 1792618285, existing pending version 0
[2026-11-22 12:26:21] Package file steamui_websrc_all.zip.vz.3ed8681b2d4ad04b2de391ab3c8f2253e00d5c57_28971200 missing or incorrect size
[2026-11-22 12:26:21] Package file resources_all.zip.vz.316079df9cbbdb1d880867b707d11b71e72a4c34_3499070 missing or incorrect size
[2026-11-22 12:26:21] Package file strings_en_all.zip.feda688b91f12c45b6e576c6ca63705793617543 missing or incorrect size
[2026-11-22 12:26:21] Package file strings_all.zip.vz.ed54b7023585146d4d77ada52d3355fe88a66cad_2074356 missing or incorrect size
[2026-11-22 12:26:21] Package file public_all.zip.vz.29e22ee6ff99f87e8f6da1a89c88bf494c7cb99b_25273791 missing or incorrect size
)";
// The last four seconds of the download. Left out before the first line:
// the same line from 12:26:22 on, which was not copied.
constexpr auto downloading = R"([2026-11-22 12:27:56] Downloading update (399,837 of 410,530 KB)...
[2026-11-22 12:27:56] Downloading update (400,424 of 410,530 KB)...
[2026-11-22 12:27:57] Downloading update (400,803 of 410,530 KB)...
[2026-11-22 12:27:57] Downloading update (401,961 of 410,530 KB)...
[2026-11-22 12:27:57] Downloading update (402,868 of 410,530 KB)...
[2026-11-22 12:27:57] Downloading update (403,994 of 410,530 KB)...
[2026-11-22 12:27:58] Downloading update (404,901 of 410,530 KB)...
[2026-11-22 12:27:58] Downloading update (404,949 of 410,530 KB)...
[2026-11-22 12:27:58] Downloading update (406,180 of 410,530 KB)...
[2026-11-22 12:27:58] Downloading update (407,050 of 410,530 KB)...
[2026-11-22 12:27:59] Downloading update (408,160 of 410,530 KB)...
[2026-11-22 12:27:59] Downloading update (409,286 of 410,530 KB)...
[2026-11-22 12:27:59] Downloading update (409,318 of 410,530 KB)...
[2026-11-22 12:27:59] Downloading update (410,508 of 410,530 KB)...
)";
constexpr auto downloaded = R"([2026-11-22 12:28:00] Downloading update (410,530 of 410,530 KB)...
[2026-11-22 12:28:00] Download complete.
[2026-11-22 12:28:00] Saving metrics to disk (/var/home/CHILD_A/.local/share/Steam/package/steam_client_metrics.bin)
[2026-11-22 12:29:25] uninstalled manifest found in /var/home/CHILD_A/.local/share/Steam/package/steam_client_steamrt64 (1).
)";

QDateTime at(int hour, int minute, int second) {
    return {QDate(2026, 11, 22), QTime(hour, minute, second)};
}
} // namespace laptop20261122

// Lines as Steam wrote them, times and all, at the end of its updater's log.
void updaterWrote(const QByteArray& lines) {
    QFile log(dataHome().filePath(QStringLiteral("Steam/logs/bootstrap_log.txt")));
    QVERIFY(log.open(QIODevice::WriteOnly | QIODevice::Append));
    log.write(lines);
}

// The updater starting the client and finding an update to install first.
void steamStartsUpdating(const QDateTime& when) {
    updaterSays(when, "Startup - updater built Sep  3 2026 01:31:48");
    updaterSays(when, "Found pending update");
    updaterSays(when, "Installing update...");
}

// The client's own start command, which it runs once it has started.
void steamStartsItself(const QDateTime& when) {
    steamLogs(QStringLiteral("console_log.txt"), when,
              "ExecCommandLine: \"'~/.steam/root/ubuntu12_32/steam' '-srt-logger-opened' "
              "'-silent'\"");
}

// A process list of the test's own: one process of this user with the name
// `name`, or none when `name` is empty.
struct Processes {
    QTemporaryDir dir;
    explicit Processes(const QByteArray& name) {
        if (name.isEmpty()) {
            return;
        }
        QDir(dir.path()).mkpath(QStringLiteral("4242"));
        QFile comm(dir.filePath(QStringLiteral("4242/comm")));
        if (comm.open(QIODevice::WriteOnly)) {
            comm.write(name + '\n');
        }
    }
};

// The watch's own timer, which reads every 5 s while it is active.
bool timerRuns(const SteamUpdateWatch& watch) {
    const QTimer* timer = watch.findChild<QTimer*>();
    return timer != nullptr && timer->isActive();
}

int timerInterval(const SteamUpdateWatch& watch) {
    const QTimer* timer = watch.findChild<QTimer*>();
    return timer != nullptr ? timer->interval() : 0;
}

// What the launcher wrote to the journal since the case began.
QStringList& journal() {
    static QStringList lines;
    return lines;
}

QtMessageHandler& testHandler() {
    static QtMessageHandler handler = nullptr;
    return handler;
}

void keepJournal(QtMsgType type, const QMessageLogContext& context, const QString& message) {
    if (type == QtInfoMsg) {
        journal().append(message);
    }
    if (testHandler() != nullptr) {
        testHandler()(type, context, message);
    }
}

class SteamUpdateWatchTest : public QObject {
    Q_OBJECT

private slots:
    void initTestCase() {
        QVERIFY(dataHome().isValid());
        qputenv("XDG_DATA_HOME", dataHome().path().toUtf8());
        QVERIFY(QDir(dataHome().path()).mkpath(QStringLiteral("Steam/logs")));
        testHandler() = qInstallMessageHandler(keepJournal);
    }

    void cleanupTestCase() {
        qInstallMessageHandler(testHandler());
    }

    void init() {
        for (const QString& name :
             {QStringLiteral("bootstrap_log.txt"), QStringLiteral("console_log.txt")}) {
            QFile::remove(dataHome().filePath(QStringLiteral("Steam/logs/") + name));
        }
        journal().clear();
    }

    void anUpdateWithSteamRunningTurnsItOn_data() {
        QTest::addColumn<bool>("restarting");
        QTest::newRow("installing") << false;
        QTest::newRow("started again after it") << true;
    }

    // Updating, and Restarting right after it, with a `steam` running.
    void anUpdateWithSteamRunningTurnsItOn() {
        QFETCH(const bool, restarting);
        const Processes steam("steam");
        steamStartsUpdating(fixedNow().addSecs(-40));
        if (restarting) {
            updaterSays(fixedNow().addSecs(-3), "Update complete, launching Steam...");
            updaterSays(fixedNow().addSecs(-3), "Shutdown");
            updaterSays(fixedNow().addSecs(-3), "Startup - updater built Oct 13 2026 18:44:25");
            updaterSays(fixedNow().addSecs(-2), "Verifying installation...");
        }
        SteamUpdateWatch watch(this);
        watch.setProcessRoot(steam.dir.path());
        const QSignalSpy changed(&watch, &SteamUpdateWatch::updatingChanged);
        watch.readAt(fixedNow());
        QVERIFY(watch.updating());
        QCOMPARE(changed.count(), 1);
        const QString started =
            restarting ? QStringLiteral("23:09:57") : QStringLiteral("23:09:20");
        QCOMPARE(journal(), QStringList{QStringLiteral("Steam started updating itself at %1 by its "
                                                       "log, so its games wait on the tiles.")
                                            .arg(started)});
        watch.readAt(fixedNow().addSecs(1));
        QCOMPARE(changed.count(), 1);
        QCOMPARE(journal().size(), 1);
    }

    void otherwiseItStaysOff_data() {
        QTest::addColumn<QByteArray>("process");
        QTest::addColumn<QString>("steam");
        QTest::newRow("a plain start") << QByteArray("steam") << QStringLiteral("starting");
        QTest::newRow("started") << QByteArray("steam") << QStringLiteral("started");
        QTest::newRow("a start over 20 minutes ago")
            << QByteArray("steam") << QStringLiteral("long ago");
        QTest::newRow("no steam running") << QByteArray() << QStringLiteral("updating");
        QTest::newRow("only another of Steam's programs")
            << QByteArray("steamwebhelper") << QStringLiteral("updating");
    }

    void otherwiseItStaysOff() {
        QFETCH(const QByteArray, process);
        QFETCH(const QString, steam);
        const Processes processes(process);
        if (steam == QStringLiteral("starting")) {
            updaterSays(fixedNow().addSecs(-5), "Startup - updater built Oct 13 2026 18:44:25");
            updaterSays(fixedNow().addSecs(-5), "Checking for update on startup");
            updaterSays(fixedNow().addSecs(-4), "Nothing to do");
        } else if (steam == QStringLiteral("started")) {
            steamStartsUpdating(fixedNow().addSecs(-80));
            steamStartsItself(fixedNow().addSecs(-5));
        } else if (steam == QStringLiteral("long ago")) {
            steamStartsUpdating(fixedNow().addSecs(qint64{-21} * 60));
        } else {
            steamStartsUpdating(fixedNow().addSecs(-40));
        }
        SteamUpdateWatch watch(this);
        watch.setProcessRoot(processes.dir.path());
        const QSignalSpy changed(&watch, &SteamUpdateWatch::updatingChanged);
        watch.readAt(fixedNow());
        QVERIFY(!watch.updating());
        QCOMPARE(changed.count(), 0);
        QVERIFY(journal().isEmpty());
    }

    // The kids' laptop, 2026-11-22: Steam downloaded an update of itself
    // while a child played. Its updater wrote "Downloaded new manifest" and
    // "Downloading update", which at a start mean Steam is updating. The
    // client had run its own start command by then, so the tiles must not
    // wait: her game ran on through the download, and she opened it again
    // 37 s after the download ended.
    void aDownloadWhileAChildPlaysLeavesTheTilesAlone() {
        using namespace laptop20261122;
        const Processes steam("steam");
        updaterWrote(login);
        // Not from the laptop: the client writes its start command to
        // console_log.txt, which the journal does not carry and nobody
        // copied that day. This is the dev PC's line, at the second the
        // launcher's journal says Steam was getting her first game ready.
        steamStartsItself(at(12, 24, 49));
        SteamUpdateWatch watch(this);
        watch.setProcessRoot(steam.dir.path());
        const QSignalSpy changed(&watch, &SteamUpdateWatch::updatingChanged);
        watch.readAt(at(12, 24, 50));
        QVERIFY(!watch.updating());

        updaterWrote(found);
        watch.readAt(at(12, 26, 21));
        QVERIFY(!watch.updating());
        updaterWrote(downloading);
        watch.readAt(at(12, 27, 59));
        QVERIFY(!watch.updating());
        updaterWrote(downloaded);
        watch.readAt(at(12, 28, 0));
        QVERIFY(!watch.updating());
        watch.readAt(at(12, 29, 25));
        QVERIFY(!watch.updating());
        QCOMPARE(changed.count(), 0);
        QVERIFY(journal().isEmpty());

        // The start command alone tells this from an update at a start: the
        // same lines without it would make the tiles wait.
        QVERIFY(QFile::remove(dataHome().filePath(QStringLiteral("Steam/logs/console_log.txt"))));
        watch.readAt(at(12, 29, 25));
        QVERIFY(watch.updating());
    }

    void itEndsAtTheClientsStartCommand_data() {
        QTest::addColumn<qint64>("seconds");
        QTest::addColumn<qint64>("readLater");
        QTest::addColumn<QString>("after");
        QTest::newRow("a minute") << qint64{57} << qint64{300} << QStringLiteral("57 seconds");
        QTest::newRow("thirteen minutes")
            << qint64{(13 * 60) + 10} << qint64{300} << QStringLiteral("13 minutes");
        // Paused until the last start is over 20 minutes old: Steam's own
        // start command is still found, so the line is the same.
        QTest::newRow("read again after 30 minutes")
            << qint64{57} << (qint64{30} * 60) << QStringLiteral("57 seconds");
    }

    // The journal's times are Steam's own, from the start it saw the
    // update in to the client's start command.
    void itEndsAtTheClientsStartCommand() {
        QFETCH(const qint64, seconds);
        QFETCH(const qint64, readLater);
        QFETCH(const QString, after);
        const Processes steam("steam");
        const QDateTime start = fixedNow();
        steamStartsUpdating(start);
        SteamUpdateWatch watch(this);
        watch.setProcessRoot(steam.dir.path());
        watch.readAt(start.addSecs(5));
        QVERIFY(watch.updating());
        updaterSays(start.addSecs(seconds - 18), "Update complete, launching Steam...");
        updaterSays(start.addSecs(seconds - 18), "Startup - updater built Oct 21 2026 21:09:45");
        watch.readAt(start.addSecs(seconds - 10));
        QVERIFY(watch.updating());
        steamStartsItself(start.addSecs(seconds));
        // Read a while later, as after a pause: the line keeps Steam's times.
        watch.readAt(start.addSecs(seconds + readLater));
        QVERIFY(!watch.updating());
        QCOMPARE(journal().size(), 2);
        QCOMPARE(journal().last(),
                 QStringLiteral("Steam finished updating itself at %1 by its "
                                "log, after %2. Its games open again.")
                     .arg(start.addSecs(seconds).toString(QStringLiteral("HH:mm:ss")), after));
    }

    void itEndsWhenTheLastStartIsTwentyMinutesOld() {
        const Processes steam("steam");
        steamStartsUpdating(fixedNow());
        SteamUpdateWatch watch(this);
        watch.setProcessRoot(steam.dir.path());
        watch.readAt(fixedNow().addSecs(60));
        QVERIFY(watch.updating());
        watch.readAt(fixedNow().addSecs((qint64{20} * 60) + 1));
        QVERIFY(!watch.updating());
        QCOMPARE(journal().last(),
                 QStringLiteral("Steam's log has shown no start for 20 minutes, so its games open "
                                "again on the tiles. Steam may still be updating."));
    }

    void itEndsWhenSteamStops() {
        const Processes steam("steam");
        const Processes none("");
        steamStartsUpdating(fixedNow());
        SteamUpdateWatch watch(this);
        watch.setProcessRoot(steam.dir.path());
        watch.readAt(fixedNow().addSecs(10));
        QVERIFY(watch.updating());
        watch.setProcessRoot(none.dir.path());
        watch.readAt(fixedNow().addSecs(15));
        QVERIFY(!watch.updating());
        QCOMPARE(journal().last(),
                 QStringLiteral("Steam is not running, so its games open again on the tiles."));
    }

    // Not active: nothing is read and the last answer stays. Becoming
    // active reads at once, and then every 5 s.
    void itReadsOnlyWhileActive() {
        const Processes steam("steam");
        const QDateTime now = QDateTime::currentDateTime();
        steamStartsUpdating(now.addSecs(-30));
        SteamUpdateWatch watch(this);
        watch.setProcessRoot(steam.dir.path());
        QVERIFY(!watch.updating());
        QVERIFY(!timerRuns(watch));
        const QSignalSpy activeChanged(&watch, &SteamUpdateWatch::activeChanged);
        watch.setActive(true);
        QCOMPARE(activeChanged.count(), 1);
        QVERIFY(watch.updating());
        QVERIFY(timerRuns(watch));
        QCOMPARE(timerInterval(watch), 5000);
        watch.setActive(false);
        QVERIFY(!timerRuns(watch));
        steamStartsItself(now);
        const Processes none("");
        watch.setProcessRoot(none.dir.path());
        QVERIFY(watch.updating());
        QCOMPARE(journal().size(), 1);
        watch.setActive(true);
        QVERIFY(!watch.updating());
        QCOMPARE(journal().size(), 2);
        QVERIFY(journal().last().startsWith(QStringLiteral("Steam finished updating itself")));
    }

    // A pause in the middle of an update writes no second "started" line.
    void oneStartedLineForAnUpdateAcrossAPause() {
        const Processes steam("steam");
        steamStartsUpdating(QDateTime::currentDateTime().addSecs(-30));
        SteamUpdateWatch watch(this);
        watch.setProcessRoot(steam.dir.path());
        watch.setActive(true);
        QVERIFY(watch.updating());
        watch.setActive(false);
        watch.setActive(true);
        watch.readAt(QDateTime::currentDateTime());
        QVERIFY(watch.updating());
        QCOMPARE(journal().size(), 1);
        QVERIFY(journal().first().startsWith(QStringLiteral("Steam started updating itself")));
    }

    // Only a game that starts in Steam is held back, and only while Steam
    // is updating itself by a read made at the press.
    void aPressIsHeldBackOnlyForSteamWhileItUpdates() {
        const Processes steam("steam");
        const QStringList game = {QStringLiteral("steam"), QStringLiteral("-applaunch"),
                                  QStringLiteral("292780")};
        const QStringList draw = {QStringLiteral("tuxpaint")};
        SteamUpdateWatch watch(this);
        watch.setProcessRoot(steam.dir.path());
        watch.setActive(true);
        QVERIFY(!watch.holdsBack(QStringLiteral("Pajama Sam 2"), game));
        steamStartsUpdating(QDateTime::currentDateTime().addSecs(-30));
        watch.readAt(QDateTime::currentDateTime());
        QVERIFY(watch.updating());
        QVERIFY(!watch.holdsBack(QStringLiteral("Draw"), draw));
        QVERIFY(watch.holdsBack(QStringLiteral("Pajama Sam 2"), game));
        QVERIFY(watch.holdsBack(QStringLiteral("Pajama Sam 2"), game));
        QCOMPARE(journal().count(QStringLiteral("Pajama Sam 2 did not open: Steam is updating "
                                                "itself.")),
                 1);
        steamStartsItself(QDateTime::currentDateTime());
        QVERIFY(!watch.holdsBack(QStringLiteral("Pajama Sam 2"), game));
        QVERIFY(!watch.updating());
    }
};

} // namespace

QTEST_GUILESS_MAIN(SteamUpdateWatchTest)
#include "tst_steamupdatewatch.moc"

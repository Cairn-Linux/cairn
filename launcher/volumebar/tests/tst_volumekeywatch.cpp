// SPDX-License-Identifier: Apache-2.0
#include "VolumeKeyWatch.h"

#include <QFile>
#include <QProcess>
#include <QSignalSpy>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QTest>

#include <chrono>
#include <fcntl.h>
#include <sys/file.h>
#include <unistd.h>

namespace {

using namespace std::chrono_literals;

// How long a test waits to be sure nothing was heard.
constexpr int quietMilliseconds = 300;

// Writes as the helper does: the file emptied, then the text.
void write(const QString& path, const QByteArray& text) {
    QFile file(path);
    QVERIFY(file.open(QIODevice::WriteOnly | QIODevice::Truncate));
    QCOMPARE(file.write(text), text.size());
}

// Whether a descriptor of another open file, as the helper's, can take a
// shared lock on the file now. The helper writes only when it cannot.
bool helperFindsNoBar(const QString& path) {
    const int descriptor = ::open(QFile::encodeName(path).constData(), O_RDONLY | O_CLOEXEC);
    if (descriptor < 0) {
        return false;
    }
    const bool locked = ::flock(descriptor, LOCK_SH | LOCK_NB) == 0;
    ::close(descriptor);
    return locked;
}

// Whether no one holds any lock on the file now.
bool exclusiveLockFree(const QString& path) {
    const int descriptor = ::open(QFile::encodeName(path).constData(), O_RDONLY | O_CLOEXEC);
    if (descriptor < 0) {
        return false;
    }
    const bool locked = ::flock(descriptor, LOCK_EX | LOCK_NB) == 0;
    ::close(descriptor);
    return locked;
}

class VolumeKeyWatchTest : public QObject {
    Q_OBJECT

private slots:
    void startMakesTheFolderAndTheFile() {
        const QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString path = dir.filePath(QStringLiteral("cairn/volume-bar"));
        VolumeKeyWatch watch;
        QCOMPARE(watch.start(path), VolumeKeyWatch::Start::Listening);
        QVERIFY2(QFile::exists(path), "the bar makes the file the helper writes");
    }

    // The helper's test for a running bar: its shared lock fails while the
    // bar lives, and works once the bar has gone, however it went.
    void theLockSaysWhetherABarIsRunning() {
        const QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString path = dir.filePath(QStringLiteral("volume-bar"));
        {
            VolumeKeyWatch watch;
            QCOMPARE(watch.start(path), VolumeKeyWatch::Start::Listening);
            QVERIFY(!helperFindsNoBar(path));
        }
        QVERIFY(helperFindsNoBar(path));
    }

    // labwc's autostart runs once a session, but a second bar must never
    // show a second bar over the first.
    void aSecondBarLeaves() {
        const QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString path = dir.filePath(QStringLiteral("volume-bar"));
        VolumeKeyWatch first;
        QCOMPARE(first.start(path), VolumeKeyWatch::Start::Listening);
        VolumeKeyWatch second;
        QCOMPARE(second.start(path, 100ms), VolumeKeyWatch::Start::AnotherBarRuns);
    }

    // A helper checking for a bar holds a shared lock for a moment; a bar
    // that starts just then waits it out. Here the system's own flock holds
    // one for 300 ms, as a stand-in for the helper's.
    void aBarWaitsOutAHelpersMoment() {
        const QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString path = dir.filePath(QStringLiteral("volume-bar"));
        write(path, QByteArray());
        QStringList holdALock;
        holdALock << QStringLiteral("--shared") << path << QStringLiteral("sleep")
                  << QStringLiteral("0.3");
        QProcess helper;
        helper.start(QStringLiteral("flock"), holdALock);
        QVERIFY(helper.waitForStarted());
        QTRY_VERIFY(!exclusiveLockFree(path));
        VolumeKeyWatch watch;
        QCOMPARE(watch.start(path, 5s), VolumeKeyWatch::Start::Listening);
        QVERIFY(helper.waitForFinished());
        QCOMPARE(helper.exitCode(), 0);
        // The bar took its lock once the helper let go.
        QVERIFY(!helperFindsNoBar(path));
    }

    void aWriteIsHeard() {
        const QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString path = dir.filePath(QStringLiteral("volume-bar"));
        VolumeKeyWatch watch;
        QCOMPARE(watch.start(path), VolumeKeyWatch::Start::Listening);
        const QSignalSpy heard(&watch, &VolumeKeyWatch::heard);
        write(path, "Volume: 0.42\n");
        QTRY_COMPARE(heard.count(), 1);
        QCOMPARE(heard.first().first().toByteArray(), QByteArray("Volume: 0.42"));
    }

    // wpctl gave nothing, and the helper wrote an empty line: still a press.
    void anEmptyLineIsHeard() {
        const QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString path = dir.filePath(QStringLiteral("volume-bar"));
        VolumeKeyWatch watch;
        QCOMPARE(watch.start(path), VolumeKeyWatch::Start::Listening);
        const QSignalSpy heard(&watch, &VolumeKeyWatch::heard);
        write(path, "\n");
        QTRY_COMPARE(heard.count(), 1);
        QCOMPARE(heard.first().first().toByteArray(), QByteArray());
    }

    // The helper empties the file before it writes; the empty file alone is
    // no press.
    void anEmptiedFileIsNotHeard() {
        const QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString path = dir.filePath(QStringLiteral("volume-bar"));
        write(path, "Volume: 0.42\n");
        VolumeKeyWatch watch;
        QCOMPARE(watch.start(path), VolumeKeyWatch::Start::Listening);
        const QSignalSpy heard(&watch, &VolumeKeyWatch::heard);
        write(path, QByteArray());
        QTest::qWait(quietMilliseconds);
        QCOMPARE(heard.count(), 0);
    }

    // A line with no end yet is not heard, and is heard once it ends.
    void anUnfinishedLineWaitsForItsEnd() {
        const QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString path = dir.filePath(QStringLiteral("volume-bar"));
        VolumeKeyWatch watch;
        QCOMPARE(watch.start(path), VolumeKeyWatch::Start::Listening);
        const QSignalSpy heard(&watch, &VolumeKeyWatch::heard);
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Unbuffered));
        file.write("Volume: 0.4");
        QTest::qWait(quietMilliseconds);
        QCOMPARE(heard.count(), 0);
        file.write("2\n");
        QTRY_COMPARE(heard.count(), 1);
        QCOMPARE(heard.first().first().toByteArray(), QByteArray("Volume: 0.42"));
    }

    void onlyTheFirstLineIsHeard() {
        const QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString path = dir.filePath(QStringLiteral("volume-bar"));
        VolumeKeyWatch watch;
        QCOMPARE(watch.start(path), VolumeKeyWatch::Start::Listening);
        const QSignalSpy heard(&watch, &VolumeKeyWatch::heard);
        write(path, "Volume: 0.42 [MUTED]\nVolume: 0.99\n");
        QTRY_COMPARE(heard.count(), 1);
        QCOMPARE(heard.first().first().toByteArray(), QByteArray("Volume: 0.42 [MUTED]"));
    }

    // wpctl's answer is one short line; a long one without an end is not
    // the helper's, and is never read whole.
    void aLongLineWithNoEndIsNotHeard() {
        const QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString path = dir.filePath(QStringLiteral("volume-bar"));
        VolumeKeyWatch watch;
        QCOMPARE(watch.start(path), VolumeKeyWatch::Start::Listening);
        const QSignalSpy heard(&watch, &VolumeKeyWatch::heard);
        write(path, QByteArray(300, 'x') + '\n');
        QTest::qWait(quietMilliseconds);
        QCOMPARE(heard.count(), 0);
    }

    // What was in the file before the bar started is not shown at login.
    void nothingIsHeardAtStart() {
        const QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString path = dir.filePath(QStringLiteral("volume-bar"));
        write(path, "Volume: 0.42\n");
        VolumeKeyWatch watch;
        const QSignalSpy heard(&watch, &VolumeKeyWatch::heard);
        QCOMPARE(watch.start(path), VolumeKeyWatch::Start::Listening);
        QTest::qWait(quietMilliseconds);
        QCOMPARE(heard.count(), 0);
        QCOMPARE(QFile(path).size(), QByteArray("Volume: 0.42\n").size());
    }

    void aFolderThatCannotBeMadeFails() {
        const QTemporaryDir dir;
        QVERIFY(dir.isValid());
        // A file where the folder would be: no one can make the folder.
        write(dir.filePath(QStringLiteral("cairn")), QByteArray());
        VolumeKeyWatch watch;
        QCOMPARE(watch.start(dir.filePath(QStringLiteral("cairn/volume-bar"))),
                 VolumeKeyWatch::Start::Failed);
    }

    void theSessionsFileIsInItsRuntimeFolder() {
        QCOMPARE(VolumeKeyWatch::sessionPath(),
                 QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation) +
                     QStringLiteral("/cairn/volume-bar"));
    }
};

} // namespace

QTEST_GUILESS_MAIN(VolumeKeyWatchTest)
#include "tst_volumekeywatch.moc"

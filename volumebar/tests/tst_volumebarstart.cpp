// SPDX-License-Identifier: Apache-2.0
#include "VolumeBarStart.h"
#include "VolumeKeyWatch.h"
#include "VolumeLook.h"

#include <QFile>
#include <QTemporaryDir>
#include <QTest>

#include <chrono>

namespace {

using namespace std::chrono_literals;

// How long a test waits to be sure nothing showed.
constexpr int quietMilliseconds = 300;

// Writes as the helper does: the file emptied, then wpctl's line.
void write(const QString& path, const QByteArray& text) {
    QFile file(path);
    QVERIFY(file.open(QIODevice::WriteOnly | QIODevice::Truncate));
    QCOMPARE(file.write(text), text.size());
}

class VolumeBarStartTest : public QObject {
    Q_OBJECT

private slots:
    // What main.cpp does: each line the helper writes shows the bar, at
    // 100% and at 0% too (#171).
    void eachPressShowsTheBar() {
        const QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString path = dir.filePath(QStringLiteral("cairn/volume-bar"));
        VolumeKeyWatch watch;
        VolumeLook look;
        QCOMPARE(VolumeBarStart::listen(watch, look, path), VolumeKeyWatch::Start::Listening);
        QVERIFY(!look.shown());
        write(path, "Volume: 1.00\n");
        QTRY_VERIFY(look.shown());
        QCOMPARE(look.level(), 100);
        write(path, "Volume: 0.00\n");
        QTRY_COMPARE(look.level(), 0);
        QVERIFY(look.shown());
        QVERIFY(look.silent());
    }

    // A second bar in the same session leaves, and never shows a second bar
    // over the first.
    void aSecondBarShowsNothing() {
        const QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const QString path = dir.filePath(QStringLiteral("volume-bar"));
        VolumeKeyWatch firstWatch;
        VolumeLook firstLook;
        QCOMPARE(VolumeBarStart::listen(firstWatch, firstLook, path),
                 VolumeKeyWatch::Start::Listening);
        VolumeKeyWatch secondWatch;
        VolumeLook secondLook;
        QCOMPARE(VolumeBarStart::listen(secondWatch, secondLook, path, 100ms),
                 VolumeKeyWatch::Start::AnotherBarRuns);
        write(path, "Volume: 0.42\n");
        QTRY_VERIFY(firstLook.shown());
        QTest::qWait(quietMilliseconds);
        QVERIFY(!secondLook.shown());
    }

    // A file that cannot be watched: nothing ever shows.
    void aFileThatCannotBeWatchedShowsNothing() {
        const QTemporaryDir dir;
        QVERIFY(dir.isValid());
        // A file where the folder would be: no one can make the folder.
        write(dir.filePath(QStringLiteral("cairn")), QByteArray());
        VolumeKeyWatch watch;
        VolumeLook look;
        QCOMPARE(
            VolumeBarStart::listen(watch, look, dir.filePath(QStringLiteral("cairn/volume-bar"))),
            VolumeKeyWatch::Start::Failed);
        QVERIFY(!look.shown());
    }
};

} // namespace

QTEST_GUILESS_MAIN(VolumeBarStartTest)
#include "tst_volumebarstart.moc"

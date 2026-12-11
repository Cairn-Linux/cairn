// SPDX-License-Identifier: Apache-2.0
#include "VolumeReading.h"

#include <QTest>

namespace {

class VolumeReadingTest : public QObject {
    Q_OBJECT

private slots:
    // What wpctl 0.5 writes for get-volume in the C locale, which
    // cairn-volume asks in.
    void readsWpctlsAnswer_data() {
        QTest::addColumn<QByteArray>("line");
        QTest::addColumn<int>("percent");
        QTest::addColumn<bool>("muted");
        QTest::newRow("on") << QByteArray("Volume: 0.65") << 65 << false;
        QTest::newRow("muted") << QByteArray("Volume: 0.65 [MUTED]") << 65 << true;
        QTest::newRow("silent") << QByteArray("Volume: 0.00") << 0 << false;
        QTest::newRow("full") << QByteArray("Volume: 1.00") << 100 << false;
        QTest::newRow("full and muted") << QByteArray("Volume: 1.00 [MUTED]") << 100 << true;
        // Set past 100% by something other than the keys, which stop there.
        QTest::newRow("louder than full") << QByteArray("Volume: 1.50") << 150 << false;
        // 0.07 * 100 is 7.000000000000001 in a double; the level is 7.
        QTest::newRow("a step from silent") << QByteArray("Volume: 0.07") << 7 << false;
        // 0.29 * 100 is 28.999999999999996, and 0.57 and 0.58 fall just
        // short the same way: rounded, never cut off. Plasma or another
        // tool can set such a level.
        QTest::newRow("just under 29") << QByteArray("Volume: 0.29") << 29 << false;
        QTest::newRow("just under 57") << QByteArray("Volume: 0.57") << 57 << false;
        QTest::newRow("just under 58") << QByteArray("Volume: 0.58") << 58 << false;
    }
    void readsWpctlsAnswer() {
        QFETCH(const QByteArray, line);
        QFETCH(const int, percent);
        QFETCH(const bool, muted);
        const std::optional<VolumeReading> reading = VolumeReading::fromWpctl(line);
        QVERIFY(reading.has_value());
        QCOMPARE(reading.value_or(VolumeReading()).percent, percent);
        QCOMPARE(reading.value_or(VolumeReading()).muted, muted);
    }

    // Anything else is not a reading, and the bar says the sound is not
    // working rather than show a level it guessed.
    void anythingElseIsNoReading_data() {
        QTest::addColumn<QByteArray>("line");
        // What the helper writes when wpctl gave nothing.
        QTest::newRow("empty") << QByteArray();
        QTest::newRow("no PipeWire") << QByteArray("Could not connect to PipeWire");
        QTest::newRow("no speaker yet") << QByteArray(
            "Translate ID error: '-1' is not a valid ID (returned by default-nodes-api)");
        // A locale with a decimal comma, which the helper never asks in.
        QTest::newRow("comma") << QByteArray("Volume: 0,65");
        QTest::newRow("more after it") << QByteArray("Volume: 0.65 extra");
        QTest::newRow("small letter") << QByteArray("volume: 0.65");
        QTest::newRow("one decimal") << QByteArray("Volume: 0.6");
        QTest::newRow("no number") << QByteArray("Volume: ");
        QTest::newRow("negative") << QByteArray("Volume: -0.10");
        QTest::newRow("too many digits") << QByteArray("Volume: 99999999999.00");
        QTest::newRow("space before") << QByteArray(" Volume: 0.65");
        QTest::newRow("newline left on") << QByteArray("Volume: 0.65\n");
        QTest::newRow("other words") << QByteArray("Volume: 0.65 [muted]");
    }
    void anythingElseIsNoReading() {
        QFETCH(const QByteArray, line);
        QVERIFY(!VolumeReading::fromWpctl(line).has_value());
    }
};

} // namespace

QTEST_GUILESS_MAIN(VolumeReadingTest)
#include "tst_volumereading.moc"

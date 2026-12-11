// SPDX-License-Identifier: Apache-2.0
#include "VolumeLook.h"

#include <QSignalSpy>
#include <QTest>

namespace {

// Short, so the tests that wait for the bar to go are quick.
constexpr int showMilliseconds = 50;

class VolumeLookTest : public QObject {
    Q_OBJECT

private slots:
    // Nothing shows at login, before any key.
    void nothingShowsBeforeAKey() {
        const VolumeLook look;
        QVERIFY(!look.shown());
        QCOMPARE(look.showMilliseconds(), 2000);
    }

    void aReadingShowsItsLevel() {
        VolumeLook look;
        look.show("Volume: 0.42");
        QVERIFY(look.shown());
        QVERIFY(look.known());
        QCOMPARE(look.level(), 42);
        QVERIFY(!look.muted());
    }

    // Down while muted still shows the level, under the cover.
    void aMutedReadingSaysTheSoundIsOff() {
        VolumeLook look;
        look.show("Volume: 0.35 [MUTED]");
        QVERIFY(look.shown());
        QVERIFY(look.known());
        QCOMPARE(look.level(), 35);
        QVERIFY(look.muted());
    }

    // Up at 100% and Down at 0% still show, so the child sees the key
    // worked (#171).
    void theEndsShowToo() {
        VolumeLook look;
        look.show("Volume: 1.00");
        QVERIFY(look.shown());
        QCOMPARE(look.level(), 100);
        look.show("Volume: 0.00");
        QVERIFY(look.shown());
        QCOMPARE(look.level(), 0);
    }

    // Set past 100% by something other than the keys: a full bar.
    void louderThanFullIsAFullBar() {
        VolumeLook look;
        look.show("Volume: 1.50");
        QCOMPARE(look.level(), 100);
    }

    // No answer, or one that cannot be read: the bar still shows, so the
    // child sees the key did something, and says the sound is not working.
    void anAnswerThatCannotBeReadSaysSo_data() {
        QTest::addColumn<QByteArray>("answer");
        QTest::newRow("empty") << QByteArray();
        QTest::newRow("error") << QByteArray("Could not connect to PipeWire");
    }
    void anAnswerThatCannotBeReadSaysSo() {
        QFETCH(const QByteArray, answer);
        VolumeLook look;
        look.show("Volume: 0.42 [MUTED]");
        look.show(answer);
        QVERIFY(look.shown());
        QVERIFY(!look.known());
        QCOMPARE(look.level(), 0);
        QVERIFY(!look.muted());
    }

    void theBarGoesAfterItsTime() {
        VolumeLook look;
        look.setShowMilliseconds(showMilliseconds);
        const QSignalSpy changes(&look, &VolumeLook::lookChanged);
        look.show("Volume: 0.42");
        QCOMPARE(changes.count(), 1);
        QTRY_VERIFY(!look.shown());
        QCOMPARE(changes.count(), 2);
        // Only the showing ends; the last reading stays for the next time.
        QCOMPARE(look.level(), 42);
    }

    // A held key presses 25 times a second; the bar stays up while it is
    // held, and goes its time after the last press.
    void eachPressStartsItsTimeAgain() {
        VolumeLook look;
        look.setShowMilliseconds(1000);
        look.show("Volume: 0.40");
        QTest::qWait(700);
        look.show("Volume: 0.45");
        // 1400 ms after the first press: gone by now without the second.
        QTest::qWait(700);
        QVERIFY(look.shown());
        QCOMPARE(look.level(), 45);
        QTRY_VERIFY(!look.shown());
    }

    // Every press is a change to show, even when the level is the same, as
    // Up at 100% is.
    void everyPressIsAChange() {
        VolumeLook look;
        const QSignalSpy changes(&look, &VolumeLook::lookChanged);
        look.show("Volume: 1.00");
        look.show("Volume: 1.00");
        QCOMPARE(changes.count(), 2);
    }

    void theTimeCanBeChanged() {
        VolumeLook look;
        const QSignalSpy changes(&look, &VolumeLook::showMillisecondsChanged);
        look.setShowMilliseconds(showMilliseconds);
        look.setShowMilliseconds(showMilliseconds);
        QCOMPARE(look.showMilliseconds(), showMilliseconds);
        QCOMPARE(changes.count(), 1);
    }
};

} // namespace

QTEST_GUILESS_MAIN(VolumeLookTest)
#include "tst_volumelook.moc"

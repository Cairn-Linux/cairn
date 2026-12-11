// SPDX-License-Identifier: Apache-2.0
#include "WheelRows.h"

#include <QTest>

namespace {

static_assert(WheelRows::rowPixels == 100, "the cases below are written for a row of 100 px");

// A wheel turned by `angle`: a notch is 120, down is negative.
int turn(WheelRows& rows, int angle, qint64 sinceLast = 0) {
    return rows.add(angle, 0, Qt::NoScrollPhase, sinceLast);
}

// Two fingers moved `pixels` on a touchpad in one event, as Qt on Wayland
// sends it: the angle is twelve times the pixels. Down is negative.
int move(WheelRows& rows, int pixels, qint64 sinceLast = 0) {
    return rows.add(pixels * 12, pixels, Qt::ScrollUpdate, sinceLast);
}

// The fingers lift: no distance, and the gesture's end.
int lift(WheelRows& rows) {
    return rows.add(0, 0, Qt::ScrollEnd, 0);
}

class WheelRowsTest : public QObject {
    Q_OBJECT

private slots:
    void aNotchIsARow() {
        WheelRows rows;
        QCOMPARE(turn(rows, -WheelRows::notch), 1);
        QCOMPARE(turn(rows, -WheelRows::notch), 1);
        QCOMPARE(turn(rows, WheelRows::notch), -1);
    }

    // A high-resolution wheel sends parts of a notch.
    void partsOfANotchAddUpToARow() {
        WheelRows rows;
        QCOMPARE(turn(rows, -30), 0);
        QCOMPARE(turn(rows, -30), 0);
        QCOMPARE(turn(rows, -30), 0);
        QCOMPARE(turn(rows, -30), 1);
        for (int part = 0; part < 7; ++part) {
            QCOMPARE(turn(rows, 15), 0);
        }
        QCOMPARE(turn(rows, 15), -1);
    }

    void twoNotchesAtOnceAreTwoRows() {
        WheelRows rows;
        QCOMPARE(turn(rows, -2 * WheelRows::notch), 2);
        QCOMPARE(turn(rows, 3 * WheelRows::notch), -3);
    }

    void fingersMoveARowForEachRowOfPixels() {
        WheelRows rows;
        for (int step = 0; step < 9; ++step) {
            QCOMPARE(move(rows, -10), 0);
        }
        QCOMPARE(move(rows, -10), 1);
        // Moves of any size add up, and what is left over waits.
        QCOMPARE(move(rows, -7), 0);
        QCOMPARE(move(rows, -33), 0);
        QCOMPARE(move(rows, -85), 1); // 125: a row, and 25 left
        QCOMPARE(move(rows, -75), 1);
        QCOMPARE(move(rows, -250), 2); // and 50 left
        QCOMPARE(move(rows, -50), 1);
        QCOMPARE(move(rows, 100), -1);
    }

    // A slow move gives no whole pixel in an event, but still an angle:
    // 0.3 px came as an angle of 4 (2026-12-11).
    void theAngleOfFingersCountsForNothing() {
        WheelRows rows;
        for (int step = 0; step < 100; ++step) {
            QCOMPARE(rows.add(-4, 0, Qt::ScrollUpdate, 0), 0);
        }
    }

    void turningTheWheelBackStartsAfresh() {
        WheelRows rows;
        QCOMPARE(turn(rows, -90), 0);
        QCOMPARE(turn(rows, 60), 0);
        QCOMPARE(turn(rows, 60), -1);
    }

    void movingTheFingersBackStartsAfresh() {
        WheelRows rows;
        QCOMPARE(move(rows, -80), 0);
        QCOMPARE(move(rows, 50), 0);
        QCOMPARE(move(rows, 50), -1);
    }

    void liftingTheFingersStartsAfresh() {
        WheelRows rows;
        QCOMPARE(move(rows, -90), 0);
        QCOMPARE(lift(rows), 0);
        QCOMPARE(move(rows, -90), 0);
        QCOMPARE(move(rows, -10), 1);
    }

    // Qt on Wayland begins a gesture with no distance; another platform may
    // send some with it.
    void aNewGestureStartsAfresh() {
        WheelRows rows;
        QCOMPARE(move(rows, -90), 0);
        QCOMPARE(rows.add(-240, -20, Qt::ScrollBegin, 0), 0);
        QCOMPARE(move(rows, -80), 1);
    }

    void aPauseStartsAfresh() {
        WheelRows rows;
        QCOMPARE(move(rows, -90), 0);
        QCOMPARE(move(rows, -10, WheelRows::pauseMilliseconds + 1), 0);
        QCOMPARE(move(rows, -90), 1);
    }

    void aShortPauseKeepsWhatIsLeft() {
        WheelRows rows;
        QCOMPARE(turn(rows, -90), 0);
        QCOMPARE(turn(rows, -30, WheelRows::pauseMilliseconds), 1);
    }

    // After the fingers lift, some platforms carry the scroll on by
    // themselves. That moves nothing and leaves the count as it was.
    void coastingCountsForNothing() {
        WheelRows rows;
        QCOMPARE(move(rows, -90), 0);
        QCOMPARE(rows.add(-12000, -1000, Qt::ScrollMomentum, 0), 0);
        QCOMPARE(move(rows, -10), 1);
    }

    // Angle and pixels are different counts, so neither adds to the other.
    void changingBetweenWheelAndFingersStartsAfresh() {
        WheelRows rows;
        QCOMPARE(move(rows, -90), 0);
        QCOMPARE(turn(rows, -90), 0);
        QCOMPARE(move(rows, -90), 0);
        QCOMPARE(move(rows, -10), 1);
    }

    void nothingScrolledIsNoRow() {
        WheelRows rows;
        QCOMPARE(turn(rows, 0), 0);
        QCOMPARE(move(rows, 0), 0);
        QCOMPARE(lift(rows), 0);
    }
};

} // namespace

QTEST_APPLESS_MAIN(WheelRowsTest)
#include "tst_wheelrows.moc"

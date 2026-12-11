// SPDX-License-Identifier: Apache-2.0
#include "WheelRows.h"

#include <QTest>

namespace {

static_assert(WheelRows::rowPixels == 100, "the cases below are written for a row of 100 px");
static_assert(WheelRows::wobblePixels == 5, "the cases below are written for a wobble under 5 px");

// A wheel turned by `angle` at `now` milliseconds: a notch is 120, down is
// negative.
int turn(WheelRows& rows, int angle, qint64 now = 0) {
    return rows.add(angle, 0, Qt::NoScrollPhase, now);
}

// Two fingers moved `pixels` on a touchpad in one event at `now`
// milliseconds, as Qt on Wayland sends it: the angle is twelve times the
// pixels. Down is negative.
int move(WheelRows& rows, int pixels, qint64 now = 0) {
    return rows.add(pixels * 12, pixels, Qt::ScrollUpdate, now);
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
        WheelRows down;
        QCOMPARE(turn(down, -90), 0);
        QCOMPARE(turn(down, 60), 0);
        QCOMPARE(turn(down, 60), -1);
        WheelRows up;
        QCOMPARE(turn(up, 90), 0);
        QCOMPARE(turn(up, -60), 0);
        QCOMPARE(turn(up, -60), 1);
    }

    void movingTheFingersBackStartsAfresh() {
        WheelRows down;
        QCOMPARE(move(down, -80), 0);
        QCOMPARE(move(down, 50), 0);
        QCOMPARE(move(down, 50), -1);
        WheelRows up;
        QCOMPARE(move(up, 80), 0);
        QCOMPARE(move(up, -50), 0);
        QCOMPARE(move(up, -50), 1);
    }

    // Qt rounds a touchpad's moves to whole pixels and carries what it
    // rounded off to the next move, so in a slow swipe a tremble of the
    // fingers can come as a pixel back. The swipe still makes its row, less
    // that pixel.
    void aWobbleBackIsNotATurn() {
        WheelRows rows;
        QCOMPARE(move(rows, -60), 0);
        QCOMPARE(move(rows, 1), 0);
        QCOMPARE(move(rows, -41), 1);
    }

    // A row can end with nothing left over. A wobble back just after it is
    // still a wobble, and is taken off the next row.
    void aWobbleJustAfterARowIsNotATurn() {
        WheelRows rows;
        QCOMPARE(move(rows, -100), 1);
        QCOMPARE(move(rows, 1), 0);
        QCOMPARE(move(rows, -99), 0);
        QCOMPARE(move(rows, -1), 0); // 199 down in all: still one row
        QCOMPARE(move(rows, -1), 1);
    }

    // When a slow swipe, a pixel at a time, goes on after the wobble, the
    // count is a little the other way for a moment. That is not a turn
    // either: the second row needs 103 px, the wobble's 3 and a row.
    void aWobbleJustAfterARowIsTakenOffASlowSwipe() {
        WheelRows rows;
        QCOMPARE(move(rows, -100), 1);
        QCOMPARE(move(rows, 3), 0);
        for (int pixel = 0; pixel < 102; ++pixel) {
            QCOMPARE(move(rows, -1), 0);
        }
        QCOMPARE(move(rows, -1), 1);
    }

    // Fingers that come back slowly can tremble every few pixels, so no
    // 5 px back ever adds up. Once the count is 5 px the other way, past
    // where it began, here the start of the swipe, they have still turned
    // back: down again, a row is 100 px, the last tremble its first. A
    // trembling return that stays short of that comes off as wobbles.
    void aTremblingSlowTurnPastTheStartIsStillATurn() {
        WheelRows rows;
        QCOMPARE(move(rows, -50), 0);
        for (int tremble = 0; tremble < 20; ++tremble) {
            for (int pixel = 0; pixel < 4; ++pixel) {
                QCOMPARE(move(rows, 1), 0);
            }
            QCOMPARE(move(rows, -1), 0);
        }
        for (int pixel = 0; pixel < 98; ++pixel) {
            QCOMPARE(move(rows, -1), 0);
        }
        QCOMPARE(move(rows, -1), 1);
    }

    void fourPixelsBackKeepTheCountAndFiveStartItAfresh() {
        WheelRows kept;
        QCOMPARE(move(kept, -90), 0);
        QCOMPARE(move(kept, 4), 0);
        QCOMPARE(move(kept, -14), 1);
        WheelRows afresh;
        QCOMPARE(move(afresh, -90), 0);
        QCOMPARE(move(afresh, 5), 0);
        QCOMPARE(move(afresh, -15), 0);
        QCOMPARE(move(afresh, -85), 1);
    }

    // Wobbles taken off just after a row can leave the count a little the
    // other way. Less than 5 px that way keeps the way. 5 px or more is
    // fingers that came back slowly, and the way turns with them.
    void fourPixelsTheOtherWayKeepTheWayAndFiveTurnIt() {
        WheelRows kept;
        QCOMPARE(move(kept, -100), 1);
        QCOMPARE(move(kept, 4), 0);
        QCOMPARE(move(kept, -1), 0);
        QCOMPARE(move(kept, 2), 0);
        QCOMPARE(move(kept, -1), 0); // 4 px up from the row
        for (int pixel = 0; pixel < 103; ++pixel) {
            QCOMPARE(move(kept, -1), 0);
        }
        QCOMPARE(move(kept, -1), 1); // 100 px down from the row
        WheelRows turned;
        QCOMPARE(move(turned, -100), 1);
        QCOMPARE(move(turned, 4), 0);
        QCOMPARE(move(turned, -1), 0);
        QCOMPARE(move(turned, 3), 0);
        QCOMPARE(move(turned, -1), 0); // 5 px up from the row: a turn
        for (int pixel = 0; pixel < 99; ++pixel) {
            QCOMPARE(move(turned, -1), 0);
        }
        QCOMPARE(move(turned, -1), 1); // 100 px down from the turn
    }

    // A slow turn comes a pixel at a time, with moves of nothing between.
    // The pixels back still add up to a turn, and count toward the next row.
    void aSlowTurnAddsUpAPixelAtATime() {
        WheelRows rows;
        QCOMPARE(move(rows, -90), 0);
        for (int pixel = 0; pixel < WheelRows::wobblePixels; ++pixel) {
            QCOMPARE(move(rows, 1), 0);
            QCOMPARE(move(rows, 0), 0);
        }
        QCOMPARE(move(rows, 94), 0);
        QCOMPARE(move(rows, 1), -1);
    }

    void fingersTremblingInPlaceAddUpToNothing() {
        WheelRows rows;
        QCOMPARE(move(rows, -50), 0);
        for (int tremble = 0; tremble < 100; ++tremble) {
            QCOMPARE(move(rows, 1), 0);
            QCOMPARE(move(rows, -1), 0);
        }
        QCOMPARE(move(rows, -50), 1);
    }

    // A wheel does not tremble: even a small part of a notch back is a turn.
    void aWheelTurnedBackALittleHasTurned() {
        WheelRows rows;
        QCOMPARE(turn(rows, -90), 0);
        QCOMPARE(turn(rows, 4), 0);
        QCOMPARE(turn(rows, -34), 0);
    }

    void liftingTheFingersStartsAfresh() {
        WheelRows rows;
        QCOMPARE(move(rows, -90), 0);
        QCOMPARE(lift(rows), 0);
        QCOMPARE(move(rows, -90), 0);
        QCOMPARE(move(rows, -10), 1);
        // A wobble back just before the fingers lift is forgotten too.
        QCOMPARE(move(rows, -90), 0);
        QCOMPARE(move(rows, 3), 0);
        QCOMPARE(lift(rows), 0);
        QCOMPARE(move(rows, -97), 0);
        QCOMPARE(move(rows, -3), 1);
        // So is the way they went: after a lift, 3 px up are the way now,
        // not a wobble, and 100 px down from there make a row.
        QCOMPARE(lift(rows), 0);
        QCOMPARE(move(rows, 3), 0);
        QCOMPARE(move(rows, -100), 1);
    }

    // Qt on Wayland begins a gesture with no distance; another platform may
    // send some with it.
    void aNewGestureStartsAfresh() {
        WheelRows rows;
        QCOMPARE(move(rows, -90), 0);
        QCOMPARE(rows.add(-240, -20, Qt::ScrollBegin, 0), 0);
        QCOMPARE(move(rows, -80), 1);
        // The way the fingers went is forgotten too: 3 px up are the way
        // now, not a wobble, and 100 px down from there make a row.
        QCOMPARE(rows.add(0, 0, Qt::ScrollBegin, 0), 0);
        QCOMPARE(move(rows, 3), 0);
        QCOMPARE(move(rows, -100), 1);
    }

    void aPauseStartsAfresh() {
        constexpr qint64 later = WheelRows::pauseMilliseconds + 1;
        WheelRows rows;
        QCOMPARE(move(rows, -90, 0), 0);
        QCOMPARE(move(rows, -10, later), 0);
        QCOMPARE(move(rows, -90, later), 1);
        // A second pause starts afresh too.
        QCOMPARE(move(rows, -90, later), 0);
        QCOMPARE(move(rows, -10, 2 * later), 0);
        QCOMPARE(move(rows, -90, 2 * later), 1);
        // The way the fingers went is forgotten too.
        QCOMPARE(move(rows, 3, 3 * later), 0);
        QCOMPARE(move(rows, -100, 3 * later), 1);
    }

    void aShortPauseKeepsWhatIsLeft() {
        WheelRows rows;
        QCOMPARE(turn(rows, -90, 0), 0);
        QCOMPARE(turn(rows, -30, WheelRows::pauseMilliseconds), 1);
    }

    // The pause is the time since the event before, not since the first:
    // a slow swipe goes on adding up for longer than half a second.
    void shortPausesAddUpPastHalfASecond() {
        WheelRows wheel;
        QCOMPARE(turn(wheel, -30, 0), 0);
        QCOMPARE(turn(wheel, -30, 300), 0);
        QCOMPARE(turn(wheel, -30, 600), 0);
        QCOMPARE(turn(wheel, -30, 900), 1);
        WheelRows fingers;
        QCOMPARE(move(fingers, -25, 1000), 0);
        QCOMPARE(move(fingers, -25, 1400), 0);
        QCOMPARE(move(fingers, -25, 1800), 0);
        QCOMPARE(move(fingers, -25, 2200), 1);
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
        // So is the way: the wheel's way down does not make 3 px of the
        // fingers up a wobble.
        QCOMPARE(turn(rows, -WheelRows::notch), 1);
        QCOMPARE(move(rows, 3), 0);
        QCOMPARE(move(rows, -100), 1);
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

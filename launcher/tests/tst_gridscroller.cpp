// SPDX-License-Identifier: Apache-2.0
#include "GridScroller.h"

#include <QSignalSpy>
#include <QTest>

namespace {

// Three columns, two rows showing, fourteen tiles: five rows.
GridScroller* manyTiles(QObject* parent) {
    auto* scroller = new GridScroller(parent);
    scroller->setColumns(3);
    scroller->setVisibleRows(2);
    scroller->setCount(14);
    return scroller;
}

// What Main.qml does with a wheel event: the focus goes where the scroller
// says.
void wheel(GridScroller* scroller, int angleDeltaY, int pixelDeltaY, Qt::ScrollPhase phase) {
    scroller->setCurrentIndex(scroller->indexAfterWheel(angleDeltaY, pixelDeltaY, phase));
}

// A mouse wheel turned by `angle`: a notch is 120, down is negative.
void turnWheel(GridScroller* scroller, int angle) {
    wheel(scroller, angle, 0, Qt::NoScrollPhase);
}

// Two fingers moved `pixels` on a touchpad in one event, as Qt on Wayland
// sends it: the angle is twelve times the pixels. Down is negative.
void moveFingers(GridScroller* scroller, int pixels) {
    wheel(scroller, pixels * 12, pixels, Qt::ScrollUpdate);
}

void liftFingers(GridScroller* scroller) {
    wheel(scroller, 0, 0, Qt::ScrollEnd);
}

class GridScrollerTest : public QObject {
    Q_OBJECT

private slots:
    void sixTilesNeverScroll() {
        GridScroller scroller(this);
        scroller.setCount(6);
        QCOMPARE(scroller.rows(), 2);
        QVERIFY(!scroller.scrolls());
        scroller.setCurrentIndex(5);
        QCOMPARE(scroller.firstRow(), 0);
        QCOMPARE(scroller.indexAfterWheel(-120, 0, Qt::NoScrollPhase), 5);
    }

    void countsRows() {
        GridScroller* scroller = manyTiles(this);
        QCOMPARE(scroller->rows(), 5);
        QVERIFY(scroller->scrolls());
        scroller->setCount(0);
        QCOMPARE(scroller->rows(), 0);
        QCOMPARE(scroller->firstRow(), 0);
    }

    void windowFollowsTheFocusDownOneRowAtATime() {
        GridScroller* scroller = manyTiles(this);
        const QSignalSpy moves(scroller, &GridScroller::firstRowChanged);
        scroller->setCurrentIndex(3); // row 1, still in the window
        QCOMPARE(scroller->firstRow(), 0);
        scroller->setCurrentIndex(6); // row 2: the window slides one row
        QCOMPARE(scroller->firstRow(), 1);
        scroller->setCurrentIndex(13); // row 4, the last
        QCOMPARE(scroller->firstRow(), 3);
        QCOMPARE(moves.count(), 2);
    }

    void windowFollowsTheFocusUpOnlyWhenItLeaves() {
        GridScroller* scroller = manyTiles(this);
        scroller->setCurrentIndex(13);
        QCOMPARE(scroller->firstRow(), 3);
        scroller->setCurrentIndex(9); // row 3, the window's top row: stays
        QCOMPARE(scroller->firstRow(), 3);
        scroller->setCurrentIndex(6); // row 2: slides up one
        QCOMPARE(scroller->firstRow(), 2);
        scroller->setCurrentIndex(0);
        QCOMPARE(scroller->firstRow(), 0);
    }

    void wrappingToTheTopBringsTheWindowBack() {
        GridScroller* scroller = manyTiles(this);
        scroller->setCurrentIndex(12);
        QCOMPARE(scroller->firstRow(), 3);
        scroller->setCurrentIndex(0);
        QCOMPARE(scroller->firstRow(), 0);
    }

    void wheelMovesOneRowAndStopsAtTheEnds() {
        GridScroller* scroller = manyTiles(this);
        QCOMPARE(scroller->indexAfterWheel(-120, 0, Qt::NoScrollPhase), 3);
        // From the last full row's end into the short last row.
        scroller->setCurrentIndex(11);
        QCOMPARE(scroller->indexAfterWheel(-120, 0, Qt::NoScrollPhase), 13);
        scroller->setCurrentIndex(13);
        QCOMPARE(scroller->indexAfterWheel(-120, 0, Qt::NoScrollPhase), 13);
        QCOMPARE(scroller->indexAfterWheel(120, 0, Qt::NoScrollPhase), 10);
        scroller->setCurrentIndex(1);
        QCOMPARE(scroller->indexAfterWheel(120, 0, Qt::NoScrollPhase), 1);
        QCOMPARE(scroller->indexAfterWheel(0, 0, Qt::NoScrollPhase), 1);
    }

    // A high-resolution wheel sends parts of a notch.
    void aHighResolutionWheelMovesARowForEachWholeNotch() {
        GridScroller* scroller = manyTiles(this);
        turnWheel(scroller, -30);
        turnWheel(scroller, -30);
        turnWheel(scroller, -30);
        QCOMPARE(scroller->currentIndex(), 0);
        turnWheel(scroller, -30);
        QCOMPARE(scroller->currentIndex(), 3);
    }

    void twoNotchesAtOnceMoveTwoRows() {
        GridScroller* scroller = manyTiles(this);
        turnWheel(scroller, -240);
        QCOMPARE(scroller->currentIndex(), 6);
        QCOMPARE(scroller->firstRow(), 1);
    }

    // A touchpad sends dozens of events for one swipe. The focus moves by
    // the distance the fingers went, not by the number of events.
    void twoFingersMoveARowForEachRowOfDistance() {
        GridScroller* scroller = manyTiles(this);
        for (int step = 0; step < 9; ++step) {
            moveFingers(scroller, -10);
        }
        QCOMPARE(scroller->currentIndex(), 0);
        moveFingers(scroller, -10);
        QCOMPARE(scroller->currentIndex(), 3);
        QCOMPARE(scroller->firstRow(), 0);
        for (int step = 0; step < 10; ++step) {
            moveFingers(scroller, -10);
        }
        QCOMPARE(scroller->currentIndex(), 6);
        QCOMPARE(scroller->firstRow(), 1);
        moveFingers(scroller, -50);
        liftFingers(scroller);
        QCOMPARE(scroller->currentIndex(), 6);
    }

    void aLongSwipeStopsAtTheLastRowAndTheFirst() {
        GridScroller* scroller = manyTiles(this);
        scroller->setCurrentIndex(2);
        for (int step = 0; step < 40; ++step) {
            moveFingers(scroller, -25);
        }
        QCOMPARE(scroller->currentIndex(), 13);
        QCOMPARE(scroller->firstRow(), 3);
        for (int step = 0; step < 40; ++step) {
            moveFingers(scroller, 25);
        }
        QCOMPARE(scroller->currentIndex(), 1);
        QCOMPARE(scroller->firstRow(), 0);
    }

    void turningBackStartsAfresh() {
        GridScroller* scroller = manyTiles(this);
        scroller->setCurrentIndex(6);
        moveFingers(scroller, -80);
        moveFingers(scroller, 50);
        QCOMPARE(scroller->currentIndex(), 6);
        moveFingers(scroller, 50);
        QCOMPARE(scroller->currentIndex(), 3);
    }

    // A tremble of the fingers can come as a pixel back in the middle of a
    // swipe. It is not a turn, and the swipe still moves a row.
    void aWobbleInASwipeStillMovesARow() {
        GridScroller* scroller = manyTiles(this);
        moveFingers(scroller, -60);
        moveFingers(scroller, 1);
        moveFingers(scroller, -41);
        QCOMPARE(scroller->currentIndex(), 3);
    }

    void liftingTheFingersStartsAfresh() {
        GridScroller* scroller = manyTiles(this);
        moveFingers(scroller, -60);
        liftFingers(scroller);
        moveFingers(scroller, -60);
        QCOMPARE(scroller->currentIndex(), 0);
        moveFingers(scroller, -40);
        QCOMPARE(scroller->currentIndex(), 3);
    }

    // More than half a second between two moves starts the count afresh,
    // each time. This case waits on the scroller's own clock.
    void aPauseStartsAfreshEachTime() {
        GridScroller* scroller = manyTiles(this);
        moveFingers(scroller, -90);
        QTest::qWait(WheelRows::pauseMilliseconds + 100);
        moveFingers(scroller, -90);
        QTest::qWait(WheelRows::pauseMilliseconds + 100);
        moveFingers(scroller, -10);
        QCOMPARE(scroller->currentIndex(), 0);
        // With no pause, the moves add up again.
        moveFingers(scroller, -90);
        QCOMPARE(scroller->currentIndex(), 3);
    }

    // Some platforms carry a flick on after the fingers lift. Only what the
    // fingers did moves the focus.
    void coastingAfterTheFingersLiftMovesNothing() {
        GridScroller* scroller = manyTiles(this);
        liftFingers(scroller);
        wheel(scroller, -12000, -1000, Qt::ScrollMomentum);
        QCOMPARE(scroller->currentIndex(), 0);
        QCOMPARE(scroller->firstRow(), 0);
    }

    void fewerVisibleRowsSlideSooner() {
        GridScroller* scroller = manyTiles(this);
        scroller->setVisibleRows(1);
        scroller->setCurrentIndex(4);
        QCOMPARE(scroller->firstRow(), 1);
        scroller->setVisibleRows(5);
        QCOMPARE(scroller->firstRow(), 0);
        QVERIFY(!scroller->scrolls());
    }

    void shrinkingTheCountKeepsTheWindowInRange() {
        GridScroller* scroller = manyTiles(this);
        scroller->setCurrentIndex(13);
        QCOMPARE(scroller->firstRow(), 3);
        scroller->setCount(6);
        QCOMPARE(scroller->firstRow(), 0);
    }
};

} // namespace

QTEST_GUILESS_MAIN(GridScrollerTest)
#include "tst_gridscroller.moc"

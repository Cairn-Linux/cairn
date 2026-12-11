// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <Qt>
#include <QtGlobal>

// Adds up scrolling into whole rows of the tile grid (ADR-0015). A mouse
// wheel turns a notch at a time, and each notch is a row; a high-resolution
// wheel sends parts of a notch, which add up. Two fingers on a touchpad send
// many small moves in pixels, and a row is a set distance. What is left below
// a row counts toward the next one, until the scrolling turns back, the
// fingers lift or it pauses. A wobble of the fingers is not a turn.
class WheelRows {
public:
    // One notch of an ordinary wheel, in Qt's eighths of a degree.
    static constexpr int notch = 120;
    // How far two fingers move on a touchpad for one row. By libinput's own
    // figures about ten of these are a millimetre of finger movement, so a
    // row is about a centimetre, and one short swipe moves the focus.
    static constexpr int rowPixels = 100;
    // A longer pause between two events starts the count again.
    static constexpr qint64 pauseMilliseconds = 500;
    // Fingers that move back less than this, about half a millimetre, have
    // wobbled, not turned back.
    static constexpr int wobblePixels = 5;

    // The whole rows one wheel event completes, from what WheelHandler
    // gives: positive is down, negative up, 0 while a row is not complete.
    // `now` is when the event came, in milliseconds, on a clock that only
    // goes forward.
    int add(int angleDeltaY, int pixelDeltaY, Qt::ScrollPhase phase, qint64 now);

private:
    // Scrolled toward the next row: in angle after a wheel, in pixels after
    // fingers. Positive is up. Wobbles taken off can leave it a little the
    // other way for a moment.
    int m_left = 0;
    // How far the fingers have moved back, in pixels, while still short of
    // a turn.
    int m_back = 0;
    // Which way the scrolling goes, by its sign; 0 before it starts. It
    // outlasts a row that leaves nothing over, so a wobble just after that
    // row is still a wobble.
    int m_way = 0;
    bool m_fingers = false;
    // When the event before came. Before the first event nothing is left
    // over, so whether it counts as after a pause makes no difference.
    qint64 m_lastAt = 0;
};

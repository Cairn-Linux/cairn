// SPDX-License-Identifier: Apache-2.0
#include "WheelRows.h"

#include <cstdlib>

int WheelRows::add(int angleDeltaY, int pixelDeltaY, Qt::ScrollPhase phase, qint64 now) {
    const bool paused = now - m_lastAt > pauseMilliseconds;
    m_lastAt = now;
    // The fingers have left the touchpad and the platform carries the scroll
    // on by itself. Only what the fingers did counts, so a flick stops where
    // the fingers stopped.
    if (phase == Qt::ScrollMomentum) {
        return 0;
    }
    // A touchpad's events have a phase, from the first move until the
    // fingers lift; a wheel's have none. Qt on Wayland gives a touchpad's
    // angle as twelve times its pixels, so for fingers only the pixels count.
    const bool fingers = phase != Qt::NoScrollPhase;
    if (fingers != m_fingers || phase == Qt::ScrollBegin || phase == Qt::ScrollEnd || paused) {
        m_left = 0;
        m_back = 0;
        m_way = 0;
    }
    m_fingers = fingers;
    const int delta = fingers ? pixelDeltaY : angleDeltaY;
    if ((delta > 0 && m_way < 0) || (delta < 0 && m_way > 0)) {
        // Against the scrolling so far. A wheel turned the other way has
        // turned back. Qt rounds a touchpad's moves to whole pixels, so a
        // tremble of the fingers can come as a pixel back; for fingers a move
        // back is a turn only once it adds up to a few pixels.
        m_back += delta;
        if (!fingers || std::abs(m_back) >= wobblePixels) {
            m_left = m_back;
            m_back = 0;
            m_way = m_left;
        }
    } else if (delta != 0) {
        // The scrolling goes on. A wobble back before it is taken off, so
        // fingers trembling in place add up to nothing.
        m_left += m_back + delta;
        m_back = 0;
        // Wobbles taken off can leave the count a little the other way,
        // which is not a turn. More than a wobble that way is fingers that
        // came back slowly, trembling as they went.
        if (m_way == 0 || std::abs(m_left) >= wobblePixels) {
            m_way = m_left;
        }
    }
    const int perRow = fingers ? rowPixels : notch;
    const int rows = m_left / perRow;
    m_left -= rows * perRow;
    // A positive delta scrolls up, as the top of a wheel turning away does.
    return -rows;
}

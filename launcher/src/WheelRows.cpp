// SPDX-License-Identifier: Apache-2.0
#include "WheelRows.h"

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
    const int delta = fingers ? pixelDeltaY : angleDeltaY;
    const bool turnedBack = (delta > 0 && m_left < 0) || (delta < 0 && m_left > 0);
    const bool startAgain = fingers != m_fingers || phase == Qt::ScrollBegin ||
                            phase == Qt::ScrollEnd || turnedBack || paused;
    if (startAgain) {
        m_left = 0;
    }
    m_fingers = fingers;
    m_left += delta;
    const int perRow = fingers ? rowPixels : notch;
    const int rows = m_left / perRow;
    m_left -= rows * perRow;
    // A positive delta scrolls up, as the top of a wheel turning away does.
    return -rows;
}

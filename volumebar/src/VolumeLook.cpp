// SPDX-License-Identifier: Apache-2.0
#include "VolumeLook.h"

#include "VolumeReading.h"

#include <algorithm>

namespace {

// #171's "about two seconds", gone before the child looks back at the game.
// The words take a beginning reader longer than that; whether they need
// longer is for child test 2 to show (ADR-0064).
constexpr int defaultShowMilliseconds = 2000;

} // namespace

VolumeLook::VolumeLook(QObject* parent) : QObject(parent), m_timer(this) {
    m_timer.setSingleShot(true);
    m_timer.setInterval(defaultShowMilliseconds);
    connect(&m_timer, &QTimer::timeout, this, &VolumeLook::hide);
}

bool VolumeLook::shown() const {
    return m_shown;
}

bool VolumeLook::known() const {
    return m_known;
}

int VolumeLook::level() const {
    return m_level;
}

bool VolumeLook::muted() const {
    return m_muted;
}

bool VolumeLook::silent() const {
    return m_muted || m_level == 0 || !m_known;
}

int VolumeLook::showMilliseconds() const {
    return m_timer.interval();
}

void VolumeLook::setShowMilliseconds(int milliseconds) {
    if (milliseconds == m_timer.interval()) {
        return;
    }
    m_timer.setInterval(milliseconds);
    emit showMillisecondsChanged();
}

void VolumeLook::show(const QByteArray& answer) {
    const std::optional<VolumeReading> reading = VolumeReading::fromWpctl(answer);
    // A speaker set past 100% shows a full bar. An answer that cannot be
    // read, from a PipeWire that is down or has no speaker yet, shows that
    // the sound is not working, with no level.
    m_known = reading.has_value();
    m_level = reading ? std::clamp(reading->percent, 0, 100) : 0;
    m_muted = reading && reading->muted;
    m_shown = true;
    m_timer.start();
    emit lookChanged();
}

void VolumeLook::hide() {
    m_shown = false;
    emit lookChanged();
}

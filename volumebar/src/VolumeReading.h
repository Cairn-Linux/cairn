// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <QByteArrayView>

#include <optional>

// One answer of wpctl's get-volume, as session/bin/cairn-volume writes it
// for the bar after each volume key (ADR-0064): "Volume: 0.65", or
// "Volume: 0.65 [MUTED]" for a muted speaker. The helper asks in the C
// locale, so the number always has a point and two decimals.
struct VolumeReading {
    // The level in percent. wpctl can set a speaker past 1.00, so this can
    // pass 100; what to show for that is VolumeLook's to decide.
    int percent = 0;
    bool muted = false;

    // Nothing for any other line: an empty one, from a wpctl that failed or
    // had no speaker to ask yet, one of wpctl's errors, or anything else.
    static std::optional<VolumeReading> fromWpctl(QByteArrayView line);
};

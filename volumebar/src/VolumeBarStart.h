// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "VolumeKeyWatch.h"
#include "VolumeLook.h"

#include <QString>

#include <chrono>

// What the volume bar does before its window (ADR-0064): it starts to hear
// the volume keys and shows each press. main.cpp runs it, and so does a
// test, so the line that joins the two is tested.
namespace VolumeBarStart {

// Starts `watch` on the helper's file at `path`, and shows each press it
// hears on `look`. A watch that is not Listening hears nothing, so a bar
// that finds another one running, or cannot watch the file, shows nothing,
// and main ends.
VolumeKeyWatch::Start listen(VolumeKeyWatch& watch, VolumeLook& look, const QString& path,
                             std::chrono::milliseconds patience = std::chrono::seconds(1));

} // namespace VolumeBarStart

// SPDX-License-Identifier: Apache-2.0
#include "VolumeBarStart.h"

#include <QObject>

// connect takes the look as const, though show changes it.
// NOLINTNEXTLINE(misc-const-correctness)
VolumeKeyWatch::Start VolumeBarStart::listen(VolumeKeyWatch& watch, VolumeLook& look,
                                             const QString& path,
                                             std::chrono::milliseconds patience) {
    QObject::connect(&watch, &VolumeKeyWatch::heard, &look, &VolumeLook::show);
    return watch.start(path, patience);
}

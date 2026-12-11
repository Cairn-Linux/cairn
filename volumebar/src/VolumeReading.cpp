// SPDX-License-Identifier: Apache-2.0
#include "VolumeReading.h"

#include <QRegularExpression>
#include <QString>

#include <cmath>

std::optional<VolumeReading> VolumeReading::fromWpctl(QByteArrayView line) {
    // wpctl writes "Volume: %.2f", then " [MUTED]" when the speaker is muted.
    // Three digits before the point are far more than any speaker is set
    // to, and keep the number well inside an int.
    static const QRegularExpression answer(QRegularExpression::anchoredPattern(
        QStringLiteral(R"(Volume: (\d{1,3}\.\d\d)( \[MUTED\])?)")));
    const QRegularExpressionMatch match = answer.match(QString::fromLatin1(line));
    if (!match.hasMatch()) {
        return std::nullopt;
    }
    VolumeReading reading;
    reading.percent = static_cast<int>(std::lround(match.captured(1).toDouble() * 100));
    reading.muted = match.hasCaptured(2);
    return reading;
}

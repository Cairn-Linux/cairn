// SPDX-License-Identifier: Apache-2.0
#include "SteamRefusal.h"

std::optional<int> SteamRefusal::numberIn(const QByteArray& line) {
    const QByteArray before = " : LaunchApp failed with AppError_";
    const qsizetype at = line.indexOf(before);
    if (at < 0) {
        return std::nullopt;
    }
    const QByteArray after = line.mid(at + before.size());
    bool number = false;
    const int refusal = after.left(after.indexOf(' ')).toInt(&number);
    return number && refusal > 0 ? std::optional<int>(refusal) : std::nullopt;
}

// Steam's own words for the numbers, in its English texts, are "not enough
// free disk space", "not installed", "shared library locked" and "parental
// control blocked".
QString SteamRefusal::sentence(int number) {
    switch (number) {
    case 12:
        return QStringLiteral("There is not enough free disk space for it.");
    case 18:
        return QStringLiteral("It is not installed in this child's Steam.");
    case 33:
        return QStringLiteral("Someone else in the family is playing it.");
    case 45:
        return QStringLiteral("Steam's parental controls block it.");
    default:
        return {};
    }
}

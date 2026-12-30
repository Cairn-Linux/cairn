// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <QByteArray>
#include <QString>

#include <optional>

// Why Steam refused to start a game, from the number its launch log gives:
// `LaunchApp failed with AppError_33 with ""` (ADR-0036).
//
// Only the number is kept. The text after it can be the path of the game's
// program, with the child's login in it.
class SteamRefusal {
public:
    // The number in one line of the log, or nothing when it has none.
    static std::optional<int> numberIn(const QByteArray& line);
    // The journal's sentence for the number, or empty for one it has no
    // words for. It follows a sentence that names the game, its "it".
    static QString sentence(int number);
};

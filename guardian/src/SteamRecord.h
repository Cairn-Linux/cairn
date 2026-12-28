// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <QString>

#include <cstdint>
#include <optional>

// One Steam launch in a child's kiosk, as the child's launcher wrote it down
// (ADR-0065, launcher/src/SteamLaunchRecord.h).
struct SteamRecord {
    enum class Kind : std::uint8_t {
        Opened,     // the game's window stayed on the screen
        Closed,     // a window came and went before the game was open
        NotStarted, // nothing came on the screen
    };

    // Why nothing came, as far as Steam said.
    enum class Reason : std::uint8_t {
        SignIn,          // Steam turned the child's saved sign-in down
        NoInternet,      // Steam could not reach its servers
        CloudNotChecked, // from here to Question, Steam asks something
        CloudConflict,
        CloudPending,
        Licence,
        LaunchOption,
        Notice,
        OtherSession,
        InstallScript,
        Question,     // one the launcher has no word for
        Refused,      // Steam would not start it; `error` has its number
        Stalled,      // Steam stopped part-way
        StillWorking, // Steam was still at it when the launcher stopped waiting
        NoReason,     // Steam said nothing
    };

    // When journald took it, in microseconds since 1970.
    qint64 time = 0;
    QString appId;
    Kind kind = Kind::Opened;
    Reason reason = Reason::NoReason;
    std::optional<int> error;
};

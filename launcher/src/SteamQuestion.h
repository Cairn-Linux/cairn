// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <QByteArray>
#include <QString>

#include <cstdint>
#include <optional>

// Which question Steam asks about a game it was told to start (ADR-0036).
//
// Steam's launch log names the step it stopped at, and sometimes a detail:
// `waiting for user response to SynchronizingCloud "syncfailed"`. The kiosk
// hides the window that asks, so the journal says what the question is. The
// names are the ones Steam's own client handles (its December 2026 build);
// one this class does not know is Other, and the journal then says only that
// Steam is waiting.
class SteamQuestion {
public:
    enum class Kind : std::uint8_t {
        // Steam could not check the game's Steam Cloud saves (#211).
        CloudNotChecked,
        // The saves on this computer and in Steam Cloud differ.
        CloudConflict,
        // The save from the last time the game was played, which can be on
        // another computer, is not in Steam Cloud yet.
        CloudPending,
        // The game's licence is to be accepted.
        Licence,
        // The game can start in more than one way, such as the game itself
        // or its editor.
        LaunchOption,
        // A notice before the game, such as that it needs a game controller.
        Notice,
        // The same Steam account is playing on another computer.
        OtherSession,
        // A step that sets the game up failed.
        InstallScriptFailed,
        // Steam is preparing the game's shaders and offers to skip that. It
        // goes on by itself when they are ready, so this one is work.
        Shaders,
        // Any other question.
        Other,
    };

    // The question one line of the log says Steam asks, or nothing when it
    // says none.
    static std::optional<Kind> askedIn(const QByteArray& line);
    // Steam goes on by itself, with no answer.
    static bool endsByItself(Kind kind);
    // The journal's sentence for what Steam asks, or empty for a question it
    // has no words for. It follows a sentence about Steam, its "It".
    static QString sentence(Kind kind);
};

// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "SteamJournalNote.h"

#include <QString>

// One line in the journal for each Steam game a tile started: whether it
// opened, and if not, what Steam said (ADR-0065). SteamJournalNote's sentence
// is for a person reading the journal; this one is for Family's Notices page,
// so it holds only words from a fixed list and Steam's own numbers:
//
//   opened 294530
//   closed 294530
//   not-started 294530 licence
//   not-started 294530 refused 33
//
// It holds no title, no login and none of Steam's own text. Every line there
// can be is in tests/fixtures/steam-launch-records.txt, which Family's reader
// is tested against too.
//
// The lines go through `logger`, under a name of their own. The launcher's
// other lines go to the journal by its standard error, where what an app
// prints lands under the launcher's name as well.
class SteamLaunchRecord {
public:
    // The name the lines are under in the journal.
    static QString tag();
    // The game's window stayed on the screen.
    static QString opened(const QString& appId);
    // A window came and went before the game was open: someone may have
    // closed it, or it stopped by itself.
    static QString closed(const QString& appId);
    // Nothing came on the screen. The reason is the one SteamJournalNote
    // gives, by the same rules.
    static QString notStarted(const QString& appId, const SteamJournalNote::Said& said);

    // Runs `program`, which is logger, with one line, and does not wait.
    static void write(const QString& program, const QString& line);
};

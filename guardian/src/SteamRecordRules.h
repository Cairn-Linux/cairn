// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "SteamRecord.h"

#include <QJsonObject>
#include <QString>

#include <optional>

// Reads one entry of `journalctl -o json` into a Steam launch's record
// (ADR-0065). A trust boundary: the launcher runs as the child, so the child
// can write any line it can. What they cannot choose is _UID, which journald
// takes from the kernel. So a line counts only for the account that wrote it,
// and it can say only what is on a fixed list, about a game by its number.
// Nothing in a line is ever shown: Family has its own words for each reason,
// and takes the game's title from the child's list, which root writes.
//
// So the most a child can do is to make, change or clear notices about their
// own games.
class SteamRecordRules {
public:
    // The name the launcher's lines are under in the journal.
    static QString tag();
    // The record in an entry written by the account `uid`, or nothing for
    // any other entry, and for a line not exactly as the launcher writes it.
    static std::optional<SteamRecord> recordFrom(const QJsonObject& entry, unsigned int uid);
};

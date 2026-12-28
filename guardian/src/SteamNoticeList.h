// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "SteamRecord.h"

#include <QHash>
#include <QString>

#include <vector>

// A game that did not start, and still has not.
struct SteamNotice {
    // From the child's own list of games, which root writes.
    QString title;
    SteamRecord record;
};

// One child's Steam launches, down to the games a grown-up may want to know
// about (ADR-0065): the last word on each game counts, so a game that has
// started since is not on it, nor is one that is not on the child's list.
class SteamNoticeList {
public:
    struct Notices {
        // Newest first, at most the number take() was given.
        std::vector<SteamNotice> shown;
        // How many more games there were beyond those.
        int notShown = 0;
    };

    // The child's games: each title by its app id.
    explicit SteamNoticeList(QHash<QString, QString> titles);

    // The next record, in the order the journal has them.
    void add(const SteamRecord& record);

    Notices take(int most) const;

private:
    QHash<QString, QString> m_titles;
    // The last record of each game, in the order they came.
    std::vector<SteamRecord> m_last;
};

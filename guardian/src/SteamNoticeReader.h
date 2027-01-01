// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "Account.h"
#include "SteamNoticeList.h"

#include <QByteArray>
#include <QObject>
#include <QString>
#include <QStringList>

#include <cstddef>
#include <cstdint>
#include <functional>
#include <vector>

class JournalRun;

// Reads the last days of each child's Steam launches from the journal, as
// the Guardian, without root (ADR-0065). It is apart from TryReader so that
// nothing a child writes here can spoil or push out a notice about a wrong
// password. One run of journalctl for each child, one after another, for
// that child's lines alone and the newest of them only, so one child's flood
// cannot hide another's games either.
class SteamNoticeReader : public QObject {
    Q_OBJECT

public:
    enum class State : std::uint8_t {
        Reading,
        Ready,
        Unreadable, // this account cannot read the system's journal
        Failed,     // there is no journal
    };

    struct ChildNotices {
        Account child;
        SteamNoticeList::Notices notices;
        // The child's lines, or their list of games, could not be read, so
        // an empty list says nothing.
        bool unread = false;
    };

    struct Setup {
        QString journalctl = QStringLiteral("/usr/bin/journalctl");
        // As TryReader's.
        QStringList journalFolders{
            QStringLiteral("/var/log/journal"),
            QStringLiteral("/run/log/journal"),
        };
        QString machineId = QStringLiteral("/etc/machine-id");
        // Each child's own list of games, <login>.json.
        QString gamesFolder = QStringLiteral("/var/lib/cairn/games");
        std::function<std::vector<Account>()> accounts = listAccounts;
        int days = 30;
        // How many of a child's records are read, and how many of their
        // games are shown.
        int mostRecords = 200;
        int mostShown = 3;
    };

    explicit SteamNoticeReader(Setup setup, QObject* parent = nullptr);

    // Starts a read; nothing while one runs. finished() follows, always
    // after read() returns.
    void read();
    State state() const;
    // Each child, in the order their accounts were made.
    const std::vector<ChildNotices>& family() const;
    // The journal has at least one record of a child's Steam game.
    bool recorded() const;

    // What journalctl is asked for one child, for the tests.
    QStringList arguments(unsigned int uid) const;

signals:
    void finished();

private:
    void readNextChild();
    void take(const QByteArray& line);
    void childDone(bool succeeded);
    void finishSoon(State state);

    Setup m_setup;
    std::vector<ChildNotices> m_family;
    std::vector<unsigned int> m_unreadUsers;
    // The child being read, and what their lines came to so far.
    std::size_t m_next = 0;
    SteamNoticeList m_list{{}};
    JournalRun* m_run = nullptr;
    bool m_recorded = false;
    State m_state = State::Ready;
};

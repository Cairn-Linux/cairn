// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <QString>
#include <QStringList>

#include <cstdint>
#include <vector>

class QDir;

// Whether this account may read the journal, looked at before journalctl is
// run (ADR-0054). journalctl run by an account outside the wheel group
// succeeds with only that account's own entries, and it skips a file it may
// not open without a word, so an empty answer alone would read as "nothing
// happened" and be wrong.
class JournalFolder {
public:
    enum class Readable : std::uint8_t { Yes, No, Missing };

    // `folders` is where journald keeps the system's journal, persistent
    // then volatile, each with a folder named by the id in `machineId`.
    JournalFolder(QStringList folders, QString machineId);

    // Whether the system's journal can be read. Looks each time, and at the
    // users' own files too when it can.
    Readable look();
    // The accounts, by uid, with a file of their own, current or archived
    // (user-1000@...journal), that could not be read at the last look().
    const std::vector<unsigned int>& unreadUsers() const;

private:
    void lookAtUserFiles(const QDir& machine);

    QStringList m_folders;
    QString m_machineId;
    std::vector<unsigned int> m_unreadUsers;
};

// SPDX-License-Identifier: Apache-2.0
#include "JournalFolder.h"

#include <QDebug>
#include <QDir>
#include <QFile>
#include <QRegularExpression>

#include <utility>

JournalFolder::JournalFolder(QStringList folders, QString machineId)
    : m_folders(std::move(folders)), m_machineId(std::move(machineId)) {}

const std::vector<unsigned int>& JournalFolder::unreadUsers() const {
    return m_unreadUsers;
}

JournalFolder::Readable JournalFolder::look() {
    static const QRegularExpression machineId(QStringLiteral("^[0-9a-f]{32}$"));
    m_unreadUsers.clear();
    QFile idFile(m_machineId);
    if (!idFile.open(QIODevice::ReadOnly)) {
        return Readable::Missing;
    }
    const QString id = QString::fromLatin1(idFile.read(64)).trimmed();
    if (!machineId.match(id).hasMatch()) {
        return Readable::Missing;
    }
    Readable found = Readable::Missing;
    for (const QString& folder : m_folders) {
        const QDir machine(QDir(folder).filePath(id));
        QFile journal(machine.filePath(QStringLiteral("system.journal")));
        if (journal.open(QIODevice::ReadOnly)) {
            lookAtUserFiles(machine);
            return Readable::Yes;
        }
        if (journal.exists()) {
            found = Readable::No;
        }
    }
    return found;
}

// systemd gives wheel read access to every user's file through the folder's
// default ACL.
void JournalFolder::lookAtUserFiles(const QDir& machine) {
    static const QRegularExpression userFile(QStringLiteral("^user-([0-9]{1,9})[@.]"));
    const QStringList files =
        machine.entryList({QStringLiteral("user-*.journal")}, QDir::Files | QDir::System);
    for (const QString& name : files) {
        QFile file(machine.filePath(name));
        if (file.open(QIODevice::ReadOnly)) {
            continue;
        }
        qWarning("cairn-guardian: cannot read %s; what only it holds is not shown.",
                 qUtf8Printable(name));
        const QRegularExpressionMatch match = userFile.match(name);
        if (match.hasMatch()) {
            m_unreadUsers.push_back(match.captured(1).toUInt());
        }
    }
}

// SPDX-License-Identifier: Apache-2.0
#include "ProgramsOf.h"

#include <QDir>
#include <QFile>

#include <optional>

namespace {

// More than any status file holds; a longer one is not read to its end.
constexpr qint64 largestStatus = 65536;

// The real user of one program: the first number on the "Uid:" line.
// Nothing for a program that ended while it was being read.
std::optional<unsigned int> realUser(const QString& statusFile) {
    QFile file(statusFile);
    if (!file.open(QIODevice::ReadOnly)) {
        return std::nullopt;
    }
    const QList<QByteArray> lines = file.read(largestStatus).split('\n');
    for (const QByteArray& line : lines) {
        if (!line.startsWith("Uid:")) {
            continue;
        }
        const QList<QByteArray> numbers = line.mid(4).simplified().split(' ');
        bool isNumber = false;
        const unsigned int uid = numbers.value(0).toUInt(&isNumber);
        return isNumber ? std::optional(uid) : std::nullopt;
    }
    return std::nullopt;
}

} // namespace

bool ProgramsOf::anyRunning(unsigned int uid, const QString& proc) {
    const QDir folder(proc);
    const QStringList entries = folder.entryList(QDir::Dirs | QDir::NoDotAndDotDot);
    for (const QString& entry : entries) {
        bool isNumber = false;
        entry.toUInt(&isNumber);
        if (!isNumber) {
            continue;
        }
        if (realUser(folder.filePath(entry + QStringLiteral("/status"))) == std::optional(uid)) {
            return true;
        }
    }
    return false;
}

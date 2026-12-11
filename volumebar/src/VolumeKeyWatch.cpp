// SPDX-License-Identifier: Apache-2.0
#include "VolumeKeyWatch.h"

#include <QDir>
#include <QElapsedTimer>
#include <QFileInfo>
#include <QStandardPaths>
#include <QThread>

#include <cerrno>
#include <sys/file.h>

namespace {

// How often a lock a helper holds for a moment is tried again.
constexpr int lockRetryMilliseconds = 50;
// wpctl's answer is one short line. Anything longer is not the helper's.
constexpr qint64 longestAnswer = 256;

} // namespace

VolumeKeyWatch::VolumeKeyWatch(QObject* parent) : QObject(parent), m_file(this), m_watcher(this) {
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, &VolumeKeyWatch::onFileChanged);
}

VolumeKeyWatch::Start VolumeKeyWatch::start(const QString& path,
                                            std::chrono::milliseconds patience) {
    // The file can only be watched once it exists, so the bar makes it, and
    // the helper writes into it. ReadWrite makes a missing file and keeps
    // what is in one that is there.
    QDir().mkpath(QFileInfo(path).absolutePath());
    m_file.setFileName(path);
    if (!m_file.open(QIODevice::ReadWrite)) {
        return Start::Failed;
    }
    // Watched before it is locked: the helper writes only once the lock is
    // taken, so no write can come between the two unheard.
    if (!m_watcher.addPath(path)) {
        m_file.close();
        return Start::Failed;
    }
    const Start started = lock(patience);
    if (started != Start::Listening) {
        // Only the bar that holds the lock hears the keys, so a second bar
        // never shows a second bar over the first.
        m_watcher.removePath(path);
        m_file.close();
    }
    return started;
}

VolumeKeyWatch::Start VolumeKeyWatch::lock(std::chrono::milliseconds patience) {
    QElapsedTimer waited;
    waited.start();
    while (::flock(m_file.handle(), LOCK_EX | LOCK_NB) != 0) {
        if (errno != EWOULDBLOCK && errno != EINTR) {
            return Start::Failed;
        }
        // Still held after a helper's moment: another bar has it.
        if (waited.durationElapsed() >= patience) {
            return Start::AnotherBarRuns;
        }
        QThread::msleep(lockRetryMilliseconds);
    }
    return Start::Listening;
}

void VolumeKeyWatch::onFileChanged() {
    QFile file(m_file.fileName());
    if (!file.open(QIODevice::ReadOnly)) {
        return;
    }
    // The helper empties the file and then writes one line, and the watcher
    // can hear the two apart; the write that follows is heard too. So an
    // empty file is not a press, and neither is a line with no end yet.
    const QByteArray written = file.read(longestAnswer);
    const qsizetype end = written.indexOf('\n');
    if (end < 0) {
        return;
    }
    emit heard(written.left(end));
}

QString VolumeKeyWatch::sessionPath() {
    return QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation) +
           QStringLiteral("/cairn/volume-bar");
}

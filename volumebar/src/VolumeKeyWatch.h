// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <QByteArray>
#include <QFile>
#include <QFileSystemWatcher>
#include <QObject>
#include <QString>

#include <chrono>
#include <cstdint>

// Hears the volume keys (ADR-0064). After each press, session/bin/cairn-volume
// writes wpctl's answer into a file in the session's runtime folder; this
// watches that file, as the launcher's GiveUpWatch watches the give-up key's.
//
// The bar holds a lock on the file for as long as it runs, and the kernel
// lets go of it when the bar ends, however it ends. The helper writes only
// while the lock is held, so it can tell a running bar from one that has
// crashed, and a second bar finds the first one's lock and leaves.
class VolumeKeyWatch : public QObject {
    Q_OBJECT

public:
    enum class Start : std::uint8_t { Listening, AnotherBarRuns, Failed };

    explicit VolumeKeyWatch(QObject* parent = nullptr);

    // Makes the file, starts to watch it and takes its lock. A helper that
    // is checking for a bar holds a lock on the file for a moment, so the
    // lock is tried again until patience runs out. Nothing that is already
    // in the file is heard, and nothing at all unless it is Listening.
    Start start(const QString& path, std::chrono::milliseconds patience = std::chrono::seconds(1));
    // $XDG_RUNTIME_DIR/cairn/volume-bar, where cairn-volume writes in a session.
    static QString sessionPath();

signals:
    // A volume key was pressed and the helper has written wpctl's answer,
    // here without its newline. It is empty when wpctl gave none.
    void heard(const QByteArray& answer);

private:
    Start lock(std::chrono::milliseconds patience);
    void onFileChanged();

    // Open for the bar's whole life: the lock is held through it.
    QFile m_file;
    QFileSystemWatcher m_watcher;
};

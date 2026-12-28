// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "SteamNoticeReader.h"

#include <QObject>
#include <QQmlEngine>
#include <QString>
#include <QStringList>
#include <QTimeZone>

#include <cstdint>

// The part of the Notices page about Steam games that did not start for a
// child, and what Steam said (ADR-0065). Family keeps no copy of its own, and
// sends nothing anywhere.
class SteamNoticesPage : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("The window is given one by main().")
    Q_PROPERTY(State state READ state NOTIFY changed)
    // One notice for each game, newest first, every child's together.
    Q_PROPERTY(QStringList notices READ notices NOTIFY changed)
    // Under them, for each child it is true of: how many more games there
    // are, or that their record could not be read.
    Q_PROPERTY(QStringList remarks READ remarks NOTIFY changed)
    // The journal has a record of a child's Steam game, so an empty list
    // says something.
    Q_PROPERTY(bool recorded READ recorded NOTIFY changed)
    Q_PROPERTY(int days READ days CONSTANT)

public:
    enum class State : std::uint8_t { Reading, Ready, Unreadable, Failed };
    Q_ENUM(State)

    struct Setup {
        SteamNoticeReader::Setup reader;
        QTimeZone zone = QTimeZone::systemTimeZone();
    };

    explicit SteamNoticesPage(Setup setup, QObject* parent = nullptr);

    State state() const;
    QStringList notices() const;
    QStringList remarks() const;
    bool recorded() const;
    int days() const;

    // Reads the journal again. Nothing while a read runs.
    Q_INVOKABLE void reload();

signals:
    void changed();

private:
    void read();
    void putIntoWords();

    Setup m_setup;
    SteamNoticeReader* m_reader;
    State m_state = State::Reading;
    QStringList m_notices;
    QStringList m_remarks;
};

// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <QObject>
#include <QString>

// Stands in for the `sddm` object SDDM gives a theme: records each login the
// theme asks for, and lets a test answer it with a failure. It counts each
// restart and power-off asked for, and a test says whether SDDM offers them.
class StandInSddm : public QObject {
    Q_OBJECT
    Q_PROPERTY(int logins READ logins NOTIFY loggedIn)
    Q_PROPERTY(QString lastUser READ lastUser NOTIFY loggedIn)
    Q_PROPERTY(QString lastPassword READ lastPassword NOTIFY loggedIn)
    Q_PROPERTY(bool canReboot READ canReboot WRITE setCanReboot NOTIFY canRebootChanged)
    Q_PROPERTY(bool canPowerOff READ canPowerOff WRITE setCanPowerOff NOTIFY canPowerOffChanged)
    Q_PROPERTY(int reboots READ reboots NOTIFY rebooted)
    Q_PROPERTY(int powerOffs READ powerOffs NOTIFY poweredOff)

public:
    explicit StandInSddm(QObject* parent = nullptr);

    Q_INVOKABLE void login(const QString& user, const QString& password, int sessionIndex);
    Q_INVOKABLE void fail();
    Q_INVOKABLE void reboot();
    Q_INVOKABLE void powerOff();
    // Back to how a test starts: both offered, none asked for.
    Q_INVOKABLE void resetPower();

    int logins() const;
    QString lastUser() const;
    QString lastPassword() const;
    bool canReboot() const;
    void setCanReboot(bool can);
    bool canPowerOff() const;
    void setCanPowerOff(bool can);
    int reboots() const;
    int powerOffs() const;

signals:
    void loggedIn();
    void loginFailed();
    void canRebootChanged();
    void canPowerOffChanged();
    void rebooted();
    void poweredOff();

private:
    int m_logins = 0;
    QString m_lastUser;
    QString m_lastPassword;
    bool m_canReboot = true;
    bool m_canPowerOff = true;
    int m_reboots = 0;
    int m_powerOffs = 0;
};

// Stands in for SDDM's session model: the only thing the theme reads.
class StandInSessions : public QObject {
    Q_OBJECT
    Q_PROPERTY(int lastIndex READ lastIndex CONSTANT)

public:
    explicit StandInSessions(QObject* parent = nullptr);
    int lastIndex() const;
};

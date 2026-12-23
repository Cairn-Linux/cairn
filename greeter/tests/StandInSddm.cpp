// SPDX-License-Identifier: Apache-2.0
#include "StandInSddm.h"

StandInSddm::StandInSddm(QObject* parent) : QObject(parent) {}

void StandInSddm::login(const QString& user, const QString& password, int sessionIndex) {
    Q_UNUSED(sessionIndex)
    ++m_logins;
    m_lastUser = user;
    m_lastPassword = password;
    emit loggedIn();
}

void StandInSddm::fail() {
    emit loginFailed();
}

int StandInSddm::logins() const {
    return m_logins;
}

QString StandInSddm::lastUser() const {
    return m_lastUser;
}

QString StandInSddm::lastPassword() const {
    return m_lastPassword;
}

void StandInSddm::reboot() {
    ++m_reboots;
    emit rebooted();
}

void StandInSddm::powerOff() {
    ++m_powerOffs;
    emit poweredOff();
}

void StandInSddm::resetPower() {
    setCanReboot(true);
    setCanPowerOff(true);
    m_reboots = 0;
    m_powerOffs = 0;
    emit rebooted();
    emit poweredOff();
}

bool StandInSddm::canReboot() const {
    return m_canReboot;
}

void StandInSddm::setCanReboot(bool can) {
    if (can == m_canReboot) {
        return;
    }
    m_canReboot = can;
    emit canRebootChanged();
}

bool StandInSddm::canPowerOff() const {
    return m_canPowerOff;
}

void StandInSddm::setCanPowerOff(bool can) {
    if (can == m_canPowerOff) {
        return;
    }
    m_canPowerOff = can;
    emit canPowerOffChanged();
}

int StandInSddm::reboots() const {
    return m_reboots;
}

int StandInSddm::powerOffs() const {
    return m_powerOffs;
}

StandInSessions::StandInSessions(QObject* parent) : QObject(parent) {}

int StandInSessions::lastIndex() const {
    return 0;
}

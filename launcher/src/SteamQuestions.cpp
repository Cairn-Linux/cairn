// SPDX-License-Identifier: Apache-2.0
#include "SteamQuestions.h"

void SteamQuestions::startLaunch(const QString& appId) {
    m_appId = appId;
    m_question.reset();
    m_held = false;
}

SteamLaunchLog::Step SteamQuestions::read(const SteamLaunchLog& launch) {
    const SteamLaunchLog::Step step = launch.step();
    m_question = launch.question();
    m_held = false;
    if (launch.clientStarted()) {
        // A new client is asking nothing an earlier one asked.
        m_questioned.clear();
    }
    if (m_question) {
        m_questioned.insert(m_appId, *m_question);
    } else if (step != SteamLaunchLog::Step::Nothing) {
        m_questioned.remove(m_appId);
    } else if (launch.reachedSteam() && m_questioned.contains(m_appId)) {
        m_question = m_questioned.value(m_appId);
        m_held = true;
        return SteamLaunchLog::stepAt(*m_question);
    }
    return step;
}

bool SteamQuestions::heldByCloudQuestion() const {
    return m_held && m_question == SteamQuestion::Kind::CloudNotChecked;
}

std::optional<SteamQuestion::Kind> SteamQuestions::question() const {
    return m_question;
}

void SteamQuestions::steamRestarted() {
    m_questioned.clear();
}

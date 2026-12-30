// SPDX-License-Identifier: Apache-2.0
#include "SteamGameWait.h"

#include "SteamJournalNote.h"

#include <QDateTime>

#include <algorithm>
#include <optional>
#include <utility>

SteamGameWait::SteamGameWait(QString processRoot, QString steamLog, QString steamStartupLog,
                             QString steamContentLog)
    : m_reapers(std::move(processRoot)), m_log(steamLog), m_startup(steamStartupLog, steamLog),
      m_signIn(std::move(steamLog), std::move(steamStartupLog)),
      m_stall(std::move(steamContentLog)) {}

void SteamGameWait::steamStartedAtLogin() {
    m_sinceSteamStarted.start();
}

void SteamGameWait::startLaunch(const QStringList& exec) {
    // Steam may have gone on with the last launch since it was last looked
    // at, as when its window came, so what is remembered of it is settled
    // before this one starts.
    m_log.read(QDateTime::currentDateTime());
    m_questions.read(m_log);
    m_appId = SteamLaunchLog::appIdOf(exec);
    m_reapersBefore = m_reapers.of(m_appId);
    m_log.startLaunch(m_appId);
    m_stall.startLaunch(m_appId);
    m_questions.startLaunch(m_appId);
    m_lastStep = SteamLaunchLog::Step::Nothing;
    m_steamNow = SteamStartup::Now::Ready;
    m_signInNow = SteamSignIn::Now::Fine;
    m_signInRefused = false;
    m_offline = false;
    m_stallNow = SteamStall::Now::Fine;
    m_logOutFreesHeldGame = false;
    m_sentAgain = false;
    m_sinceLaunch.start();
    m_sinceTapSent.start();
    m_sinceWork.start();
}

bool SteamGameWait::steamGame() const {
    return !m_appId.isEmpty();
}

bool SteamGameWait::gameEnded() {
    if (m_appId.isEmpty()) {
        return false;
    }
    m_log.read(QDateTime::currentDateTime());
    // Steam's line cannot say which run of the game ended. A game given up
    // on just before the tap can end after this one started (ADR-0055); this
    // one's reaper still running says it was that one.
    return m_log.gameEnded() && !newReaper();
}

bool SteamGameWait::stillComing() {
    if (m_appId.isEmpty() || !m_sinceLaunch.isValid()) {
        return false;
    }
    const QDateTime now = QDateTime::currentDateTime();
    m_log.read(now);
    m_lastStep = m_questions.read(m_log);
    m_steamNow = m_startup.read(now);
    m_stallNow = m_stall.read(m_log, m_steamNow, now);
    // Once Steam has the game in hand, its sign-in no longer decides the
    // wait: it starts games while it cannot reach its servers, and signing
    // in again does not free a game it holds behind a question. Unless it
    // stopped getting the game ready: what it still needs must come from them.
    const bool needsServers =
        m_lastStep == SteamLaunchLog::Step::Nothing || m_stallNow == SteamStall::Now::Stalled;
    const SteamSignIn::Now steamSaid = m_signIn.read(now);
    m_signInNow = needsServers ? steamSaid : SteamSignIn::Now::Fine;
    // A refused sign-in needs a grown-up before anything else helps, so the
    // grown-up screen and the journal take it whatever else the logs say
    // (ADR-0049).
    m_signInRefused = steamSaid == SteamSignIn::Now::Refused;
    m_offline = steamSaid == SteamSignIn::Now::NoConnection;
    // Logging the child out frees a game the cloud question holds, but only
    // once Steam has signed in again (#211, ADR-0045).
    m_logOutFreesHeldGame =
        m_questions.heldByCloudQuestion() && steamSaid == SteamSignIn::Now::Fine;
    if (m_signInNow == SteamSignIn::Now::Refused ||
        (m_stallNow == SteamStall::Now::Stuck && !newReaper())) {
        return false;
    }
    if (m_signInNow == SteamSignIn::Now::NoConnection) {
        return m_sinceTapSent.elapsed() < m_offlineLimitMilliseconds;
    }
    if (steamWorking() && m_sinceLaunch.elapsed() < m_workLimitMilliseconds) {
        m_sinceWork.start();
        return true;
    }
    if (m_sinceWork.elapsed() >= m_limitMilliseconds) {
        return false;
    }
    const bool steamStarting =
        m_sinceSteamStarted.isValid() && m_sinceSteamStarted.elapsed() < m_startupMilliseconds;
    if (steamStarting) {
        return true;
    }
    return newReaper();
}

bool SteamGameWait::steamWorking() const {
    if (m_signInNow != SteamSignIn::Now::Fine) {
        return false;
    }
    // A client started since the tap that has not taken it yet is about to
    // be asked again, or has just been.
    const bool tapToTake = m_log.steamStartedAt().has_value() && !m_log.reachedSteam();
    return m_lastStep == SteamLaunchLog::Step::Working || m_steamNow != SteamStartup::Now::Ready ||
           tapToTake || m_stallNow == SteamStall::Now::Mending;
}

bool SteamGameWait::sendAgain() {
    if (m_appId.isEmpty() || m_sentAgain || m_log.reachedSteam() ||
        m_signInNow != SteamSignIn::Now::Fine || m_stallNow == SteamStall::Now::Stuck) {
        return false;
    }
    const std::optional<QDateTime> started = m_log.steamStartedAt();
    if (!started || started->secsTo(QDateTime::currentDateTime()) < takeTapSeconds || newReaper()) {
        return false;
    }
    m_sentAgain = true;
    // The game gets its time for a first window from the new tap.
    m_sinceWork.start();
    return true;
}

bool SteamGameWait::restartSteam() {
    if (m_stallNow != SteamStall::Now::Stalled || m_steamNow != SteamStartup::Now::Ready ||
        m_signInNow != SteamSignIn::Now::Fine || newReaper() || !m_stall.askRestart()) {
        return false;
    }
    m_stallNow = SteamStall::Now::Mending;
    return true;
}

void SteamGameWait::steamRestarted(bool started) {
    if (started) {
        m_questions.steamRestarted();
    }
    if (!m_stall.restarted(started)) {
        return;
    }
    // What the old client wrote as it stopped says nothing about the game.
    m_log.startLaunch(m_appId);
    if (started) {
        // The new client gets what a tap gets, however late in the tap's
        // work limit the stall was seen.
        m_sentAgain = false;
        m_sinceTapSent.start();
        m_sinceLaunch.start();
    }
}

bool SteamGameWait::logOutWouldHelp() const {
    return m_logOutFreesHeldGame || (!steamGaveAReason() && m_stall.logOutWouldHelp());
}

SteamLaunchLog::Step SteamGameWait::lastStep() const {
    return m_lastStep;
}

SteamSignIn::Now SteamGameWait::signIn() const {
    return m_signInNow;
}

bool SteamGameWait::signInRefused() const {
    return m_signInRefused;
}

QString SteamGameWait::journalNote(const QString& title) const {
    return SteamJournalNote::of(title, {.signInRefused = m_signInRefused,
                                        .offline = m_offline,
                                        .signIn = m_signInNow,
                                        .lastStep = m_lastStep,
                                        .question = m_questions.question(),
                                        .refusal = m_log.refusal(),
                                        .logOutFreesHeldGame = m_logOutFreesHeldGame,
                                        .stallNote = m_stall.journalNote(title)});
}

bool SteamGameWait::steamGaveAReason() const {
    return m_signInNow != SteamSignIn::Now::Fine ||
           m_lastStep == SteamLaunchLog::Step::WaitingForAnswer ||
           m_lastStep == SteamLaunchLog::Step::Refused;
}

void SteamGameWait::setOfflineLimitMilliseconds(int milliseconds) {
    m_offlineLimitMilliseconds = milliseconds;
}

void SteamGameWait::setRetakeLimitMilliseconds(int milliseconds) {
    m_stall.setRetakeLimitMilliseconds(milliseconds);
}

void SteamGameWait::setStartupMilliseconds(int milliseconds) {
    m_startupMilliseconds = milliseconds;
}

void SteamGameWait::setLimitMilliseconds(int milliseconds) {
    m_limitMilliseconds = milliseconds;
}

void SteamGameWait::setWorkLimitMilliseconds(int milliseconds) {
    m_workLimitMilliseconds = milliseconds;
}

bool SteamGameWait::newReaper() const {
    const QStringList now = m_reapers.of(m_appId);
    return std::ranges::any_of(
        now, [this](const QString& pid) { return !m_reapersBefore.contains(pid); });
}

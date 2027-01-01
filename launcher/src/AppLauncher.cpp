// SPDX-License-Identifier: Apache-2.0
#include "AppLauncher.h"

#include "AppScope.h"
#include "BootClock.h"
#include "GrownUpLine.h"
#include "SteamLaunchRecord.h"

#include <QDateTime>
#include <QDebug>

namespace {
constexpr int defaultSettleMilliseconds = 5000;
// Long enough for a Flatpak app or a Steam game to draw its first window on a
// slow machine, short enough that a launch which produces nothing does not
// leave the child staring. A first-time Steam download can outlast it; that
// falls back to the grown-up screen (ADR-0030) and is refined in P1-13.
constexpr int defaultLaunchGraceMilliseconds = 15000;
// How long an app's windows have to close after its program exits before any
// still up count as opened on their own. Without it the moment between a
// game's process ending and its window going would flash the grown-up screen.
constexpr int exitGraceMilliseconds = 2000;
// How long the app's window must stay up before the app counts as open. A
// Steam or Proton game often shows a window for a moment and replaces it; on
// the laptop (2026-10-08) the starting screen went with that first
// window and the tiles flashed between it and the game's own.
constexpr int defaultSteadyMilliseconds = 3000;
// How often Steam's log is read while a Steam game's window is gone and the
// launch is still opening. On the test VM (2026-11-07) Steam wrote that the
// game had ended 0.1 to 0.3 s after its window went, or before it.
constexpr int steamEndCheckMilliseconds = 250;
} // namespace

AppLauncher::AppLauncher(QObject* parent)
    : QObject(parent), m_settleTimer(this), m_launchGraceTimer(this), m_exitGraceTimer(this),
      m_steadyTimer(this), m_steamEndTimer(this), m_steamRestart(this) {
    m_settleTimer.setSingleShot(true);
    m_settleTimer.setInterval(defaultSettleMilliseconds);
    connect(&m_settleTimer, &QTimer::timeout, this, [this] { m_settled = true; });
    m_launchGraceTimer.setSingleShot(true);
    m_launchGraceTimer.setInterval(defaultLaunchGraceMilliseconds);
    connect(&m_launchGraceTimer, &QTimer::timeout, this, &AppLauncher::onLaunchGraceTimeout);
    connect(&m_steamRestart, &SteamRestart::finished, this,
            [this](bool started) { m_steamGame.steamRestarted(started); });
    m_steadyTimer.setSingleShot(true);
    m_steadyTimer.setInterval(defaultSteadyMilliseconds);
    connect(&m_steadyTimer, &QTimer::timeout, this, [this] {
        if (m_windows.opening() && m_windows.appOnScreen()) {
            appIsOpen();
            update();
        }
    });
    m_steamEndTimer.setInterval(steamEndCheckMilliseconds);
    connect(&m_steamEndTimer, &QTimer::timeout, this, &AppLauncher::update);
    m_exitGraceTimer.setSingleShot(true);
    m_exitGraceTimer.setInterval(exitGraceMilliseconds);
    connect(&m_exitGraceTimer, &QTimer::timeout, this, [this] {
        if (!m_windows.launching()) {
            return;
        }
        if (!m_windows.appWasOnScreen()) {
            nothingCame();
            return;
        }
        endLaunch();
        update();
    });
}

AppLauncher::State AppLauncher::state() const {
    return m_state;
}

bool AppLauncher::needsGrownUp() const {
    return m_state == State::Failed || m_state == State::Interrupted;
}

QString AppLauncher::title() const {
    return m_title;
}

AppLauncher::GrownUpStep AppLauncher::grownUpStep() const {
    return GrownUpLine::step(m_state, m_steamGame);
}

bool AppLauncher::gettingReady() const {
    return m_gettingReady;
}

int AppLauncher::settleMilliseconds() const {
    return m_settleTimer.interval();
}

void AppLauncher::setSettleMilliseconds(int milliseconds) {
    if (milliseconds == m_settleTimer.interval()) {
        return;
    }
    m_settleTimer.setInterval(milliseconds);
    emit settleMillisecondsChanged();
}

int AppLauncher::launchGraceMilliseconds() const {
    return m_launchGraceTimer.interval();
}

void AppLauncher::setLaunchGraceMilliseconds(int milliseconds) {
    if (milliseconds == m_launchGraceTimer.interval()) {
        return;
    }
    m_launchGraceTimer.setInterval(milliseconds);
    emit launchGraceMillisecondsChanged();
}

int AppLauncher::steadyMilliseconds() const {
    return m_steadyTimer.interval();
}

void AppLauncher::setSteadyMilliseconds(int milliseconds) {
    if (milliseconds == m_steadyTimer.interval()) {
        return;
    }
    m_steadyTimer.setInterval(milliseconds);
    emit steadyMillisecondsChanged();
}

QString AppLauncher::ownAppId() const {
    return m_ownAppId;
}

void AppLauncher::setOwnAppId(const QString& appId) {
    if (appId == m_ownAppId) {
        return;
    }
    m_ownAppId = appId;
    emit ownAppIdChanged();
}

bool AppLauncher::steamStartedAtLogin() const {
    return m_steamStartedAtLogin;
}

void AppLauncher::setSteamOfflineLimitMilliseconds(int milliseconds) {
    m_steamGame.setOfflineLimitMilliseconds(milliseconds);
}

void AppLauncher::setSteamStartedAtLogin(bool started) {
    if (started == m_steamStartedAtLogin) {
        return;
    }
    m_steamStartedAtLogin = started;
    if (started) {
        m_steamGame.steamStartedAtLogin();
    }
    emit steamStartedAtLoginChanged();
}

void AppLauncher::launch(const QString& title, const QStringList& exec) {
    if (m_state == State::Starting || m_state == State::Running || m_state == State::Interrupted) {
        return;
    }
    m_launchTitle = title;
    setTitle(title);
    if (exec.isEmpty()) {
        qWarning().noquote() << QStringLiteral("No program is set up for the tile %1.").arg(title);
        setState(State::ComingSoon);
        return;
    }

    m_launchStartedAt = BootClock::milliseconds();
    m_settled = false;
    m_quitWhileOpening = false;
    m_waitingLate = false;
    setGettingReady(false);
    m_windows.startLaunch();
    m_steamGame.startLaunch(exec);
    setState(State::Starting);
    m_settleTimer.start();
    m_launchGraceTimer.start();
    m_exitGraceTimer.stop();
    m_launchExec = exec;
    startProgram(exec);
}

void AppLauncher::startProgram(const QStringList& exec) {
    ++m_launches;
    const QStringList command = m_scoped ? AppScope::command(exec, m_launches) : exec;
    // A process for each launch, so one left from an earlier launch never
    // stops this one starting. Each deletes itself when its program exits.
    auto* process = new QProcess(this);
    // The child's app draws its own window; its terminal output is not for the child.
    process->setProcessChannelMode(QProcess::ForwardedChannels);
    connect(process, &QProcess::errorOccurred, this,
            [this, process](QProcess::ProcessError error) { onErrorOccurred(process, error); });
    connect(process, &QProcess::finished, this,
            [this, process](int exitCode, QProcess::ExitStatus exitStatus) {
                onFinished(process, exitCode, exitStatus);
            });
    m_process = process;
    process->start(command.first(), command.mid(1));
}

void AppLauncher::dismiss() {
    if (m_state != State::Failed && m_state != State::ComingSoon) {
        return;
    }
    // Back after nothing came: a window from now on opened on its own.
    if (m_windows.launching()) {
        endLaunch();
    }
    setState(State::Idle);
}

void AppLauncher::giveUp(qint64 pressedAt) {
    // The helper tells the launcher two seconds after the key, and the tiles
    // are back long before that; a tile tapped in between is a new launch.
    if (m_windows.launching() && m_launchStartedAt > pressedAt) {
        qInfo().noquote() << QStringLiteral("%1 was started after the give-up key, so it goes on.")
                                 .arg(m_launchTitle);
        return;
    }
    endLaunch();
    m_windows.forgetAll();
    setTitle(m_launchTitle);
    setState(State::Idle);
}

void AppLauncher::windowOpened(const QString& identifier, const QString& appId,
                               const QString& title, bool hidden, const QString& belongsTo) {
    if (!m_ownAppId.isEmpty() && appId == m_ownAppId) {
        return;
    }
    QString name = title.isEmpty() ? appId : title;
    if (name.isEmpty()) {
        name = tr("Another program");
    }
    if (!hidden) {
        // Each window that comes up while the app is opening gets the whole
        // steady wait, so a splash's last moment does not open the app.
        m_steadyTimer.stop();
        noteSteamUpdating();
    }
    m_windows.opened(identifier, name, hidden, belongsTo);
    hideIfSteamUpdater(identifier);
    update();
}

void AppLauncher::windowChanged(const QString& identifier, bool hidden, const QString& belongsTo) {
    if (m_windows.hidden(identifier) && !hidden) {
        m_steadyTimer.stop();
        noteSteamUpdating();
    }
    m_windows.changed(identifier, hidden, belongsTo);
    hideIfSteamUpdater(identifier);
    update();
}

void AppLauncher::noteSteamUpdating() {
    // While a program other than a Steam game is launched, opening or open,
    // a new window may be its own, such as a dialog with no parent; hiding
    // that would leave the app stuck behind a window the child cannot see.
    // So its windows are decided as before (ADR-0028). A Steam game draws
    // none while Steam updates itself, so a window during its launch is the
    // updater's.
    const bool otherAppLaunched = m_windows.launching() && !m_steamGame.steamGame();
    m_windows.steamUpdating(!otherAppLaunched &&
                            m_steamStartup.updatingItself(QDateTime::currentDateTime()));
}

void AppLauncher::hideIfSteamUpdater(const QString& identifier) {
    if (!m_windows.steamUpdaterOnScreen(identifier)) {
        return;
    }
    qInfo().noquote() << QStringLiteral(
                             "Steam is updating itself; its window %1 is hidden from the child.")
                             .arg(m_windows.name(identifier));
    emit windowToHide(identifier);
}

void AppLauncher::windowClosed(const QString& identifier) {
    m_windows.closed(identifier);
    update();
}

void AppLauncher::setState(State state) {
    if (state != State::Starting) {
        setGettingReady(false);
    }
    if (state == m_state) {
        return;
    }
    m_state = state;
    emit stateChanged();
}

void AppLauncher::setTitle(const QString& title) {
    if (title == m_title) {
        return;
    }
    m_title = title;
    emit titleChanged();
}

void AppLauncher::setGettingReady(bool gettingReady) {
    if (gettingReady == m_gettingReady) {
        return;
    }
    m_gettingReady = gettingReady;
    emit gettingReadyChanged();
}

void AppLauncher::update() {
    // A window after the grown-up screen came up for a launch that showed
    // nothing is the app arriving late: it gets a start of its own, splash
    // and all, from here (ADR-0030).
    if (m_waitingLate && m_windows.appOnScreen()) {
        m_waitingLate = false;
        m_launchGraceTimer.start();
    }
    // While the app is still opening and the grace timer runs, a window that
    // came and went was a splash; keep waiting for the next. Not when the
    // program itself has quit since its window came up, nor when Steam says
    // its game has ended: that is the app ending, and nothing more will come.
    const bool steamEnded = checkSteamGameEnded();
    const bool stillOpening =
        m_windows.opening() && m_launchGraceTimer.isActive() && !m_quitWhileOpening && !steamEnded;
    if (m_windows.launching() && m_windows.appWasOnScreen() && !m_windows.appOnScreen() &&
        !stillOpening) {
        // The app's last window has left the screen, so the app has too.
        endLaunch();
    }
    if (m_windows.unexpectedOnScreen()) {
        if (m_state != State::Interrupted) {
            const QString name = m_windows.unexpectedName();
            qWarning().noquote() << QStringLiteral("%1 opened a window on its own.").arg(name);
            setTitle(name);
            setState(State::Interrupted);
        }
        return;
    }
    if (m_windows.opening() && m_windows.appOnScreen() && m_steadyTimer.interval() <= 0) {
        appIsOpen();
    }
    if (m_windows.opening()) {
        // The app is open once its window has stayed up for the steady wait.
        if (!m_windows.appOnScreen()) {
            m_steadyTimer.stop();
        } else if (!m_steadyTimer.isActive()) {
            m_steadyTimer.start();
        }
        setTitle(m_launchTitle);
        // After nothing came, the grown-up screen stays until a window does.
        setState(m_waitingLate ? State::Failed : State::Starting);
    } else if (m_windows.appOnScreen()) {
        setTitle(m_launchTitle);
        setState(State::Running);
    } else if (m_windows.launching()) {
        setTitle(m_launchTitle);
        setState(State::Starting);
    } else if (m_state != State::Failed && m_state != State::ComingSoon) {
        setState(State::Idle);
    }
}

bool AppLauncher::goneWhileOpening() const {
    return m_windows.opening() && m_windows.appWasOnScreen() && !m_windows.appOnScreen() &&
           m_launchGraceTimer.isActive();
}

bool AppLauncher::checkSteamGameEnded() {
    if (!m_steamGame.steamGame() || !goneWhileOpening()) {
        m_steamEndTimer.stop();
        return false;
    }
    if (!m_steamGame.gameEnded()) {
        // Steam may write it a moment after the window goes.
        if (!m_steamEndTimer.isActive()) {
            m_steamEndTimer.start();
        }
        return false;
    }
    m_steamEndTimer.stop();
    const qint64 seconds = (BootClock::milliseconds() - m_launchStartedAt) / 1000;
    qInfo().noquote() << QStringLiteral("Steam says %1 ended while it was starting, %2 s after "
                                        "the tap; back to the tiles.")
                             .arg(m_launchTitle)
                             .arg(seconds);
    return true;
}

bool AppLauncher::readingSteamLog() const {
    return m_steamEndTimer.isActive();
}

void AppLauncher::appIsOpen() {
    m_windows.appIsOpen();
    m_launchGraceTimer.stop();
    record(SteamLaunchRecord::opened(m_steamGame.appId()));
}

void AppLauncher::record(const QString& line) const {
    if (!m_recordProgram.isEmpty() && m_steamGame.steamGame()) {
        SteamLaunchRecord::write(m_recordProgram, line);
    }
}

void AppLauncher::endLaunch() {
    if (m_windows.opening() && m_windows.appWasOnScreen()) {
        record(SteamLaunchRecord::closed(m_steamGame.appId()));
    }
    m_windows.endLaunch();
    m_quitWhileOpening = false;
    m_waitingLate = false;
    m_steadyTimer.stop();
    m_settleTimer.stop();
    m_launchGraceTimer.stop();
    m_exitGraceTimer.stop();
    m_steamEndTimer.stop();
    // A program still running runs on by itself; its exit no longer matters.
    m_process = nullptr;
}

void AppLauncher::nothingCame() {
    qWarning().noquote()
        << QStringLiteral("Nothing of %1 came on the screen in time.").arg(m_launchTitle);
    m_steadyTimer.stop();
    m_launchGraceTimer.stop();
    m_exitGraceTimer.stop();
    // Its program, if still running, runs on by itself; its exit says nothing.
    m_process = nullptr;
    m_waitingLate = true;
    record(SteamLaunchRecord::notStarted(m_steamGame.appId(), m_steamGame.said(m_launchTitle)));
    setTitle(m_launchTitle);
    setState(State::Failed);
}

void AppLauncher::fail(const QString& reason) {
    qWarning().noquote() << reason;
    endLaunch();
    record(SteamLaunchRecord::notStarted(m_steamGame.appId(), m_steamGame.said(m_launchTitle)));
    setTitle(m_launchTitle);
    setState(State::Failed);
}

void AppLauncher::onErrorOccurred(QProcess* process, QProcess::ProcessError error) {
    if (error != QProcess::FailedToStart) {
        return;
    }
    // A program that never started never finishes, so this is its last word.
    process->deleteLater();
    if (process != m_process) {
        return;
    }
    fail(QStringLiteral("The program for %1 did not start: %2")
             .arg(m_launchTitle, process->program()));
}

void AppLauncher::onFinished(QProcess* process, int exitCode, QProcess::ExitStatus exitStatus) {
    process->deleteLater();
    if (process != m_process) {
        return;
    }
    if (m_settled) {
        // `steam -applaunch` only hands the game over, so its exit never ends
        // the game; right after login it can return late (ADR-0029).
        if (m_steamGame.steamGame()) {
            return;
        }
        // It ran past the settle window and is gone, so the app is over. Its
        // windows get a moment to close before any left count as unexpected.
        m_exitGraceTimer.start();
        return;
    }
    m_settleTimer.stop();
    // If the app's window is already up, the launching process exiting is
    // expected: `steam -applaunch` returns while the game runs on, and the
    // window closing, not the process, ends the app. A program that quits
    // after its own window came up is the app ending, as when a child closes
    // it at once; `steam -applaunch` hands off before any window.
    if (m_windows.appWasOnScreen()) {
        if (m_windows.opening()) {
            m_quitWhileOpening = true;
            update();
        }
        return;
    }
    if (exitStatus == QProcess::CrashExit || exitCode != 0) {
        fail(QStringLiteral("The program for %1 quit right away with code %2.")
                 .arg(m_launchTitle)
                 .arg(exitCode));
        return;
    }
    // A clean exit with no window yet is the fire-and-forget launcher handing
    // off. Keep waiting for the app's window; the grace timer ends the wait.
}

void AppLauncher::onLaunchGraceTimeout() {
    if (!m_windows.launching()) {
        return;
    }
    const bool stillComing = m_steamGame.stillComing();
    if (!m_windows.appWasOnScreen() && m_steamGame.sendAgain()) {
        // Steam lost the tap while it updated itself (ADR-0037).
        qInfo().noquote() << QStringLiteral("Steam started again without taking %1; asking again.")
                                 .arg(m_launchTitle);
        startProgram(m_launchExec);
        m_launchGraceTimer.start();
        return;
    }
    if (stillComing && !m_windows.appWasOnScreen() && m_steamGame.restartSteam()) {
        qInfo().noquote() << QStringLiteral("Steam stopped getting %1 ready; starting Steam again.")
                                 .arg(m_launchTitle);
        m_steamRestart.start();
    }
    if (stillComing) {
        // Steam is still starting, or has the game in hand: wait another grace
        // before looking again (ADR-0029). Also with a window up, so a splash
        // that closes after this moment is still part of the start.
        if (m_steamGame.steamWorking() && !m_gettingReady) {
            qInfo().noquote()
                << QStringLiteral("Steam is getting %1 ready before it starts.").arg(m_launchTitle);
        }
        setGettingReady(m_steamGame.steamWorking());
        m_launchGraceTimer.start();
        return;
    }
    // A window that is up now gets the rest of its steady wait.
    if (m_windows.appOnScreen()) {
        return;
    }
    // A window came and went: the app showed itself and is gone, so the
    // tiles come back (#133).
    if (m_windows.appWasOnScreen()) {
        qInfo().noquote() << QStringLiteral("%1 came and went before it opened; back to the tiles.")
                                 .arg(m_launchTitle);
        endLaunch();
        update();
        return;
    }
    // Nothing came at all. Back at the tiles a child presses again, and again
    // (#139); the grown-up screen says the tile did not start (ADR-0030).
    // What Steam last said goes to the journal for the grown-up.
    const QString note = m_steamGame.journalNote(m_launchTitle);
    if (!note.isEmpty()) {
        qWarning().noquote() << note;
    }
    nothingCame();
}

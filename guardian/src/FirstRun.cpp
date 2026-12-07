// SPDX-License-Identifier: Apache-2.0
#include "FirstRun.h"

#include "ProgramsOf.h"
#include "RootFolder.h"
#include "SystemTool.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>

#include <algorithm>
#include <grp.h>
#include <utility>

namespace {

constexpr auto begunNote = "begun";
constexpr auto decidedNote = "decided";
constexpr auto guardianGroup = "cairn-guardian";

// Enough for any line of /etc/group on a family computer.
constexpr std::size_t lookUpBufferSize = 16384;
// More than any kernel command line.
constexpr qint64 largestCommandLine = 65536;

// dracut's word for a system started from a live medium, the one Plasma
// Setup's own unit looks for.
bool isLiveMedium(const QString& commandLine) {
    QFile file(commandLine);
    if (!file.open(QIODevice::ReadOnly)) {
        return false;
    }
    const QList<QByteArray> words = file.read(largestCommandLine).simplified().split(' ');
    return std::ranges::any_of(words, [](const QByteArray& word) {
        return word == "rd.live.image" || word.startsWith("rd.live.image=");
    });
}

} // namespace

FirstRun::FirstRun(Setup setup) : m_setup(std::move(setup)) {}

QByteArray FirstRun::doorWords(const QString& setUpLogin) {
    // Session=cairn is Cairn's one session (ADR-0012): the session script
    // gives an account in no Cairn group a plain desktop, which is all
    // Plasma Setup needs. Relogin=false, because Cairn's own file empties
    // only User and Session.
    return QByteArrayLiteral("# Written by cairn-first-run on a computer with no account\n"
                             "# (ADR-0062). The same program removes it.\n"
                             "[Autologin]\n"
                             "User=") +
           setUpLogin.toUtf8() +
           QByteArrayLiteral("\n"
                             "Session=cairn\n"
                             "Relogin=false\n");
}

std::optional<QStringList> FirstRun::guardiansOfTheSystem() {
    group entry{};
    group* found = nullptr;
    std::vector<char> buffer(lookUpBufferSize);
    if (getgrnam_r(guardianGroup, &entry, buffer.data(), buffer.size(), &found) != 0 ||
        found == nullptr) {
        return std::nullopt;
    }
    QStringList members;
    for (const char* const* member = found->gr_mem; member != nullptr && *member != nullptr;
         ++member) {
        members.append(QString::fromLocal8Bit(*member));
    }
    return members;
}

bool FirstRun::runningOnTheSystem(unsigned int uid) {
    return ProgramsOf::anyRunning(uid, QStringLiteral("/proc"));
}

FirstRunRule::Facts FirstRun::facts() const {
    FirstRunRule::Facts facts;
    const QDir notes(m_setup.notesFolder);
    facts.decided = QFileInfo::exists(notes.filePath(QLatin1String(decidedNote)));
    facts.begun = QFileInfo::exists(notes.filePath(QLatin1String(begunNote)));

    // root is in every account database. A list without it was not read
    // to its end, or not read at all.
    const std::vector<Account> accounts = m_setup.listAccounts();
    for (const Account& account : accounts) {
        if (account.uid == 0) {
            facts.accountsRead = true;
        }
        if (account.uid < FirstRunRule::firstPersonUid ||
            account.uid > FirstRunRule::lastPersonUid) {
            continue;
        }
        facts.people.push_back({.login = account.login,
                                .groups = account.groups,
                                .hasPassword = m_setup.passwordSet(account.login) == true});
    }

    facts.liveMedium = isLiveMedium(m_setup.commandLine);
    const std::optional<Account> setUp = m_setup.lookUp(m_setup.setUpLogin);
    facts.setUpAccount = setUp.has_value();
    facts.setUpRunning = setUp.has_value() && m_setup.running(setUp->uid);
    facts.setUpSaysDone = QFileInfo::exists(m_setup.setUpDone);

    const std::optional<QStringList> guardians = m_setup.guardians();
    facts.guardianGroup = guardians.has_value();
    facts.guardians = guardians.value_or(QStringList());
    return facts;
}

bool FirstRun::note(const QString& name, const QString& words) const {
    return RootFolder::write(m_setup.notesFolder, m_setup.owner, m_setup.restorecon, name,
                             words.toUtf8() + '\n');
}

// The note that set-up was let in is written before the file that lets it
// in: without the note, the account set-up makes could never be made a
// Guardian. The "decided" note is written after the account is changed: a
// run cut off between the two changes the account again, which changes
// nothing.
bool FirstRun::act(const FirstRunRule::Decision& decision) const {
    using FirstRunRule::Verdict;
    if (decision.verdict == Verdict::LetSetUpStart) {
        return note(QLatin1String(begunNote), FirstRunRule::sentence(decision.verdict)) &&
               RootFolder::write(m_setup.doorFolder, m_setup.owner, m_setup.restorecon,
                                 m_setup.doorName, doorWords(m_setup.setUpLogin));
    }
    if (decision.verdict == Verdict::MakeGuardian &&
        !SystemTool::run(m_setup.gpasswd,
                         {QStringLiteral("--add"), decision.login, QLatin1String(guardianGroup)})) {
        return false;
    }
    if (FirstRunRule::isFinal(decision.verdict)) {
        return note(QLatin1String(decidedNote), FirstRunRule::sentence(decision.verdict));
    }
    return true;
}

FirstRun::Outcome FirstRun::run() const {
    // The door is shut before anything is read, so a run that stops later
    // leaves it shut. It is opened again below only on a computer with no
    // account.
    if (m_setup.euid != m_setup.owner ||
        !RootFolder::remove(m_setup.doorFolder, m_setup.owner, m_setup.doorName)) {
        return {.verdict = std::nullopt, .failed = true};
    }
    const FirstRunRule::Decision decision = FirstRunRule::decide(facts());
    return {.verdict = decision.verdict, .failed = !act(decision)};
}

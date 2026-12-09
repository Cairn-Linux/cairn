// SPDX-License-Identifier: Apache-2.0
#include "FirstRunRule.h"

#include "FamilyRole.h"

#include <algorithm>
#include <array>

namespace {

// Every level a child's account can be at.
bool inALevelGroup(const QStringList& groups) {
    static_assert(FamilyRole::lowestLevel == 1 && FamilyRole::highestLevel == 4);
    const std::array<int, 4> levels = {1, 2, 3, 4};
    return std::ranges::any_of(
        levels, [&groups](int level) { return groups.contains(FamilyRole::levelGroup(level)); });
}

// Somebody other than `login` is in cairn-guardian already.
bool anotherGuardian(const QStringList& guardians, const QString& login) {
    return std::ranges::any_of(guardians,
                               [&login](const QString& guardian) { return guardian != login; });
}

// The one account on a computer Cairn let set-up start on.
FirstRunRule::Verdict judge(const FirstRunRule::Person& person, const QStringList& guardians) {
    using FirstRunRule::Verdict;
    // Not written down as decided: a login screen whose one picture no
    // password opens must not be the end.
    if (!person.hasPassword) {
        return Verdict::NoPassword;
    }
    if (inALevelGroup(person.groups)) {
        return Verdict::AChild;
    }
    if (!person.groups.contains(QStringLiteral("wheel"))) {
        return Verdict::NotAnAdministrator;
    }
    if (anotherGuardian(guardians, person.login)) {
        return Verdict::AnotherGuardian;
    }
    return Verdict::MakeGuardian;
}

} // namespace

FirstRunRule::Decision FirstRunRule::decide(const Facts& facts) {
    if (facts.decided) {
        return {.verdict = Verdict::DecidedBefore, .login = {}};
    }
    if (!facts.accountsRead) {
        return {.verdict = Verdict::AccountsUnreadable, .login = {}};
    }
    if (facts.people.empty()) {
        if (facts.liveMedium) {
            return {.verdict = Verdict::LiveMedium, .login = {}};
        }
        if (!facts.setUpAccount) {
            return {.verdict = Verdict::NoSetUpAccount, .login = {}};
        }
        return {.verdict = Verdict::LetSetUpStart, .login = {}};
    }
    // A computer that had people before this step first ran: no account
    // there is ever changed.
    if (!facts.begun) {
        return {.verdict = Verdict::HadPeopleBefore, .login = {}};
    }
    // Set-up may be in the middle of making the account.
    if (!facts.setUpSaysDone && facts.setUpRunning) {
        return {.verdict = Verdict::SetUpStillRunning, .login = {}};
    }
    if (!facts.guardianGroup) {
        return {.verdict = Verdict::NoGuardianGroup, .login = {}};
    }
    if (facts.people.size() != 1) {
        return {.verdict = Verdict::SeveralPeople, .login = {}};
    }
    const Person& person = facts.people.front();
    const Verdict verdict = judge(person, facts.guardians);
    return {.verdict = verdict,
            .login = verdict == Verdict::MakeGuardian ? person.login : QString()};
}

bool FirstRunRule::isFailure(Verdict verdict) {
    return verdict == Verdict::AccountsUnreadable || verdict == Verdict::NoGuardianGroup;
}

bool FirstRunRule::isFinal(Verdict verdict) {
    switch (verdict) {
    case Verdict::HadPeopleBefore:
    case Verdict::SeveralPeople:
    case Verdict::AChild:
    case Verdict::NotAnAdministrator:
    case Verdict::AnotherGuardian:
    case Verdict::MakeGuardian:
        return true;
    case Verdict::DecidedBefore:
    case Verdict::AccountsUnreadable:
    case Verdict::NoGuardianGroup:
    case Verdict::LetSetUpStart:
    case Verdict::LiveMedium:
    case Verdict::NoSetUpAccount:
    case Verdict::SetUpStillRunning:
    case Verdict::NoPassword:
        return false;
    }
    return false;
}

QString FirstRunRule::sentence(Verdict verdict) {
    switch (verdict) {
    case Verdict::DecidedBefore:
        return QStringLiteral("decided before: nothing to do");
    case Verdict::AccountsUnreadable:
        return QStringLiteral("cannot read the list of accounts: nothing changed");
    case Verdict::NoGuardianGroup:
        return QStringLiteral("the group cairn-guardian does not exist: nothing changed");
    case Verdict::LetSetUpStart:
        return QStringLiteral("no account yet: set-up may start");
    case Verdict::LiveMedium:
        return QStringLiteral("started from a live medium: set-up is not started");
    case Verdict::NoSetUpAccount:
        return QStringLiteral("no account yet, and no set-up account: set-up cannot start");
    case Verdict::SetUpStillRunning:
        return QStringLiteral("set-up is still running: nothing decided yet");
    case Verdict::NoPassword:
        return QStringLiteral("the one account has no password that can be used: nothing decided");
    case Verdict::HadPeopleBefore:
        return QStringLiteral("set up before first run existed: no account was changed");
    case Verdict::SeveralPeople:
        return QStringLiteral("more than one account exists: nobody was made a Guardian");
    case Verdict::AChild:
        return QStringLiteral("the one account is a child's: nobody was made a Guardian");
    case Verdict::NotAnAdministrator:
        return QStringLiteral(
            "the one account is not an administrator: nobody was made a Guardian");
    case Verdict::AnotherGuardian:
        return QStringLiteral("somebody else is a Guardian already: no account was changed");
    case Verdict::MakeGuardian:
        return QStringLiteral("the first account is a Guardian");
    }
    return {};
}

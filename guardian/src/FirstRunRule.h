// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <QString>
#include <QStringList>

#include <cstdint>
#include <vector>

// The rule of Cairn's first-run step (ADR-0062): whether KDE Plasma Setup
// may start in place of the login screen, and whether the one account it
// made becomes the Guardian. It only reads the facts it is handed and
// changes nothing, so every line of it has a test. FirstRun gathers the
// facts and does what the rule says.
namespace FirstRunRule {

// A person's account: one whose number is from firstPersonUid to
// lastPersonUid, UID_MIN and UID_MAX in Fedora's login.defs.
struct Person {
    QString login;
    QStringList groups;
    // A password somebody can type: set, and not locked.
    bool hasPassword = false;
};

constexpr unsigned int firstPersonUid = 1000;
constexpr unsigned int lastPersonUid = 60000;

// What the step found on the computer.
struct Facts {
    // Cairn's note that this was decided before, on this computer.
    bool decided = false;
    // Cairn's note that it let set-up start on this computer.
    bool begun = false;
    // False when the list of accounts could not be read for certain. An
    // unreadable list must never look like a computer with nobody on it.
    bool accountsRead = false;
    std::vector<Person> people;
    // Started from an installer's or a live medium, which has no account
    // either and must not be set up.
    bool liveMedium = false;
    // Plasma Setup's own account, which the login screen logs in.
    bool setUpAccount = false;
    // Plasma Setup's "done" file. It is a reason to look, never the proof:
    // Plasma Setup writes it after a failure too, and a power cut can come
    // before it.
    bool setUpSaysDone = false;
    // A program of Plasma Setup's account is running.
    bool setUpRunning = false;
    // Whether the group cairn-guardian exists, and who is in it.
    bool guardianGroup = false;
    QStringList guardians;
};

// Every way the step can end.
enum class Verdict : std::uint8_t {
    // Decided on an earlier run. Nothing more, ever.
    DecidedBefore,
    // Nothing changes and nobody is let in.
    AccountsUnreadable,
    NoGuardianGroup,
    // Nobody is on the computer.
    LetSetUpStart,
    LiveMedium,
    NoSetUpAccount,
    // Looked at again on a later run.
    SetUpStillRunning,
    NoPassword,
    // Decided now, and never looked at again.
    HadPeopleBefore,
    SeveralPeople,
    AChild,
    NotAnAdministrator,
    AnotherGuardian,
    MakeGuardian,
};

struct Decision {
    Verdict verdict = Verdict::AccountsUnreadable;
    // The account to make a Guardian, for MakeGuardian only.
    QString login;
};

Decision decide(const Facts& facts);

// The step failed: it could not tell, so it changed nothing.
bool isFailure(Verdict verdict);
// The step writes its "decided" note, so it never looks again.
bool isFinal(Verdict verdict);
// One line for the journal and for the "decided" note. It never names an
// account: a family's names stay out of the system's log.
QString sentence(Verdict verdict);

} // namespace FirstRunRule

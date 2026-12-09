// SPDX-License-Identifier: Apache-2.0
#include "FirstRunRule.h"

#include <QTest>

using FirstRunRule::Facts;
using FirstRunRule::Person;
using FirstRunRule::Verdict;

Q_DECLARE_METATYPE(Facts)
Q_DECLARE_METATYPE(Verdict)

namespace {

Person guardian() {
    return {.login = "gina", .groups = {"gina", "wheel"}, .hasPassword = true};
}

// A computer Cairn let set-up start on, where set-up then made one
// administrator with a password and said it was done.
Facts afterSetUp() {
    Facts facts;
    facts.begun = true;
    facts.accountsRead = true;
    facts.people = {guardian()};
    facts.setUpAccount = true;
    facts.setUpSaysDone = true;
    facts.guardianGroup = true;
    return facts;
}

// A new computer: the accounts could be read, and none is a person's.
Facts newComputer() {
    Facts facts;
    facts.accountsRead = true;
    facts.setUpAccount = true;
    facts.guardianGroup = true;
    return facts;
}

class FirstRunRuleTest : public QObject {
    Q_OBJECT

private slots:
    void decide_data() {
        QTest::addColumn<Facts>("facts");
        QTest::addColumn<Verdict>("verdict");

        QTest::newRow("a new computer") << newComputer() << Verdict::LetSetUpStart;

        // Set-up made no account and still said it was done, or its
        // programs are still there: nobody is on the computer, so it may
        // start again.
        Facts facts = newComputer();
        facts.begun = true;
        facts.setUpSaysDone = true;
        facts.setUpRunning = true;
        QTest::newRow("set-up made no account") << facts << Verdict::LetSetUpStart;

        facts = newComputer();
        facts.liveMedium = true;
        QTest::newRow("a live medium") << facts << Verdict::LiveMedium;

        facts = newComputer();
        facts.setUpAccount = false;
        QTest::newRow("no set-up account") << facts << Verdict::NoSetUpAccount;

        // An unreadable list never looks like a computer with nobody on it.
        facts = newComputer();
        facts.accountsRead = false;
        QTest::newRow("accounts unreadable") << facts << Verdict::AccountsUnreadable;
        facts = afterSetUp();
        facts.accountsRead = false;
        QTest::newRow("accounts unreadable, with people") << facts << Verdict::AccountsUnreadable;

        QTest::newRow("the first account") << afterSetUp() << Verdict::MakeGuardian;

        // The power went after the password was set and before Plasma
        // Setup wrote its "done" file.
        facts = afterSetUp();
        facts.setUpSaysDone = false;
        QTest::newRow("no done file, set-up gone") << facts << Verdict::MakeGuardian;

        facts.setUpRunning = true;
        QTest::newRow("no done file, set-up running") << facts << Verdict::SetUpStillRunning;

        // Plasma Setup's programs take a few seconds to end after Finish.
        facts = afterSetUp();
        facts.setUpRunning = true;
        QTest::newRow("done file, set-up still ending") << facts << Verdict::MakeGuardian;

        // A run cut off after the group was added and before the note.
        facts = afterSetUp();
        facts.people.front().groups.append("cairn-guardian");
        facts.guardians = {"gina"};
        QTest::newRow("a Guardian already, no note") << facts << Verdict::MakeGuardian;

        facts = afterSetUp();
        facts.decided = true;
        QTest::newRow("decided before") << facts << Verdict::DecidedBefore;
        facts = newComputer();
        facts.decided = true;
        QTest::newRow("decided before, nobody here") << facts << Verdict::DecidedBefore;

        // The kids' laptop, or any computer set up before this step.
        facts = afterSetUp();
        facts.begun = false;
        QTest::newRow("people before first run") << facts << Verdict::HadPeopleBefore;

        facts = afterSetUp();
        facts.people.front().hasPassword = false;
        QTest::newRow("no password") << facts << Verdict::NoPassword;

        facts = afterSetUp();
        facts.people.push_back({.login = "cy", .groups = {"cy", "wheel"}, .hasPassword = true});
        QTest::newRow("two people") << facts << Verdict::SeveralPeople;

        facts = afterSetUp();
        facts.people.front().groups = {"gina", "wheel", "cairn-l1"};
        QTest::newRow("an administrator in a level group") << facts << Verdict::AChild;
        facts.people.front().groups = {"gina", "cairn-l4"};
        QTest::newRow("a child") << facts << Verdict::AChild;

        facts = afterSetUp();
        facts.people.front().groups = {"gina", "users"};
        QTest::newRow("not an administrator") << facts << Verdict::NotAnAdministrator;
        // Names that only look like the administrator's group.
        facts.people.front().groups = {"gina", "wheelbarrow", "xwheel"};
        QTest::newRow("a group that looks like wheel") << facts << Verdict::NotAnAdministrator;

        facts = afterSetUp();
        facts.guardians = {"dad"};
        QTest::newRow("another Guardian") << facts << Verdict::AnotherGuardian;
        facts.guardians = {"gina", "dad"};
        QTest::newRow("two Guardians") << facts << Verdict::AnotherGuardian;

        facts = afterSetUp();
        facts.guardianGroup = false;
        QTest::newRow("no Guardian group") << facts << Verdict::NoGuardianGroup;
    }

    void decide() {
        QFETCH(const Facts, facts);
        QFETCH(const Verdict, verdict);
        const FirstRunRule::Decision decision = FirstRunRule::decide(facts);
        QCOMPARE(decision.verdict, verdict);
        // Only the one verdict names an account to change.
        QCOMPARE(decision.login,
                 verdict == Verdict::MakeGuardian ? QStringLiteral("gina") : QString());
    }

    // Every verdict has a sentence, and none of them names the account.
    void sentences() {
        for (int value = 0; value <= static_cast<int>(Verdict::MakeGuardian); ++value) {
            const QString sentence = FirstRunRule::sentence(static_cast<Verdict>(value));
            QVERIFY(!sentence.isEmpty());
            QVERIFY(!sentence.contains("gina"));
        }
    }

    // What is written down as decided, and what counts as a failure.
    void kinds() {
        const QList<Verdict> final = {Verdict::HadPeopleBefore, Verdict::SeveralPeople,
                                      Verdict::AChild,          Verdict::NotAnAdministrator,
                                      Verdict::AnotherGuardian, Verdict::MakeGuardian};
        const QList<Verdict> failures = {Verdict::AccountsUnreadable, Verdict::NoGuardianGroup};
        for (int value = 0; value <= static_cast<int>(Verdict::MakeGuardian); ++value) {
            const auto verdict = static_cast<Verdict>(value);
            QCOMPARE(FirstRunRule::isFinal(verdict), final.contains(verdict));
            QCOMPARE(FirstRunRule::isFailure(verdict), failures.contains(verdict));
        }
    }
};

} // namespace

QTEST_GUILESS_MAIN(FirstRunRuleTest)
#include "tst_firstrunrule.moc"

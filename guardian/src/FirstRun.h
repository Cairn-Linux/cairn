// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "Account.h"
#include "FirstRunRule.h"
#include "PasswordLock.h"

#include <QString>
#include <QStringList>

#include <functional>
#include <optional>
#include <unistd.h>
#include <vector>

// Cairn's first-run step (ADR-0062). It runs as root, takes no arguments
// and reads nothing a person can write. systemd starts it before every
// start of the login screen, and again when KDE Plasma Setup says it is
// done.
//
// On a computer with no account it writes one small file that lets the
// login screen log Plasma Setup's own account in, for this start of the
// computer only. When Plasma Setup has made its one account, the step
// makes that account a Guardian, once, and never looks again.
// FirstRunRule holds the rule; this class reads the computer and does what
// the rule says.
class FirstRun {
public:
    using ListAccounts = std::function<std::vector<Account>()>;
    using LookUp = std::function<std::optional<Account>(const QString&)>;
    using PasswordSet = std::function<std::optional<bool>(const QString&)>;
    using Guardians = std::function<std::optional<QStringList>()>;
    using Running = std::function<bool(unsigned int)>;

    // Everything the step reads from or does to the computer. main() keeps
    // the defaults, the real ones; a test replaces each with a stand-in.
    struct Setup {
        // The temporary login file. The image holds a link to it in
        // /etc/sddm.conf.d. /run is emptied at every start of the computer,
        // so the file cannot outlast one even if this step never runs
        // again. SELinux lets the login screen read it only with the label
        // the image gives everything in /run/cairn.
        QString doorFolder = QStringLiteral("/run/cairn");
        QString doorName = QStringLiteral("first-run-autologin.conf");
        // Cairn's two notes: `begun`, that it let set-up start here, and
        // `decided`, with the sentence it ended on. In /var, which every
        // entry in the boot menu shares.
        QString notesFolder = QStringLiteral("/var/lib/cairn/first-run");
        // Plasma Setup's own "done" file.
        QString setUpDone = QStringLiteral("/etc/plasma-setup-done");
        // What the kernel was started with.
        QString commandLine = QStringLiteral("/proc/cmdline");
        QString setUpLogin = QStringLiteral("plasma-setup");
        // The system's tools, by absolute path.
        QString gpasswd = QStringLiteral("/usr/bin/gpasswd");
        QString restorecon = QStringLiteral("/usr/sbin/restorecon");
        // Who the folders above must belong to, and who must be running the
        // step: root, or the test's own account in a test.
        unsigned int owner = 0;
        unsigned int euid = geteuid();
        ListAccounts listAccounts = ::listAccounts;
        LookUp lookUp = lookUpAccount;
        PasswordSet passwordSet = PasswordLock::isSet;
        Guardians guardians = guardiansOfTheSystem;
        Running running = runningOnTheSystem;
    };

    struct Outcome {
        // Nothing when the step could not even shut the door: it is not
        // root, or the file's folder is not root's own.
        std::optional<FirstRunRule::Verdict> verdict;
        // The verdict was reached, but what it asks for could not be done.
        bool failed = false;
    };

    explicit FirstRun(Setup setup);

    Outcome run() const;

    // What the login screen reads to log Plasma Setup's account in.
    static QByteArray doorWords(const QString& setUpLogin);

    // The members of cairn-guardian, from the group database. Nothing when
    // there is no such group.
    static std::optional<QStringList> guardiansOfTheSystem();
    // Whether a program of the account with this number is running.
    static bool runningOnTheSystem(unsigned int uid);

private:
    FirstRunRule::Facts facts() const;
    bool act(const FirstRunRule::Decision& decision) const;
    bool note(const QString& name, const QString& words) const;

    Setup m_setup;
};

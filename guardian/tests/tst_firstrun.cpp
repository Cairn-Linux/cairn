// SPDX-License-Identifier: Apache-2.0
#include "FirstRun.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QTemporaryDir>
#include <QTest>

#include <unistd.h>

using FirstRunRule::Verdict;

namespace {

constexpr unsigned int setUpUid = 967;

Account root() {
    return {.uid = 0, .groups = {"root"}, .login = "root", .fullName = {}};
}

Account setUpAccount() {
    return {.uid = setUpUid, .groups = {"plasma-setup"}, .login = "plasma-setup", .fullName = {}};
}

Account gina() {
    return {.uid = 1000, .groups = {"gina", "wheel"}, .login = "gina", .fullName = "Gina Stone"};
}

// A computer for one test: folders of its own for the temporary login
// file and the notes, stand-ins for gpasswd and restorecon, and a table
// of accounts in place of the system's.
class Computer {
public:
    Computer() {
        for (const char* tool : {"gpasswd", "restorecon"}) {
            QFile::link(QStringLiteral(FIXTURES "/system-tool"), m_folder.filePath(tool));
        }
        QVERIFY(QDir(m_folder.path()).mkpath("notes"));
        write("cmdline", "BOOT_IMAGE=(hd0,gpt3)/vmlinuz root=UUID=1234 rw quiet\n");
    }

    std::vector<Account> accounts = {root(), setUpAccount()};
    bool passwordSet = true;
    bool setUpRunning = false;
    std::optional<QStringList> guardians = QStringList();
    unsigned int euid = getuid();

    FirstRun::Setup setup() const {
        FirstRun::Setup setup;
        setup.doorFolder = m_folder.filePath("run");
        setup.notesFolder = m_folder.filePath("notes");
        setup.setUpDone = m_folder.filePath("plasma-setup-done");
        setup.commandLine = m_folder.filePath("cmdline");
        setup.gpasswd = m_folder.filePath("gpasswd");
        setup.restorecon = m_folder.filePath("restorecon");
        setup.owner = getuid();
        setup.euid = euid;
        const std::vector<Account> list = accounts;
        setup.listAccounts = [list] { return std::vector<Account>(list); };
        setup.lookUp = [list](const QString& name) -> std::optional<Account> {
            for (const Account& account : list) {
                if (account.login == name) {
                    return account;
                }
            }
            return std::nullopt;
        };
        const bool set = passwordSet;
        setup.passwordSet = [set](const QString&) -> std::optional<bool> { return set; };
        const std::optional<QStringList> members = guardians;
        setup.guardians = [members] { return std::optional<QStringList>(members); };
        const bool running = setUpRunning;
        setup.running = [running](unsigned int uid) { return running && uid == setUpUid; };
        return setup;
    }

    FirstRun::Outcome run() const {
        return FirstRun(setup()).run();
    }

    void write(const QString& name, const QByteArray& bytes) const {
        QFile file(m_folder.filePath(name));
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(bytes);
    }

    QString read(const QString& name) const {
        QFile file(m_folder.filePath(name));
        return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll()) : QString();
    }

    bool has(const QString& name) const {
        return QFileInfo::exists(m_folder.filePath(name));
    }

    QStringList calls() const {
        return read("calls").split('\n', Qt::SkipEmptyParts);
    }

    void fail(const QString& tool) const {
        write("fail-" + tool, {});
    }

    QString door() const {
        return read("run/first-run-autologin.conf");
    }

    bool doorOpen() const {
        return has("run/first-run-autologin.conf");
    }

    QString path(const QString& name) const {
        return m_folder.filePath(name);
    }

private:
    QTemporaryDir m_folder;
};

constexpr auto guardianCall = "gpasswd --add gina cairn-guardian";

class FirstRunTest : public QObject {
    Q_OBJECT

private slots:
    // What the login screen reads: Plasma Setup's account, into Cairn's
    // one session, and nothing else.
    void theDoor() {
        const QStringList lines =
            QString::fromUtf8(FirstRun::doorWords("plasma-setup")).split('\n', Qt::SkipEmptyParts);
        QStringList settings;
        for (const QString& line : lines) {
            if (!line.startsWith('#')) {
                settings.append(line);
            }
        }
        QCOMPARE(settings, QStringList({"[Autologin]", "User=plasma-setup", "Session=cairn",
                                        "Relogin=false"}));
    }

    void aNewComputer() {
        const Computer computer;
        const FirstRun::Outcome outcome = computer.run();
        QCOMPARE(outcome.verdict, std::optional(Verdict::LetSetUpStart));
        QVERIFY(!outcome.failed);
        QCOMPARE(computer.door(), QString::fromUtf8(FirstRun::doorWords("plasma-setup")));
        QVERIFY(computer.has("notes/begun"));
        QVERIFY(!computer.has("notes/decided"));
        // The file every account may read, labelled for its folder.
        QCOMPARE(QFileInfo(computer.path("run/first-run-autologin.conf")).permissions() &
                     (QFile::ReadOther | QFile::WriteOther | QFile::WriteGroup),
                 QFile::ReadOther);
        QVERIFY(computer.calls().contains("restorecon " +
                                          computer.path("run/first-run-autologin.conf")));
        QVERIFY(!computer.calls().join('\n').contains("gpasswd"));
    }

    // The whole first start: set-up is let in, makes its account, and the
    // next run makes that account the Guardian and shuts the door.
    void theFirstAccount() {
        Computer computer;
        QCOMPARE(computer.run().verdict, std::optional(Verdict::LetSetUpStart));
        QVERIFY(computer.doorOpen());

        computer.accounts.push_back(gina());
        computer.write("plasma-setup-done", {});
        computer.setUpRunning = true;
        const FirstRun::Outcome outcome = computer.run();
        QCOMPARE(outcome.verdict, std::optional(Verdict::MakeGuardian));
        QVERIFY(!outcome.failed);
        QVERIFY(!computer.doorOpen());
        QVERIFY(computer.calls().contains(guardianCall));
        QCOMPARE(computer.read("notes/decided"),
                 QStringLiteral("the first account is a Guardian\n"));

        // Nothing more, ever: not for a second administrator, and not on
        // a computer whose accounts are gone.
        const QStringList before = computer.calls();
        computer.accounts.push_back(
            {.uid = 1001, .groups = {"cy", "wheel"}, .login = "cy", .fullName = {}});
        QCOMPARE(computer.run().verdict, std::optional(Verdict::DecidedBefore));
        computer.accounts = {root(), setUpAccount()};
        QCOMPARE(computer.run().verdict, std::optional(Verdict::DecidedBefore));
        QCOMPARE(computer.calls(), before);
        QVERIFY(!computer.doorOpen());
    }

    // No note names the account, and no folder holds its name.
    void noNames() {
        Computer computer;
        computer.run();
        computer.accounts.push_back(gina());
        computer.run();
        for (const char* note : {"notes/begun", "notes/decided"}) {
            const QString words = computer.read(note);
            QVERIFY(!words.isEmpty());
            QVERIFY(!words.contains("gina", Qt::CaseInsensitive));
            QVERIFY(!words.contains("Stone"));
        }
    }

    // While set-up is in the middle of its work the door is shut and
    // nothing is decided; the next run decides.
    void setUpStillRunning() {
        Computer computer;
        computer.run();
        computer.accounts.push_back(gina());
        computer.setUpRunning = true;
        QCOMPARE(computer.run().verdict, std::optional(Verdict::SetUpStillRunning));
        QVERIFY(!computer.doorOpen());
        QVERIFY(!computer.has("notes/decided"));
        QVERIFY(!computer.calls().contains(guardianCall));

        computer.setUpRunning = false;
        QCOMPARE(computer.run().verdict, std::optional(Verdict::MakeGuardian));
        QVERIFY(computer.calls().contains(guardianCall));
    }

    // An account with no password is left as it is and not written down,
    // so a later run can still decide.
    void noPassword() {
        Computer computer;
        computer.run();
        computer.accounts.push_back(gina());
        computer.write("plasma-setup-done", {});
        computer.passwordSet = false;
        const FirstRun::Outcome outcome = computer.run();
        QCOMPARE(outcome.verdict, std::optional(Verdict::NoPassword));
        QVERIFY(!outcome.failed);
        QVERIFY(!computer.doorOpen());
        QVERIFY(!computer.has("notes/decided"));
        QVERIFY(!computer.calls().contains(guardianCall));

        computer.passwordSet = true;
        QCOMPARE(computer.run().verdict, std::optional(Verdict::MakeGuardian));
    }

    // A computer that had people before this step existed: written down
    // once, no account changed, and set-up never let in.
    void peopleBeforeFirstRun() {
        Computer computer;
        computer.accounts.push_back(gina());
        const FirstRun::Outcome outcome = computer.run();
        QCOMPARE(outcome.verdict, std::optional(Verdict::HadPeopleBefore));
        QVERIFY(!outcome.failed);
        QVERIFY(!computer.doorOpen());
        QVERIFY(!computer.has("notes/begun"));
        QCOMPARE(computer.read("notes/decided"),
                 QStringLiteral("set up before first run existed: no account was changed\n"));
        QVERIFY(!computer.calls().contains(guardianCall));
        QCOMPARE(computer.run().verdict, std::optional(Verdict::DecidedBefore));
    }

    void twoPeople() {
        Computer computer;
        computer.run();
        computer.accounts.push_back(gina());
        computer.accounts.push_back(
            {.uid = 1001, .groups = {"cy", "wheel"}, .login = "cy", .fullName = {}});
        QCOMPARE(computer.run().verdict, std::optional(Verdict::SeveralPeople));
        QVERIFY(computer.has("notes/decided"));
        QVERIFY(!computer.calls().join('\n').contains("gpasswd"));
    }

    // Only a person's account counts: not a system account, and not the
    // account for nobody, whatever groups they are in.
    void whoIsAPerson() {
        Computer computer;
        computer.accounts.push_back(
            {.uid = 999, .groups = {"daemon", "wheel"}, .login = "daemon", .fullName = {}});
        computer.accounts.push_back(
            {.uid = 65534, .groups = {"nobody"}, .login = "nobody", .fullName = {}});
        computer.accounts.push_back(
            {.uid = 60001, .groups = {"big", "wheel"}, .login = "big", .fullName = {}});
        QCOMPARE(computer.run().verdict, std::optional(Verdict::LetSetUpStart));

        computer.accounts.push_back(
            {.uid = 60000, .groups = {"last", "wheel"}, .login = "last", .fullName = {}});
        QCOMPARE(computer.run().verdict, std::optional(Verdict::MakeGuardian));
        QVERIFY(computer.calls().contains("gpasswd --add last cairn-guardian"));
    }

    // A list without root was not read: nobody is let in, nothing changes.
    void accountsUnreadable() {
        Computer computer;
        computer.accounts = {};
        const FirstRun::Outcome outcome = computer.run();
        QCOMPARE(outcome.verdict, std::optional(Verdict::AccountsUnreadable));
        QVERIFY(!computer.doorOpen());
        QVERIFY(!computer.has("notes/begun"));
        QVERIFY(!computer.has("notes/decided"));
        QVERIFY(FirstRunRule::isFailure(outcome.verdict.value_or(Verdict::MakeGuardian)));

        computer.accounts = {setUpAccount(), gina()};
        QCOMPARE(computer.run().verdict, std::optional(Verdict::AccountsUnreadable));
    }

    // A door left open by an earlier run is shut first, whatever follows.
    void theDoorIsShutFirst() {
        Computer computer;
        computer.run();
        QVERIFY(computer.doorOpen());

        computer.accounts = {};
        computer.run();
        QVERIFY(!computer.doorOpen());

        computer.accounts = {root(), setUpAccount()};
        computer.run();
        QVERIFY(computer.doorOpen());
        computer.accounts.push_back(gina());
        computer.guardians = std::nullopt;
        QCOMPARE(computer.run().verdict, std::optional(Verdict::NoGuardianGroup));
        QVERIFY(!computer.doorOpen());
    }

    void aLiveMedium() {
        const Computer computer;
        computer.write("cmdline", "BOOT_IMAGE=/images/pxeboot/vmlinuz rd.live.image quiet\n");
        QCOMPARE(computer.run().verdict, std::optional(Verdict::LiveMedium));
        QVERIFY(!computer.doorOpen());
        QVERIFY(!computer.has("notes/begun"));

        // A word that only holds the live medium's is not it.
        computer.write("cmdline", "quiet xrd.live.image rd.live.imagex\n");
        QCOMPARE(computer.run().verdict, std::optional(Verdict::LetSetUpStart));
    }

    void noSetUpAccount() {
        Computer computer;
        computer.accounts = {root()};
        QCOMPARE(computer.run().verdict, std::optional(Verdict::NoSetUpAccount));
        QVERIFY(!computer.doorOpen());
        QVERIFY(!computer.has("notes/begun"));
    }

    // gpasswd failed: nothing is written down, so the next run tries again.
    void theGroupCouldNotBeAdded() {
        Computer computer;
        computer.run();
        computer.accounts.push_back(gina());
        computer.fail("gpasswd");
        const FirstRun::Outcome outcome = computer.run();
        QCOMPARE(outcome.verdict, std::optional(Verdict::MakeGuardian));
        QVERIFY(outcome.failed);
        QVERIFY(!computer.has("notes/decided"));
    }

    // Without the note that set-up was let in, the door stays shut: the
    // account set-up made could never become a Guardian.
    void theNoteCouldNotBeWritten() {
        const Computer computer;
        QVERIFY(QDir(computer.path("notes")).removeRecursively());
        computer.write("notes", "not a folder\n");
        const FirstRun::Outcome outcome = computer.run();
        QCOMPARE(outcome.verdict, std::optional(Verdict::LetSetUpStart));
        QVERIFY(outcome.failed);
        QVERIFY(!computer.doorOpen());
    }

    // Only root runs the step, and only into a folder that is root's own.
    void notRoot() {
        Computer computer;
        computer.euid = getuid() + 1;
        const FirstRun::Outcome outcome = computer.run();
        QVERIFY(!outcome.verdict.has_value());
        QVERIFY(outcome.failed);
        QVERIFY(!computer.doorOpen());
        QVERIFY(!computer.has("notes/begun"));
    }

    void aDoorFolderOthersCanWrite() {
        const Computer computer;
        QVERIFY(QDir(computer.path(".")).mkpath("run"));
        QVERIFY(QFile::setPermissions(computer.path("run"),
                                      QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner |
                                          QFile::ReadOther | QFile::WriteOther | QFile::ExeOther));
        const FirstRun::Outcome outcome = computer.run();
        QVERIFY(!outcome.verdict.has_value());
        QVERIFY(outcome.failed);
        QVERIFY(!computer.doorOpen());
    }

    // The real group database: root's group has members or none, and a
    // name no group has gives nothing.
    void theRealGuardians() {
        const std::optional<QStringList> guardians = FirstRun::guardiansOfTheSystem();
        if (guardians) {
            QVERIFY(!guardians->contains(QString()));
        }
        QVERIFY(FirstRun::runningOnTheSystem(getuid()));
    }
};

} // namespace

QTEST_GUILESS_MAIN(FirstRunTest)
#include "tst_firstrun.moc"

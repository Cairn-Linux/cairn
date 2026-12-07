// SPDX-License-Identifier: Apache-2.0
#include "ProgramsOf.h"

#include <QDir>
#include <QFile>
#include <QTemporaryDir>
#include <QTest>

#include <unistd.h>

namespace {

// A folder laid out as /proc is: one folder for each program, with a
// status file.
class StandInProc {
public:
    void program(const QString& number, const QByteArray& status) const {
        QVERIFY(QDir(m_folder.path()).mkpath(number));
        QFile file(m_folder.filePath(number + "/status"));
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(status);
    }

    QString path() const {
        return m_folder.path();
    }

private:
    QTemporaryDir m_folder;
};

class ProgramsOfTest : public QObject {
    Q_OBJECT

private slots:
    // The test is itself a program of the account that runs it.
    void theRealList() {
        QVERIFY(ProgramsOf::anyRunning(getuid(), "/proc"));
        // No program runs as the last number an account can have.
        QVERIFY(!ProgramsOf::anyRunning(4294967294U, "/proc"));
    }

    void byRealUser() {
        const StandInProc proc;
        proc.program("1", "Name:\tsystemd\nUid:\t0\t0\t0\t0\nGid:\t0\t0\t0\t0\n");
        proc.program("812", "Name:\tkwin_wayland\nUid:\t967\t967\t967\t967\n");
        // A program that changed who it acts as counts for who started it.
        proc.program("900", "Name:\tsu\nUid:\t1000\t0\t0\t0\n");
        QVERIFY(ProgramsOf::anyRunning(967, proc.path()));
        QVERIFY(ProgramsOf::anyRunning(0, proc.path()));
        QVERIFY(ProgramsOf::anyRunning(1000, proc.path()));
        QVERIFY(!ProgramsOf::anyRunning(1001, proc.path()));
        // 96 is not 967.
        QVERIFY(!ProgramsOf::anyRunning(96, proc.path()));
    }

    // What is not a program's folder, or cannot be read, is passed over.
    void oddEntries() {
        const StandInProc proc;
        proc.program("self", "Uid:\t967\t967\t967\t967\n");
        proc.program("12x", "Uid:\t967\t967\t967\t967\n");
        proc.program("40", "Name:\tgone\n");
        proc.program("41", "Uid:\tnine\n");
        proc.program("42", "");
        QVERIFY(QDir(proc.path()).mkpath("43"));
        QVERIFY(!ProgramsOf::anyRunning(967, proc.path()));
        QVERIFY(!ProgramsOf::anyRunning(0, proc.path()));
    }

    void noSuchFolder() {
        QVERIFY(!ProgramsOf::anyRunning(0, "/nonexistent/proc"));
    }
};

} // namespace

QTEST_GUILESS_MAIN(ProgramsOfTest)
#include "tst_programsof.moc"

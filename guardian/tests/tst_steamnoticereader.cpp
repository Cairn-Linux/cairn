// SPDX-License-Identifier: Apache-2.0
#include "SteamNoticeReader.h"

#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>

#include <unistd.h>

namespace {

const QString machineId = QStringLiteral("0123456789abcdef0123456789abcdef");

bool writeFile(const QString& path, const QByteArray& bytes) {
    QFile file(path);
    return file.open(QIODevice::WriteOnly) && file.write(bytes) == bytes.size();
}

QByteArray record(int uid, const QString& message, qint64 time = 1793808120000000) {
    return QJsonDocument(QJsonObject{{"__REALTIME_TIMESTAMP", QString::number(time)},
                                     {"_UID", QString::number(uid)},
                                     {"SYSLOG_IDENTIFIER", "cairn-steam-launch"},
                                     {"MESSAGE", message}})
               .toJson(QJsonDocument::Compact) +
           '\n';
}

// A computer in a folder, with a grown-up and two children, and a stand-in
// journalctl that prints the lines set for the uid it is asked about. The
// match is journalctl's work, so a line set for one child under another's
// uid is one that got past it.
class Computer {
public:
    Computer() {
        const QDir dir(m_dir.path());
        dir.mkpath("journal/" + machineId);
        dir.mkpath("games");
        writeFile(dir.filePath("machine-id"), machineId.toLatin1() + '\n');
        writeFile(dir.filePath("journal/" + machineId + "/system.journal"), "LPKSHHRH");
        setGames("ada", {{"294530", "Freddi Fish 2"}});
        setGames("ben", {{"294530", "Freddi Fish 2"}, {"294540", "Freddi Fish 3"}});
        writeFile(dir.filePath("journalctl"),
                  "#!/bin/bash\ndir=" + m_dir.path().toUtf8() +
                      "\nprintf '%s\\n' \"$*\" >> \"$dir/asked\"\n"
                      "all=$*; uid=${all##*_UID=}; uid=${uid%% *}\n"
                      "[ -e \"$dir/fails-$uid\" ] && exit 1\n"
                      "[ ! -e \"$dir/lines-$uid\" ] || cat \"$dir/lines-$uid\"\n");
        QFile::setPermissions(dir.filePath("journalctl"),
                              QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    }

    QString path(const QString& name) const {
        return QDir(m_dir.path()).filePath(name);
    }

    void setLines(int uid, const QByteArray& lines) const {
        writeFile(path(QStringLiteral("lines-%1").arg(uid)), lines);
    }

    void setGames(const QString& login, const QList<std::pair<QString, QString>>& games) const {
        QJsonArray apps;
        for (const auto& [appId, title] : games) {
            apps.append(QJsonObject{{"title", title},
                                    {"category", "games"},
                                    {"exec", QJsonArray{"steam", "-applaunch", appId}}});
        }
        writeFile(path("games/" + login + ".json"),
                  QJsonDocument(QJsonObject{{"version", 1}, {"entries", apps}}).toJson());
    }

    QStringList asked() const {
        QFile file(path("asked"));
        return file.open(QIODevice::ReadOnly)
                   ? QString::fromUtf8(file.readAll()).split('\n', Qt::SkipEmptyParts)
                   : QStringList();
    }

    SteamNoticeReader::Setup setup() const {
        SteamNoticeReader::Setup setup;
        setup.journalctl = path("journalctl");
        setup.journalFolders = {path("journal")};
        setup.machineId = path("machine-id");
        setup.gamesFolder = path("games");
        setup.accounts = [] {
            return std::vector<Account>{
                {.uid = 1002, .groups = {"ben", "cairn-l2"}, .login = "ben", .fullName = "Ben"},
                {.uid = 1000,
                 .groups = {"guardian", "wheel", "cairn-guardian"},
                 .login = "guardian",
                 .fullName = "Guardian"},
                {.uid = 1001, .groups = {"ada", "cairn-l1"}, .login = "ada", .fullName = "Ada"}};
        };
        return setup;
    }

private:
    QTemporaryDir m_dir;
};

SteamNoticeReader::State readAll(SteamNoticeReader& reader) {
    QSignalSpy finished(&reader, &SteamNoticeReader::finished);
    reader.read();
    if (!finished.wait(60000)) {
        return SteamNoticeReader::State::Reading;
    }
    return reader.state();
}

QStringList titles(const SteamNoticeReader::ChildNotices& child) {
    QStringList shown;
    for (const SteamNotice& notice : child.notices.shown) {
        shown << notice.title;
    }
    return shown;
}

class SteamNoticeReaderTest : public QObject {
    Q_OBJECT

private slots:
    void eachChildIsReadApart() {
        const Computer computer;
        computer.setLines(1001, record(1001, "not-started 294530 licence"));
        computer.setLines(1002, record(1002, "not-started 294530 licence") +
                                    record(1002, "not-started 294540 refused 33") +
                                    record(1002, "opened 294530") + "not json\n");
        SteamNoticeReader reader(computer.setup());
        QCOMPARE(readAll(reader), SteamNoticeReader::State::Ready);
        QVERIFY(reader.recorded());
        QCOMPARE(reader.family().size(), 2U);
        QCOMPARE(reader.family()[0].child.login, QStringLiteral("ada"));
        QCOMPARE(titles(reader.family()[0]), QStringList{"Freddi Fish 2"});
        QCOMPARE(titles(reader.family()[1]), QStringList{"Freddi Fish 3"});
        const QStringList asked = computer.asked();
        QCOMPARE(asked.size(), 2);
        QCOMPARE(asked[1],
                 QStringLiteral("--quiet --no-pager --output=json "
                                "--output-fields=__REALTIME_TIMESTAMP,_UID,SYSLOG_IDENTIFIER,"
                                "MESSAGE --since=-30d --lines=200 _UID=1002 "
                                "SYSLOG_IDENTIFIER=cairn-steam-launch"));
    }

    // Lines another account wrote, a game not on the child's list, and words
    // that are no record: nothing is shown and nothing counts as a record.
    void forgedLinesShowNothing() {
        const Computer computer;
        computer.setLines(1001, record(1002, "not-started 294530 sign-in") +
                                    record(0, "not-started 294530 sign-in") +
                                    record(1001, "not-started 294530 call-this-number"));
        SteamNoticeReader reader(computer.setup());
        QCOMPARE(readAll(reader), SteamNoticeReader::State::Ready);
        QVERIFY(!reader.recorded());
        QVERIFY(reader.family()[0].notices.shown.empty());
        computer.setLines(1001, record(1001, "not-started 294540 sign-in"));
        QCOMPARE(readAll(reader), SteamNoticeReader::State::Ready);
        QVERIFY(reader.family()[0].notices.shown.empty());
        QCOMPARE(reader.family()[0].notices.notShown, 0);
    }

    // A child's file this account may not open is skipped by journalctl
    // without a word, so that child's empty list must not be believed.
    void aChildsFileThisAccountCannotRead() {
        if (geteuid() == 0) {
            QSKIP("root reads every file");
        }
        const Computer computer;
        const QString file = computer.path("journal/" + machineId + "/user-1002.journal");
        QVERIFY(writeFile(file, "LPKSHHRH"));
        QVERIFY(QFile::setPermissions(file, QFile::WriteOwner));
        computer.setLines(1001, record(1001, "not-started 294530 licence"));
        SteamNoticeReader reader(computer.setup());
        QCOMPARE(readAll(reader), SteamNoticeReader::State::Ready);
        QVERIFY(!reader.family()[0].unread);
        QCOMPARE(titles(reader.family()[0]), QStringList{"Freddi Fish 2"});
        QVERIFY(reader.family()[1].unread);
        QCOMPARE(computer.asked().size(), 1);
    }

    // One child's run that fails, or list that cannot be read, takes nothing
    // from the other child.
    void oneChildFailing() {
        const Computer computer;
        QVERIFY(writeFile(computer.path("fails-1001"), ""));
        computer.setLines(1002, record(1002, "not-started 294530 licence"));
        SteamNoticeReader reader(computer.setup());
        QCOMPARE(readAll(reader), SteamNoticeReader::State::Ready);
        QVERIFY(reader.family()[0].unread);
        QCOMPARE(titles(reader.family()[1]), QStringList{"Freddi Fish 2"});
        QVERIFY(QFile::remove(computer.path("fails-1001")));
        QVERIFY(writeFile(computer.path("games/ada.json"), "not a games file"));
        QCOMPARE(readAll(reader), SteamNoticeReader::State::Ready);
        QVERIFY(reader.family()[0].unread);
        QCOMPARE(titles(reader.family()[1]), QStringList{"Freddi Fish 2"});
    }

    void noJournalAndNoRight() {
        const Computer computer;
        SteamNoticeReader reader(computer.setup());
        const QString journal = computer.path("journal/" + machineId + "/system.journal");
        if (geteuid() != 0) {
            QVERIFY(QFile::setPermissions(journal, QFile::WriteOwner));
            QCOMPARE(readAll(reader), SteamNoticeReader::State::Unreadable);
        }
        QVERIFY(QFile::remove(journal));
        QCOMPARE(readAll(reader), SteamNoticeReader::State::Failed);
        QVERIFY(reader.family().empty());
        QVERIFY(computer.asked().isEmpty());
    }
};

} // namespace

QTEST_GUILESS_MAIN(SteamNoticeReaderTest)
#include "tst_steamnoticereader.moc"

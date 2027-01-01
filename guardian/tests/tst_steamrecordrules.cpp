// SPDX-License-Identifier: Apache-2.0
#include "SteamRecordRules.h"

#include <QFile>
#include <QJsonArray>
#include <QTest>

namespace {

using Kind = SteamRecord::Kind;
using Reason = SteamRecord::Reason;

constexpr unsigned int ben = 1002;

QJsonObject entry(const QString& message) {
    return {{"__REALTIME_TIMESTAMP", "1793808120000000"},
            {"_UID", "1002"},
            {"SYSLOG_IDENTIFIER", "cairn-steam-launch"},
            {"MESSAGE", message}};
}

std::optional<SteamRecord> read(const QString& message) {
    return SteamRecordRules::recordFrom(entry(message), ben);
}

// The trust boundary for Steam's notices: what a child's launcher writes,
// and what a child could write in its place (ADR-0065).
class SteamRecordRulesTest : public QObject {
    Q_OBJECT

private slots:
    // Every line the launcher can write, from its own fixture, is read, and
    // each reason is told from the others.
    void everyLineTheLauncherWrites() {
        QFile fixture(QStringLiteral(LAUNCHER_FIXTURES "/steam-launch-records.txt"));
        QVERIFY(fixture.open(QIODevice::ReadOnly));
        const QStringList lines =
            QString::fromUtf8(fixture.readAll()).split('\n', Qt::SkipEmptyParts);
        QCOMPARE(lines.size(), 18);
        QList<Reason> reasons;
        for (const QString& line : lines) {
            const std::optional<SteamRecord> found = read(line);
            QVERIFY2(found.has_value(), qPrintable(line));
            const SteamRecord record = found.value_or(SteamRecord{});
            QCOMPARE(record.appId, QStringLiteral("294530"));
            QCOMPARE(record.time, 1793808120000000);
            if (record.kind == Kind::NotStarted && !reasons.contains(record.reason)) {
                reasons << record.reason;
            }
        }
        QCOMPARE(reasons.size(), 15);
        const auto reads = [](const QString& line) { return read(line).value_or(SteamRecord{}); };
        QCOMPARE(reads("opened 294530").kind, Kind::Opened);
        QCOMPARE(reads("closed 294530").kind, Kind::Closed);
        QCOMPARE(reads("not-started 294530 launch-option").reason, Reason::LaunchOption);
        QCOMPARE(reads("not-started 294530 refused 33").error, std::optional<int>(33));
        QCOMPARE(reads("not-started 294530 refused").error, std::optional<int>());
    }

    // journald takes _UID from the kernel; the rest a child can choose.
    void onlyTheChildsOwnLines() {
        QVERIFY(read("opened 294530").has_value());
        QVERIFY(!SteamRecordRules::recordFrom(entry("opened 294530"), 1001).has_value());
        for (const char* uid : {"", "0", "1000", "-1", "1002 "}) {
            QJsonObject other = entry("opened 294530");
            other["_UID"] = uid;
            QVERIFY2(!SteamRecordRules::recordFrom(other, ben).has_value(), uid);
        }
        QJsonObject none = entry("opened 294530");
        none.remove("_UID");
        QVERIFY(!SteamRecordRules::recordFrom(none, ben).has_value());
        QJsonObject twice = entry("opened 294530");
        twice["_UID"] = QJsonArray{"1002", "1001"};
        QVERIFY(!SteamRecordRules::recordFrom(twice, ben).has_value());
    }

    void onlyUnderTheRecordsName() {
        for (const char* tag : {"", "cairn-launcher", "cairn-steam-launch2", "sudo"}) {
            QJsonObject other = entry("opened 294530");
            other["SYSLOG_IDENTIFIER"] = tag;
            QVERIFY2(!SteamRecordRules::recordFrom(other, ben).has_value(), tag);
        }
    }

    void anythingElseIsNoRecord_data() {
        QTest::addColumn<QString>("line");
        const QStringList lines{
            "",
            "opened",
            "opened ",
            "opened 0",
            "opened 01",
            "opened 294530 ",
            " opened 294530",
            "opened 294530\n",
            "opened 294530\nnot-started 294530 sign-in",
            "opened  294530",
            "opened 12345678901",
            "opened 294530 sign-in",
            "OPENED 294530",
            "started 294530",
            "opened \u0661\u0662",
            "not-started 294530",
            "not-started 294530 ",
            "not-started 294530 Sign-in",
            "not-started 294530 call-this-number",
            "not-started 294530 <b>licence</b>",
            "not-started 294530 licence 33",
            "not-started 294530 refused 0",
            "not-started 294530 refused 033",
            "not-started 294530 refused 1000",
            "not-started 294530 refused 33 44",
            "not-started 294530 refused -33",
            "not-started 294530 sign-in: type the computer password",
        };
        for (qsizetype i = 0; i < lines.size(); ++i) {
            QTest::addRow("%lld", static_cast<long long>(i)) << lines[i];
        }
    }

    void anythingElseIsNoRecord() {
        QFETCH(const QString, line);
        QVERIFY2(!read(line).has_value(), qPrintable(line));
    }
};

} // namespace

QTEST_GUILESS_MAIN(SteamRecordRulesTest)
#include "tst_steamrecordrules.moc"

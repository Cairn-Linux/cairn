// SPDX-License-Identifier: Apache-2.0
#include "JournalFields.h"

#include <QJsonArray>
#include <QTest>

namespace {

// Reading one entry of `journalctl -o json`: anything odd counts as no field.
class JournalFieldsTest : public QObject {
    Q_OBJECT

private slots:
    void aLineThatIsNotAnObject() {
        QVERIFY(!JournalFields::parse("[1, 2]").has_value());
        QVERIFY(!JournalFields::parse("{\"a\": ").has_value());
        QVERIFY(!JournalFields::parse("").has_value());
        QVERIFY(JournalFields::parse(R"({"MESSAGE": "x"})").has_value());
    }

    // journalctl gives a field that is there twice, or is not UTF-8, as an
    // array.
    void onlyTextIsText() {
        const QJsonObject entry{
            {"one", "x"}, {"twice", QJsonArray{"x", "y"}}, {"bytes", QJsonArray{1, 2}}, {"n", 3}};
        QCOMPARE(JournalFields::text(entry, "one"), std::optional<QString>("x"));
        for (const char* field : {"twice", "bytes", "n", "missing"}) {
            QVERIFY(!JournalFields::text(entry, field).has_value());
        }
        QVERIFY(JournalFields::fieldIs(entry, "one", "x"));
        QVERIFY(!JournalFields::fieldIs(entry, "twice", "x"));
        QVERIFY(!JournalFields::fieldIs(entry, "missing", ""));
    }

    void aNumberIsPlainDigits() {
        const auto number = [](const char* text) {
            return JournalFields::number({{"n", text}}, "n", 1000);
        };
        QCOMPARE(number("0"), std::optional<qint64>(0));
        QCOMPARE(number("1000"), std::optional<qint64>(1000));
        for (const char* text :
             {"", "1001", "-1", "+1", " 1", "1 ", "0x1", "1.0", "\u0661", "99999999999999999999"}) {
            QVERIFY2(!number(text).has_value(), text);
        }
        QCOMPARE(JournalFields::time({{"__REALTIME_TIMESTAMP", "1793808120000000"}}),
                 std::optional<qint64>(1793808120000000));
    }
};

} // namespace

QTEST_GUILESS_MAIN(JournalFieldsTest)
#include "tst_journalfields.moc"

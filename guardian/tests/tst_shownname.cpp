// SPDX-License-Identifier: Apache-2.0
#include "ShownName.h"

#include <QTest>

namespace {

// Names in Family's notices: text somebody chose, which must not hide or
// turn round the words after it.
class ShownNameTest : public QObject {
    Q_OBJECT

private slots:
    void theLoginNameIsBesideTheFullName() {
        const Account ben{.uid = 1002, .groups = {}, .login = "ben", .fullName = "Ben"};
        QCOMPARE(ShownName::of(ben), QStringLiteral("Ben"));
        QCOMPARE(ShownName::withLogin(ben), QStringLiteral("Ben (ben)"));
        const Account plain{.uid = 1002, .groups = {}, .login = "ben", .fullName = ""};
        QCOMPARE(ShownName::of(plain), QStringLiteral("ben"));
        QCOMPARE(ShownName::withLogin(plain), QStringLiteral("ben"));
        const Account same{.uid = 1002, .groups = {}, .login = "ben", .fullName = "ben"};
        QCOMPARE(ShownName::withLogin(same), QStringLiteral("ben"));
    }

    void whatCannotBeSeenIsDropped() {
        // Turns the direction of what follows; and a space of no width.
        const QString turn(QChar(0x202E));
        const QString nothing(QChar(0x200B));
        QCOMPARE(ShownName::plain(" A\nB" + turn + nothing + "C\t "), QStringLiteral("ABC"));
        QCOMPARE(ShownName::plain(turn + "\n"), QString());
        const Account hidden{.uid = 1002, .groups = {}, .login = "ben", .fullName = turn};
        QCOMPARE(ShownName::withLogin(hidden), QStringLiteral("ben"));
    }
};

} // namespace

QTEST_GUILESS_MAIN(ShownNameTest)
#include "tst_shownname.moc"

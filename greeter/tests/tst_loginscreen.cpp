// SPDX-License-Identifier: Apache-2.0
#include "FamilyModel.h"
#include "StandInFaillock.h"
#include "StandInSddm.h"

#include <QCoreApplication>
#include <QKeyEvent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QStandardItemModel>
#include <QtQuickTest/quicktest.h>

namespace {

constexpr int nameRole = Qt::UserRole + 1;
constexpr int realNameRole = Qt::UserRole + 2;

std::optional<Account> family(const QString& name) {
    static const QHash<QString, Account> accounts = {
        {"guardian",
         {.uid = 1001,
          .groups = {"guardian", "cairn-guardian"},
          .login = "guardian",
          .fullName = {}}},
        {"ada", {.uid = 1002, .groups = {"ada", "cairn-l1"}, .login = "ada", .fullName = {}}},
        {"ben", {.uid = 1003, .groups = {"ben", "cairn-l3"}, .login = "ben", .fullName = {}}},
    };
    const auto found = accounts.constFind(name);
    return found == accounts.constEnd() ? std::nullopt : std::optional<Account>(*found);
}

// Gives the theme what SDDM would: `sddm`, `userModel` and `sessionModel`,
// a family model over a table of accounts instead of the system's, and a
// folder of faillock records in place of /var/lib/faillock. And, as
// `heldKey`, the keyboard's own repeat of a held key, which a child holding
// a key down sends and TestCase.keyPress cannot mark.
class Setup : public QObject {
    Q_OBJECT

public slots:
    void qmlEngineAvailable(QQmlEngine* engine) {
        auto* users = new QStandardItemModel(engine);
        users->setItemRoleNames({{nameRole, "name"}, {realNameRole, "realName"}});
        for (const auto& [name, realName] : {std::pair{"guardian", "Test Guardian"},
                                             std::pair{"ben", "Ben"}, std::pair{"ada", "Ada"}}) {
            auto* item = new QStandardItem;
            item->setData(QString::fromLatin1(name), nameRole);
            item->setData(QString::fromLatin1(realName), realNameRole);
            users->appendRow(item);
        }
        auto* familyModel = new FamilyModel(engine);
        familyModel->setLookUp(family);
        familyModel->setSourceModel(users);

        QQmlContext* context = engine->rootContext();
        context->setContextProperty("userModel", users);
        context->setContextProperty("sddm", new StandInSddm(engine));
        context->setContextProperty("sessionModel", new StandInSessions(engine));
        context->setContextProperty("testFamily", familyModel);
        context->setContextProperty("faillock",
                                    new StandInFaillock("deny = 3\nunlock_time = 600\n", engine));
        context->setContextProperty("heldKey", this);
    }

    // One repeat of `key`, which types `text`, delivered to whatever has the
    // focus in `window`.
    void repeat(QObject* window, int key, const QString& text = QString()) {
        QKeyEvent event(QEvent::KeyPress, key, Qt::NoModifier, text, true);
        QCoreApplication::sendEvent(window, &event);
    }
};

} // namespace

QUICK_TEST_MAIN_WITH_SETUP(loginscreen, Setup)
#include "tst_loginscreen.moc"

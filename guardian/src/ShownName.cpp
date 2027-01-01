// SPDX-License-Identifier: Apache-2.0
#include "ShownName.h"

QString ShownName::plain(const QString& name) {
    QString shown;
    for (const QChar character : name) {
        const QChar::Category kind = character.category();
        if (kind != QChar::Other_Control && kind != QChar::Other_Format) {
            shown.append(character);
        }
    }
    return shown.trimmed();
}

QString ShownName::of(const Account& account) {
    const QString fullName = plain(account.fullName);
    return fullName.isEmpty() ? account.login : fullName;
}

QString ShownName::withLogin(const Account& account) {
    const QString name = of(account);
    if (name == account.login) {
        return account.login;
    }
    return tr("%1 (%2)", "an account's full name, then its login name").arg(name, account.login);
}

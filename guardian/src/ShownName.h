// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "Account.h"

#include <QCoreApplication>
#include <QString>

// Names as Family's notices show them (ADR-0054). A name is text somebody
// chose, so control and format characters, such as line breaks and bidi
// overrides, are dropped: it cannot hide or turn round the words after it.
class ShownName {
    Q_DECLARE_TR_FUNCTIONS(ShownName)

public:
    // Any name without those characters, or empty when nothing is left.
    static QString plain(const QString& name);
    // The account's full name, or its login name when it has none.
    static QString of(const Account& account);
    // The full name with the login name beside it, "Ben (ben)", or the login
    // name alone when the two are the same or there is no full name. An
    // account's owner can change the full name (ADR-0043), so a child could
    // call themselves "Mum"; only an administrator can change the login name.
    static QString withLogin(const Account& account);
};

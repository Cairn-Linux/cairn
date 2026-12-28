// SPDX-License-Identifier: Apache-2.0
#pragma once

#include "Account.h"
#include "NoticeTime.h"
#include "SteamNoticeList.h"

#include <QCoreApplication>
#include <QLocale>
#include <QString>
#include <QTimeZone>

// The sentences about games that did not start, on Family's Notices page
// (ADR-0065), whole and translatable. Every word is Family's own: from the
// journal come only the reason, Steam's error number and the time. A notice
// says what to do only where that was seen to work, and says so where it was
// not tried.
class SteamNoticeWords {
    Q_DECLARE_TR_FUNCTIONS(SteamNoticeWords)

public:
    explicit SteamNoticeWords(QTimeZone zone, const QLocale& locale = QLocale());

    // One game that did not start for this child.
    QString sentence(const Account& child, const SteamNotice& notice) const;
    // How many more there are than are shown, or empty for none.
    QString notShown(const Account& child, int count) const;
    // The child's record could not be read.
    static QString unread(const Account& child);

private:
    static QString reason(const QString& child, const SteamRecord& record);
    static QString question(const QString& child, SteamRecord::Reason asked);
    static QString refusal(const QString& child, std::optional<int> error);

    NoticeTime m_time;
};

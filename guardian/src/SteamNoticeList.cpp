// SPDX-License-Identifier: Apache-2.0
#include "SteamNoticeList.h"

#include <ranges>
#include <utility>

SteamNoticeList::SteamNoticeList(QHash<QString, QString> titles) : m_titles(std::move(titles)) {}

void SteamNoticeList::add(const SteamRecord& record) {
    if (!m_titles.contains(record.appId)) {
        return;
    }
    std::erase_if(m_last, [&record](const SteamRecord& old) { return old.appId == record.appId; });
    m_last.push_back(record);
}

SteamNoticeList::Notices SteamNoticeList::take(int most) const {
    Notices notices;
    for (const SteamRecord& record : m_last | std::views::reverse) {
        if (record.kind != SteamRecord::Kind::NotStarted) {
            continue;
        }
        if (std::cmp_equal(notices.shown.size(), most)) {
            ++notices.notShown;
            continue;
        }
        notices.shown.push_back({.title = m_titles.value(record.appId), .record = record});
    }
    return notices;
}

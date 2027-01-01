// SPDX-License-Identifier: Apache-2.0
#include "SteamNoticesPage.h"

#include "SteamNoticeWords.h"

#include <algorithm>
#include <utility>
#include <vector>

SteamNoticesPage::SteamNoticesPage(Setup setup, QObject* parent)
    : QObject(parent), m_setup(std::move(setup)),
      m_reader(new SteamNoticeReader(m_setup.reader, this)) {
    connect(m_reader, &SteamNoticeReader::finished, this, &SteamNoticesPage::read);
}

SteamNoticesPage::State SteamNoticesPage::state() const {
    return m_state;
}

QStringList SteamNoticesPage::notices() const {
    return m_notices;
}

QStringList SteamNoticesPage::remarks() const {
    return m_remarks;
}

bool SteamNoticesPage::recorded() const {
    return m_reader->recorded();
}

int SteamNoticesPage::days() const {
    return m_setup.reader.days;
}

void SteamNoticesPage::reload() {
    if (m_reader->state() == SteamNoticeReader::State::Reading) {
        return;
    }
    m_state = State::Reading;
    m_reader->read();
    emit changed();
}

void SteamNoticesPage::read() {
    m_notices.clear();
    m_remarks.clear();
    switch (m_reader->state()) {
    case SteamNoticeReader::State::Ready:
        m_state = State::Ready;
        putIntoWords();
        break;
    case SteamNoticeReader::State::Unreadable:
        m_state = State::Unreadable;
        break;
    default:
        m_state = State::Failed;
        break;
    }
    emit changed();
}

void SteamNoticesPage::putIntoWords() {
    struct Line {
        qint64 time = 0;
        QString words;
    };
    const SteamNoticeWords words(m_setup.zone);
    std::vector<Line> lines;
    for (const SteamNoticeReader::ChildNotices& child : m_reader->family()) {
        for (const SteamNotice& notice : child.notices.shown) {
            lines.push_back(
                {.time = notice.record.time, .words = words.sentence(child.child, notice)});
        }
        const QString more = child.unread ? SteamNoticeWords::unread(child.child)
                                          : words.notShown(child.child, child.notices.notShown);
        if (!more.isEmpty()) {
            m_remarks << more;
        }
    }
    std::ranges::stable_sort(lines, std::ranges::greater(), &Line::time);
    for (const Line& line : lines) {
        m_notices << line.words;
    }
}

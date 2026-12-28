// SPDX-License-Identifier: Apache-2.0
#include "SteamNoticeReader.h"

#include "GameShelf.h"
#include "JournalFields.h"
#include "JournalFolder.h"
#include "JournalRun.h"
#include "SteamRecordRules.h"

#include <QTimer>

#include <algorithm>
#include <optional>
#include <utility>

namespace {

// The titles on a child's own list, by app id, or nothing when the list
// cannot be read. A child with no list has no games.
std::optional<QHash<QString, QString>> titlesOf(const QString& folder, const Account& child) {
    const GameShelf shelf =
        GameShelf::read(QString(), GameShelf::childListPath(folder, child.login));
    if (shelf.list() == GameShelf::List::Unreadable) {
        return std::nullopt;
    }
    QHash<QString, QString> titles;
    for (const GameShelf::Game& game : shelf.games()) {
        titles.insert(game.appId, game.title);
    }
    return titles;
}

} // namespace

SteamNoticeReader::SteamNoticeReader(Setup setup, QObject* parent)
    : QObject(parent), m_setup(std::move(setup)) {}

SteamNoticeReader::State SteamNoticeReader::state() const {
    return m_state;
}

const std::vector<SteamNoticeReader::ChildNotices>& SteamNoticeReader::family() const {
    return m_family;
}

bool SteamNoticeReader::recorded() const {
    return m_recorded;
}

QStringList SteamNoticeReader::arguments(unsigned int uid) const {
    // With neither --system nor --user, journalctl reads every file it may
    // open: a child's lines are in the child's own. Two matches on different
    // fields must both hold.
    return {
        QStringLiteral("--quiet"),
        QStringLiteral("--no-pager"),
        QStringLiteral("--output=json"),
        QStringLiteral("--output-fields=__REALTIME_TIMESTAMP,_UID,SYSLOG_IDENTIFIER,MESSAGE"),
        QStringLiteral("--since=-%1d").arg(m_setup.days),
        QStringLiteral("--lines=%1").arg(m_setup.mostRecords),
        QStringLiteral("_UID=%1").arg(uid),
        QStringLiteral("SYSLOG_IDENTIFIER=") + SteamRecordRules::tag(),
    };
}

void SteamNoticeReader::read() {
    if (m_state == State::Reading) {
        return;
    }
    m_state = State::Reading;
    m_family.clear();
    m_recorded = false;
    m_next = 0;
    JournalFolder folder(m_setup.journalFolders, m_setup.machineId);
    const JournalFolder::Readable readable = folder.look();
    if (readable != JournalFolder::Readable::Yes) {
        if (readable == JournalFolder::Readable::Missing) {
            qWarning("cairn-guardian: there is no system journal to read Steam launches from.");
        }
        finishSoon(readable == JournalFolder::Readable::No ? State::Unreadable : State::Failed);
        return;
    }
    m_unreadUsers = folder.unreadUsers();
    for (const Account& account : m_setup.accounts()) {
        if (account.isCairnChild()) {
            m_family.push_back({.child = account, .notices = {}});
        }
    }
    std::ranges::sort(m_family, {}, [](const ChildNotices& one) { return one.child.uid; });
    readNextChild();
}

void SteamNoticeReader::readNextChild() {
    for (; m_next < m_family.size(); ++m_next) {
        ChildNotices& next = m_family[m_next];
        std::optional<QHash<QString, QString>> titles = titlesOf(m_setup.gamesFolder, next.child);
        if (!titles || std::ranges::find(m_unreadUsers, next.child.uid) != m_unreadUsers.end()) {
            next.unread = true;
            continue;
        }
        m_list = SteamNoticeList(*std::move(titles));
        m_run = new JournalRun(m_setup.journalctl, arguments(next.child.uid), this);
        connect(m_run, &JournalRun::line, this, &SteamNoticeReader::take);
        connect(m_run, &JournalRun::finished, this, &SteamNoticeReader::childDone);
        m_run->start();
        return;
    }
    finishSoon(State::Ready);
}

void SteamNoticeReader::take(const QByteArray& line) {
    const std::optional<QJsonObject> entry = JournalFields::parse(line);
    if (!entry) {
        return;
    }
    const std::optional<SteamRecord> record =
        SteamRecordRules::recordFrom(*entry, m_family[m_next].child.uid);
    if (record) {
        m_recorded = true;
        m_list.add(*record);
    }
}

void SteamNoticeReader::childDone(bool succeeded) {
    m_run->deleteLater();
    m_run = nullptr;
    ChildNotices& read = m_family[m_next];
    if (succeeded) {
        read.notices = m_list.take(m_setup.mostShown);
    } else {
        // The other children's still show.
        qWarning("cairn-guardian: journalctl failed for the Steam launches of account %u.",
                 read.child.uid);
        read.unread = true;
    }
    ++m_next;
    readNextChild();
}

void SteamNoticeReader::finishSoon(State state) {
    QTimer::singleShot(0, this, [this, state] {
        m_state = state;
        emit finished();
    });
}

// SPDX-License-Identifier: Apache-2.0
#include "SteamNoticeWords.h"

#include "ShownName.h"

#include <utility>

namespace {
using Reason = SteamRecord::Reason;
} // namespace

SteamNoticeWords::SteamNoticeWords(QTimeZone zone, const QLocale& locale)
    : m_time(std::move(zone), locale) {}

QString SteamNoticeWords::sentence(const Account& child, const SteamNotice& notice) const {
    // A title comes from Steam's own file for the game.
    const QString named = ShownName::plain(notice.title);
    const QString title = named.isEmpty() ? tr("A game") : named;
    return tr("%1 did not start for %2 %3, and has not started since. %4",
              "a game, a child, when, then one or more whole sentences")
        .arg(title, ShownName::withLogin(child),
             m_time.when(notice.record.time, notice.record.time),
             reason(ShownName::of(child), notice.record));
}

QString SteamNoticeWords::reason(const QString& child, const SteamRecord& record) {
    switch (record.reason) {
    case Reason::SignIn:
        // Seen to work on 2026-11-03 (ADR-0049, checks 1 and 2).
        return tr("Steam no longer accepts %1's saved sign-in. On the Games page, choose %1 and "
                  "press Open Steam for %1. Cairn asks for your computer password before it "
                  "opens; Steam's own window never needs it. Sign in there with %1's Steam "
                  "account, then press Done.")
            .arg(child);
    case Reason::NoInternet:
        return tr("Steam could not reach the internet. Check the Wi-Fi, then try the game again.");
    case Reason::Refused:
        return refusal(child, record.error);
    case Reason::Stalled:
        return tr("Steam stopped part-way while it was getting the game ready. Log %1 out and in "
                  "again, then try the game.")
            .arg(child);
    case Reason::StillWorking:
        return tr("Steam was still getting the game ready after about ten minutes, when Cairn "
                  "stopped waiting for it.");
    case Reason::NoReason:
        return tr("Nothing of the game came on the screen, and Steam did not say why.");
    default:
        return question(child, record.reason);
    }
}

QString SteamNoticeWords::question(const QString& child, Reason asked) {
    QString asks;
    switch (asked) {
    case Reason::CloudNotChecked:
        // Seen to work on 2026-10-31 (ADR-0036, "A question Steam keeps").
        return tr("Steam could not check the game's saves in Steam Cloud, most often because "
                  "there was no internet. When the internet is back, log %1 out and in again, "
                  "then try the game.")
            .arg(child);
    case Reason::LaunchOption:
        // Seen to work in December 2026 (ADR-0049).
        return tr("Steam asks which way to start the game, such as the game itself or its "
                  "editor. On the Games page, choose %1 and press Open Steam for %1. Start the "
                  "game there, choose, and tick \"Always use this option\". Then quit the game "
                  "and press Done.")
            .arg(child);
    case Reason::OtherSession:
        return tr("Steam says %1's Steam account is playing on another computer.").arg(child);
    case Reason::CloudConflict:
        asks = tr("Steam found two different saves for the game, one on this computer and one in "
                  "Steam Cloud, and asks which to keep.");
        break;
    case Reason::CloudPending:
        asks = tr("Steam says the save from the last time the game was played is not in Steam "
                  "Cloud yet, and asks what to do.");
        break;
    case Reason::Licence:
        asks = tr("Steam asks a grown-up to read and accept the game's licence.");
        break;
    case Reason::Notice:
        asks = tr("Steam has something to say about the game first, often about a game "
                  "controller.");
        break;
    case Reason::InstallScript:
        asks = tr("A step that sets the game up failed, and Steam asks whether to go on.");
        break;
    default:
        asks = tr("Steam asks something about the game, in a window a child's screen does not "
                  "show.");
        break;
    }
    return tr("%1 To see it, go to the Games page, choose %2 and press Open Steam for %2, then "
              "start the game there. Answering this one has not been tried yet, so the game may "
              "still not start for %2.",
              "a whole sentence about what Steam asks, then a child's name")
        .arg(asks, child);
}

QString SteamNoticeWords::refusal(const QString& child, std::optional<int> error) {
    if (!error) {
        return tr("Steam would not start it.");
    }
    switch (*error) {
    case 12:
        return tr("There is not enough free space on this computer's disk for it.");
    case 18:
        return tr("Steam says the game is not installed for %1.").arg(child);
    case 33:
        return tr("Someone else in the family was playing it. Steam lets one person at a time "
                  "play a game your family owns once. Try it again when they have stopped.");
    case 45:
        return tr("The parental controls on %1's Steam account do not allow it.").arg(child);
    default:
        return tr("Steam would not start it, and gave error number %1.").arg(*error);
    }
}

QString SteamNoticeWords::notShown(const Account& child, int count) const {
    if (count <= 0) {
        return {};
    }
    if (count == 1) {
        return tr("One more game did not start for %1.").arg(ShownName::withLogin(child));
    }
    return tr("%1 more games did not start for %2.")
        .arg(m_time.number(count), ShownName::withLogin(child));
}

QString SteamNoticeWords::unread(const Account& child) {
    return tr("Family could not read the record of %1's games.").arg(ShownName::withLogin(child));
}

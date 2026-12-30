// SPDX-License-Identifier: Apache-2.0
#include "SteamJournalNote.h"

#include "SteamRefusal.h"

namespace {
// `sentence`, and `next` after it when there is one.
QString followedBy(const QString& sentence, const QString& next) {
    return next.isEmpty() ? sentence : sentence + QLatin1Char(' ') + next;
}
} // namespace

QString SteamJournalNote::of(const QString& title, const Said& said) {
    if (said.signInRefused) {
        return QStringLiteral("Steam could not sign in, so %1 did not start. Log the child out, "
                              "then open Steam for them from your own login and sign in again.")
            .arg(title);
    }
    if (said.signIn == SteamSignIn::Now::NoConnection) {
        return QStringLiteral("Steam could not reach the internet, so %1 did not start.")
            .arg(title);
    }
    const QString asks = said.question ? SteamQuestion::sentence(*said.question) : QString();
    if (said.lastStep == SteamLaunchLog::Step::WaitingForAnswer && said.offline) {
        if (said.question == SteamQuestion::Kind::CloudNotChecked) {
            return QStringLiteral("Steam could not reach the internet to check the cloud saves "
                                  "for %1, so the game did not start. Steam is waiting for an "
                                  "answer about it on a window the kiosk hides.")
                .arg(title);
        }
        return followedBy(QStringLiteral("Steam could not reach the internet, and is waiting for "
                                         "an answer about %1 on a window the kiosk hides.")
                              .arg(title),
                          asks);
    }
    if (said.lastStep == SteamLaunchLog::Step::WaitingForAnswer) {
        const QString waiting = followedBy(
            QStringLiteral("Steam is waiting for an answer about %1 on a window the kiosk hides.")
                .arg(title),
            asks);
        return said.logOutFreesHeldGame
                   ? followedBy(waiting, QStringLiteral("Log the child out and back in, then try "
                                                        "it again."))
                   : waiting;
    }
    if (said.lastStep == SteamLaunchLog::Step::Refused) {
        if (!said.refusal) {
            return QStringLiteral("Steam refused to start %1.").arg(title);
        }
        return followedBy(QStringLiteral("Steam refused to start %1 (Steam error %2).")
                              .arg(title, QString::number(*said.refusal)),
                          SteamRefusal::sentence(*said.refusal));
    }
    if (said.lastStep == SteamLaunchLog::Step::Working && said.stallNote.isEmpty()) {
        return QStringLiteral("Steam was still getting %1 ready when the launcher stopped waiting "
                              "for it.")
            .arg(title);
    }
    return said.stallNote;
}

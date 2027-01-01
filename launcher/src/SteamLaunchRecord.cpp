// SPDX-License-Identifier: Apache-2.0
#include "SteamLaunchRecord.h"

#include <QDebug>
#include <QProcess>

namespace {

QString questionWord(SteamQuestion::Kind kind) {
    switch (kind) {
    case SteamQuestion::Kind::CloudNotChecked:
        return QStringLiteral("cloud-not-checked");
    case SteamQuestion::Kind::CloudConflict:
        return QStringLiteral("cloud-conflict");
    case SteamQuestion::Kind::CloudPending:
        return QStringLiteral("cloud-pending");
    case SteamQuestion::Kind::Licence:
        return QStringLiteral("licence");
    case SteamQuestion::Kind::LaunchOption:
        return QStringLiteral("launch-option");
    case SteamQuestion::Kind::Notice:
        return QStringLiteral("notice");
    case SteamQuestion::Kind::OtherSession:
        return QStringLiteral("other-session");
    case SteamQuestion::Kind::InstallScriptFailed:
        return QStringLiteral("install-script");
    case SteamQuestion::Kind::Shaders:
    case SteamQuestion::Kind::Other:
        break;
    }
    return QStringLiteral("question");
}

// In SteamJournalNote's order, so the two never give a different reason.
QString reasonOf(const SteamJournalNote::Said& said) {
    if (said.signInRefused) {
        return QStringLiteral("sign-in");
    }
    if (said.signIn == SteamSignIn::Now::NoConnection) {
        return QStringLiteral("no-internet");
    }
    if (said.lastStep == SteamLaunchLog::Step::WaitingForAnswer) {
        return questionWord(said.question.value_or(SteamQuestion::Kind::Other));
    }
    if (said.lastStep == SteamLaunchLog::Step::Refused) {
        return said.refusal ? QStringLiteral("refused %1").arg(*said.refusal)
                            : QStringLiteral("refused");
    }
    if (!said.stallNote.isEmpty()) {
        return QStringLiteral("stalled");
    }
    if (said.lastStep == SteamLaunchLog::Step::Working) {
        return QStringLiteral("still-working");
    }
    return QStringLiteral("no-reason");
}

} // namespace

QString SteamLaunchRecord::tag() {
    return QStringLiteral("cairn-steam-launch");
}

QString SteamLaunchRecord::opened(const QString& appId) {
    return QStringLiteral("opened ") + appId;
}

QString SteamLaunchRecord::closed(const QString& appId) {
    return QStringLiteral("closed ") + appId;
}

QString SteamLaunchRecord::notStarted(const QString& appId, const SteamJournalNote::Said& said) {
    return QStringLiteral("not-started ") + appId + QLatin1Char(' ') + reasonOf(said);
}

void SteamLaunchRecord::write(const QString& program, const QString& line) {
    if (!QProcess::startDetached(program,
                                 {QStringLiteral("--tag"), tag(), QStringLiteral("--"), line})) {
        qWarning().noquote() << QStringLiteral("Could not write \"%1\" to the journal, so Family "
                                               "will not show it.")
                                    .arg(line);
    }
}

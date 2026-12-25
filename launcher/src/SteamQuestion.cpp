// SPDX-License-Identifier: Apache-2.0
#include "SteamQuestion.h"

std::optional<SteamQuestion::Kind> SteamQuestion::askedIn(const QByteArray& line) {
    const QByteArray before = " : LaunchApp waiting for user response to ";
    const qsizetype at = line.indexOf(before);
    if (at < 0) {
        return std::nullopt;
    }
    const QByteArray asked = line.mid(at + before.size());
    if (asked.startsWith("SynchronizingCloud \"syncfailed\"")) {
        return Kind::CloudNotChecked;
    }
    if (asked.startsWith("SynchronizingCloud \"cloudconflict\"")) {
        return Kind::CloudConflict;
    }
    if (asked.startsWith("SynchronizingCloud \"pendingcloudsessions\"")) {
        return Kind::CloudPending;
    }
    // The step's name ends at the space before its detail.
    const QByteArray step = asked.left(asked.indexOf(' '));
    if (step == "ShowEula") {
        return Kind::Licence;
    }
    if (step == "ShowLaunchOption") {
        return Kind::LaunchOption;
    }
    if (step == "ShowInterstitials") {
        return Kind::Notice;
    }
    if (step == "KickingOtherSession") {
        return Kind::OtherSession;
    }
    if (step == "RunningInstallScript") {
        return Kind::InstallScriptFailed;
    }
    if (step == "ProcessingShaderCache") {
        return Kind::Shaders;
    }
    return Kind::Other;
}

bool SteamQuestion::endsByItself(Kind kind) {
    return kind == Kind::Shaders;
}

QString SteamQuestion::sentence(Kind kind) {
    switch (kind) {
    case Kind::CloudNotChecked:
        return QStringLiteral("It could not check the game's cloud saves.");
    case Kind::CloudConflict:
        return QStringLiteral("It asks which of the game's saves to keep: the ones on this "
                              "computer or the ones in Steam Cloud.");
    case Kind::CloudPending:
        return QStringLiteral("It says the save from the last time the game was played is not in "
                              "Steam Cloud yet.");
    case Kind::Licence:
        return QStringLiteral("It asks someone to accept the game's licence.");
    case Kind::LaunchOption:
        return QStringLiteral("It asks which of the game's launch options to use.");
    case Kind::Notice:
        return QStringLiteral("It shows a notice about the game first, such as one about game "
                              "controllers.");
    case Kind::OtherSession:
        return QStringLiteral("It says the same Steam account is playing on another computer.");
    case Kind::InstallScriptFailed:
        return QStringLiteral("It says a step that sets the game up failed, and asks whether to "
                              "go on.");
    case Kind::Shaders:
    case Kind::Other:
        break;
    }
    return {};
}

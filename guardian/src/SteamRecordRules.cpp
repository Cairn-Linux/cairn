// SPDX-License-Identifier: Apache-2.0
#include "SteamRecordRules.h"

#include "JournalFields.h"

#include <QHash>
#include <QRegularExpression>

#include <limits>

namespace {

using Kind = SteamRecord::Kind;
using Reason = SteamRecord::Reason;

std::optional<Reason> reasonFor(const QString& word) {
    static const QHash<QString, Reason> reasons{
        {QStringLiteral("sign-in"), Reason::SignIn},
        {QStringLiteral("no-internet"), Reason::NoInternet},
        {QStringLiteral("cloud-not-checked"), Reason::CloudNotChecked},
        {QStringLiteral("cloud-conflict"), Reason::CloudConflict},
        {QStringLiteral("cloud-pending"), Reason::CloudPending},
        {QStringLiteral("licence"), Reason::Licence},
        {QStringLiteral("launch-option"), Reason::LaunchOption},
        {QStringLiteral("notice"), Reason::Notice},
        {QStringLiteral("other-session"), Reason::OtherSession},
        {QStringLiteral("install-script"), Reason::InstallScript},
        {QStringLiteral("question"), Reason::Question},
        {QStringLiteral("refused"), Reason::Refused},
        {QStringLiteral("stalled"), Reason::Stalled},
        {QStringLiteral("still-working"), Reason::StillWorking},
        {QStringLiteral("no-reason"), Reason::NoReason},
    };
    const auto found = reasons.constFind(word);
    return found == reasons.cend() ? std::nullopt : std::optional<Reason>(*found);
}

} // namespace

QString SteamRecordRules::tag() {
    return QStringLiteral("cairn-steam-launch");
}

std::optional<SteamRecord> SteamRecordRules::recordFrom(const QJsonObject& entry,
                                                        unsigned int uid) {
    // Steam's app ids are 32-bit numbers, and its error numbers have two
    // digits today. A longer number, such as a Steam account's, is no record.
    static const QRegularExpression line(QStringLiteral(
        "\\A(?:(opened|closed) ([1-9][0-9]{0,9})|"
        "not-started ([1-9][0-9]{0,9}) ([a-z]+(?:-[a-z]+)*)(?: ([1-9][0-9]{0,2}))?)\\z"));
    const std::optional<qint64> when = JournalFields::time(entry);
    const std::optional<qint64> writer = JournalFields::number(
        entry, QStringLiteral("_UID"), std::numeric_limits<unsigned int>::max());
    const std::optional<QString> message = JournalFields::text(entry, QStringLiteral("MESSAGE"));
    if (!when || writer != qint64{uid} || !message ||
        !JournalFields::fieldIs(entry, QStringLiteral("SYSLOG_IDENTIFIER"), tag())) {
        return std::nullopt;
    }
    const QRegularExpressionMatch match = line.match(*message);
    if (!match.hasMatch()) {
        return std::nullopt;
    }
    SteamRecord record;
    record.time = *when;
    if (match.hasCaptured(1)) {
        record.kind = match.captured(1) == QLatin1String("opened") ? Kind::Opened : Kind::Closed;
        record.appId = match.captured(2);
        return record;
    }
    const std::optional<Reason> reason = reasonFor(match.captured(4));
    // Only a refusal has a number.
    if (!reason || (match.hasCaptured(5) && *reason != Reason::Refused)) {
        return std::nullopt;
    }
    record.kind = Kind::NotStarted;
    record.appId = match.captured(3);
    record.reason = *reason;
    if (match.hasCaptured(5)) {
        record.error = match.captured(5).toInt();
    }
    return record;
}

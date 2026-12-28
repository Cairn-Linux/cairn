// SPDX-License-Identifier: Apache-2.0
#include "JournalFields.h"

#include <QJsonDocument>
#include <QJsonValue>

#include <limits>

std::optional<QJsonObject> JournalFields::parse(const QByteArray& line) {
    const QJsonDocument document = QJsonDocument::fromJson(line);
    if (!document.isObject()) {
        return std::nullopt;
    }
    return document.object();
}

std::optional<QString> JournalFields::text(const QJsonObject& entry, const QString& field) {
    const QJsonValue value = entry.value(field);
    if (!value.isString()) {
        return std::nullopt;
    }
    return value.toString();
}

std::optional<qint64> JournalFields::number(const QJsonObject& entry, const QString& field,
                                            qint64 max) {
    const std::optional<QString> value = text(entry, field);
    if (!value || value->isEmpty() || value->size() > 19) {
        return std::nullopt;
    }
    for (const QChar c : *value) {
        if (c < QLatin1Char('0') || c > QLatin1Char('9')) {
            return std::nullopt;
        }
    }
    bool ok = false;
    const qint64 result = value->toLongLong(&ok);
    if (!ok || result > max) {
        return std::nullopt;
    }
    return result;
}

std::optional<qint64> JournalFields::time(const QJsonObject& entry) {
    return number(entry, QStringLiteral("__REALTIME_TIMESTAMP"),
                  std::numeric_limits<qint64>::max());
}

bool JournalFields::fieldIs(const QJsonObject& entry, const QString& field, const QString& value) {
    return text(entry, field) == value;
}

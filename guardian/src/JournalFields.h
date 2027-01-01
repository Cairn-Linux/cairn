// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <QByteArray>
#include <QJsonObject>
#include <QString>

#include <optional>

// The fields of one entry of `journalctl -o json`, read so that nothing odd
// in an entry reads as something else (ADR-0054). Every page that believes
// something from the journal reads it through these.
namespace JournalFields {

// One line of journalctl's output as an object; nothing when it is not one.
std::optional<QJsonObject> parse(const QByteArray& line);

// A field as text. journalctl gives a field that is not UTF-8, or that is
// in the entry twice, as an array, which counts as no field.
std::optional<QString> text(const QJsonObject& entry, const QString& field);

// A field of plain digits, as journald writes numbers, and no bigger than
// max.
std::optional<qint64> number(const QJsonObject& entry, const QString& field, qint64 max);

// When journald took the entry, in microseconds since 1970.
std::optional<qint64> time(const QJsonObject& entry);

bool fieldIs(const QJsonObject& entry, const QString& field, const QString& value);

} // namespace JournalFields

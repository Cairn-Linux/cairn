// SPDX-License-Identifier: Apache-2.0
#include "PasswordLock.h"

#include <shadow.h>
#include <vector>

namespace {

// Enough for any line of /etc/shadow on a family computer.
constexpr std::size_t lookUpBufferSize = 16384;

// The first character of the account's password field, or 0 for an empty
// one. Nothing when the entry cannot be read.
std::optional<char> firstOfField(const QString& login) {
    const QByteArray name = login.toLocal8Bit();
    spwd entry{};
    spwd* found = nullptr;
    std::vector<char> buffer(lookUpBufferSize);
    if (name.isEmpty() ||
        getspnam_r(name.constData(), &entry, buffer.data(), buffer.size(), &found) != 0 ||
        found == nullptr || found->sp_pwdp == nullptr) {
        return std::nullopt;
    }
    return found->sp_pwdp[0];
}

} // namespace

std::optional<bool> PasswordLock::isLocked(const QString& login) {
    const std::optional<char> first = firstOfField(login);
    if (!first) {
        return std::nullopt;
    }
    // passwd --lock puts a "!" before the hash, and useradd gives a new
    // account "!!", so no password can match either.
    return *first == '!';
}

std::optional<bool> PasswordLock::isSet(const QString& login) {
    const std::optional<char> first = firstOfField(login);
    if (!first) {
        return std::nullopt;
    }
    // Every hash crypt makes starts with "$". A locked one starts with
    // "!", a field no password can match is "*", and an empty field is no
    // password at all.
    return *first == '$';
}

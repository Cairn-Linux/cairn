// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <QString>

// Whether any program is running as one account, read from the kernel's
// list of programs. The first-run step asks it about Plasma Setup's
// account before it decides anything (ADR-0062).
namespace ProgramsOf {

// True when a program's real user is `uid`. `proc` is /proc, or a test's
// own folder laid out the same way: a folder for each program, named by
// its number, with the "Uid:" line in its `status` file.
bool anyRunning(unsigned int uid, const QString& proc);

} // namespace ProgramsOf

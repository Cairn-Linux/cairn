// SPDX-License-Identifier: Apache-2.0
#include "FirstRun.h"
#include "FirstRunRule.h"

#include <QCoreApplication>

#include <cstdio>
#include <cstdlib>

// cairn-first-run (ADR-0062). systemd runs it, as root, before every start
// of the login screen and when KDE Plasma Setup says it is done. It prints
// one line, which its unit sends to the journal: journalctl -t
// cairn-first-run. The line never names an account.
int main(int argc, char* argv[]) {
    const QCoreApplication application(argc, argv);

    const FirstRun::Outcome outcome = FirstRun(FirstRun::Setup{}).run();
    QString line = outcome.verdict
                       ? FirstRunRule::sentence(*outcome.verdict)
                       : QStringLiteral("could not shut the temporary login file: nothing read");
    if (outcome.verdict && outcome.failed) {
        line += QStringLiteral(" (could not be carried out)");
    }
    std::fprintf(stdout, "%s\n", line.toUtf8().constData());
    std::fflush(stdout);

    const bool failed =
        outcome.failed || !outcome.verdict || FirstRunRule::isFailure(*outcome.verdict);
    return failed ? EXIT_FAILURE : EXIT_SUCCESS;
}

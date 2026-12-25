// SPDX-License-Identifier: Apache-2.0
#include "SteamJournalNote.h"

#include <QTest>

namespace {

using Kind = SteamQuestion::Kind;
using SignIn = SteamSignIn::Now;
using Step = SteamLaunchLog::Step;

QString pajamaSam2() {
    return QStringLiteral("Pajama Sam 2");
}

// A sentence SteamStall might give, standing in for any of its own.
QString aStallNote() {
    return QStringLiteral("Steam stopped getting Pajama Sam 2 ready, so it did not start.");
}

// The journal's sentence for a Steam game that put nothing on the screen:
// the reason first, and a grown-up's next step where one is known. What
// Steam's logs must say for each is tst_steamgamewait's to test.
class SteamJournalNoteTest : public QObject {
    Q_OBJECT

private slots:
    // Nothing else helps until a grown-up signs Steam in again, so a refused
    // sign-in comes before a question, a refusal and a stall (ADR-0049).
    void aRefusedSignInComesFirst() {
        const QString note = SteamJournalNote::of(pajamaSam2(), {.signInRefused = true,
                                                                 .lastStep = Step::WaitingForAnswer,
                                                                 .logOutFreesHeldGame = true,
                                                                 .stallNote = aStallNote()});
        QCOMPARE(note, QStringLiteral("Steam could not sign in, so Pajama Sam 2 did not start. "
                                      "Log the child out, then open Steam for them from your "
                                      "own login and sign in again."));
    }

    void aSteamThatCannotReachItsServersSaysSo() {
        const QString note = SteamJournalNote::of(
            pajamaSam2(), {.signIn = SignIn::NoConnection, .stallNote = aStallNote()});
        QCOMPARE(note, QStringLiteral("Steam could not reach the internet, so Pajama Sam 2 did not "
                                      "start."));
    }

    void aQuestionOnAHiddenWindowSaysSteamIsWaiting() {
        const QString note = SteamJournalNote::of(
            pajamaSam2(), {.lastStep = Step::WaitingForAnswer, .stallNote = {}});
        QCOMPARE(note, QStringLiteral("Steam is waiting for an answer about Pajama Sam 2 on a "
                                      "window the kiosk hides."));
    }

    // What Steam asks comes after that it asks, for a question the launcher
    // has words for (SteamQuestion).
    void aKnownQuestionSaysWhatSteamAsks() {
        const QString note = SteamJournalNote::of(
            pajamaSam2(),
            {.lastStep = Step::WaitingForAnswer, .question = Kind::Licence, .stallNote = {}});
        QCOMPARE(note, QStringLiteral("Steam is waiting for an answer about Pajama Sam 2 on a "
                                      "window the kiosk hides. It asks someone to accept the "
                                      "game's licence."));
        QCOMPARE(SteamJournalNote::of(pajamaSam2(), {.lastStep = Step::WaitingForAnswer,
                                                     .question = Kind::Other,
                                                     .stallNote = {}}),
                 QStringLiteral("Steam is waiting for an answer about Pajama Sam 2 on a window "
                                "the kiosk hides."));
    }

    // Offline, Steam took the tap and asked about the game's cloud saves on
    // a window the kiosk hides (#274). The internet is the reason, so it
    // comes first; the question is where the game is held.
    void anOfflineCloudQuestionNamesTheInternetFirst() {
        const QString note = SteamJournalNote::of(pajamaSam2(), {.offline = true,
                                                                 .lastStep = Step::WaitingForAnswer,
                                                                 .question = Kind::CloudNotChecked,
                                                                 .stallNote = {}});
        QCOMPARE(note, QStringLiteral("Steam could not reach the internet to check the cloud saves "
                                      "for Pajama Sam 2, so the game did not start. Steam is "
                                      "waiting for an answer about it on a window the kiosk "
                                      "hides."));
    }

    // Another question asked while offline: both facts, and no claim that
    // the internet caused it (#274).
    void anOfflineQuestionSaysBoth() {
        const QString note = SteamJournalNote::of(
            pajamaSam2(), {.offline = true, .lastStep = Step::WaitingForAnswer, .stallNote = {}});
        const QString both =
            QStringLiteral("Steam could not reach the internet, and is waiting for an answer "
                           "about Pajama Sam 2 on a window the kiosk hides.");
        QCOMPARE(note, both);
        QCOMPARE(SteamJournalNote::of(pajamaSam2(), {.offline = true,
                                                     .lastStep = Step::WaitingForAnswer,
                                                     .question = Kind::LaunchOption,
                                                     .stallNote = {}}),
                 both + QStringLiteral(" It asks which of the game's launch options to use."));
    }

    // Being offline adds nothing when Steam refused to start the game, or
    // is still working on it.
    void beingOfflineAloneAddsNothing() {
        QCOMPARE(SteamJournalNote::of(
                     pajamaSam2(), {.offline = true, .lastStep = Step::Refused, .stallNote = {}}),
                 QStringLiteral("Steam refused to start Pajama Sam 2."));
        QCOMPARE(SteamJournalNote::of(
                     pajamaSam2(), {.offline = true, .lastStep = Step::Working, .stallNote = {}}),
                 QStringLiteral("Steam was still getting Pajama Sam 2 ready when the launcher "
                                "stopped waiting for it."));
    }

    // The cloud question, once Steam has signed in again (#211).
    void aQuestionThatLoggingOutFreesSaysWhatToDo() {
        const QString note =
            SteamJournalNote::of(pajamaSam2(), {
                                                   .lastStep = Step::WaitingForAnswer,
                                                   .question = Kind::CloudNotChecked,
                                                   .logOutFreesHeldGame = true,
                                                   .stallNote = {},
                                               });
        QCOMPARE(note, QStringLiteral("Steam is waiting for an answer about Pajama Sam 2 on a "
                                      "window the kiosk hides. It could not check the game's "
                                      "cloud saves. Log the child out and back in, then try it "
                                      "again."));
    }

    void aRefusalToStartSaysSo() {
        const QString note = SteamJournalNote::of(
            pajamaSam2(), {.lastStep = Step::Refused, .stallNote = aStallNote()});
        QCOMPARE(note, QStringLiteral("Steam refused to start Pajama Sam 2."));
    }

    // With its number, and what that means when the launcher knows
    // (SteamRefusal).
    void aRefusalNamesItsNumber() {
        QCOMPARE(SteamJournalNote::of(pajamaSam2(),
                                      {.lastStep = Step::Refused, .refusal = 33, .stallNote = {}}),
                 QStringLiteral("Steam refused to start Pajama Sam 2 (Steam error 33). Someone "
                                "else in the family is playing it."));
        QCOMPARE(SteamJournalNote::of(pajamaSam2(),
                                      {.lastStep = Step::Refused, .refusal = 28, .stallNote = {}}),
                 QStringLiteral("Steam refused to start Pajama Sam 2 (Steam error 28)."));
        // A title is only ever a title, whatever it holds.
        QCOMPARE(SteamJournalNote::of(QStringLiteral("100%2 Fun"),
                                      {.lastStep = Step::Refused, .refusal = 28, .stallNote = {}}),
                 QStringLiteral("Steam refused to start 100%2 Fun (Steam error 28)."));
    }

    // The wait reached its limit with Steam still at work, as on a long
    // download, or on a game's shaders. Not when Steam stopped part-way.
    void aSteamStillAtWorkSaysSo() {
        QCOMPARE(SteamJournalNote::of(pajamaSam2(), {.lastStep = Step::Working, .stallNote = {}}),
                 QStringLiteral("Steam was still getting Pajama Sam 2 ready when the launcher "
                                "stopped waiting for it."));
        QCOMPARE(SteamJournalNote::of(pajamaSam2(),
                                      {.lastStep = Step::Working, .stallNote = aStallNote()}),
                 aStallNote());
    }

    // With no other reason, a stall's own sentence (#206), or nothing.
    void otherwiseTheStallSays() {
        QCOMPARE(SteamJournalNote::of(pajamaSam2(), {.stallNote = aStallNote()}), aStallNote());
        QCOMPARE(SteamJournalNote::of(pajamaSam2(), {.stallNote = {}}), QString());
    }
};

} // namespace

QTEST_GUILESS_MAIN(SteamJournalNoteTest)
#include "tst_steamjournalnote.moc"

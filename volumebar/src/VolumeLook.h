// SPDX-License-Identifier: Apache-2.0
#pragma once

#include <QByteArray>
#include <QObject>
#include <QQmlEngine>
#include <QTimer>

// Decides what the volume bar shows after a volume key (ADR-0064, #171).
// On the kids' laptop a child's speaker was saved muted, and nothing on the
// screen said so. Each press shows the bar for about two seconds, at 0% and
// at 100% too, so the child sees the key worked.
//
// The answer is wpctl's own line, read by VolumeReading. This class only
// turns it into what a child sees: how loud, whether the sound is off, and
// whether the sound could be read at all.
class VolumeLook : public QObject {
    Q_OBJECT
    QML_ELEMENT
    // Whether the bar is on the screen.
    Q_PROPERTY(bool shown READ shown NOTIFY lookChanged)
    // Whether the last answer could be read. When it could not, the level is
    // 0 and the sound is not muted.
    Q_PROPERTY(bool known READ known NOTIFY lookChanged)
    // How loud, from 0 to 100.
    Q_PROPERTY(int level READ level NOTIFY lookChanged)
    Q_PROPERTY(bool muted READ muted NOTIFY lookChanged)
    // Whether no sound comes out: muted, at 0%, or not known. The speaker
    // then has no waves, so its drawing never says the sound is on when the
    // child hears nothing.
    Q_PROPERTY(bool silent READ silent NOTIFY lookChanged)
    // How long each press shows the bar. Tests make it shorter.
    Q_PROPERTY(int showMilliseconds READ showMilliseconds WRITE setShowMilliseconds NOTIFY
                   showMillisecondsChanged)

public:
    explicit VolumeLook(QObject* parent = nullptr);

    bool shown() const;
    bool known() const;
    int level() const;
    bool muted() const;
    bool silent() const;
    int showMilliseconds() const;
    void setShowMilliseconds(int milliseconds);

    // One press: wpctl's answer, as VolumeKeyWatch heard it. The bar shows,
    // or stays up for another showMilliseconds.
    Q_INVOKABLE void show(const QByteArray& answer);

signals:
    void lookChanged();
    void showMillisecondsChanged();

private:
    void hide();

    QTimer m_timer;
    bool m_shown = false;
    bool m_known = false;
    int m_level = 0;
    bool m_muted = false;
};

// SPDX-License-Identifier: Apache-2.0
#include <QCoreApplication>
#include <QKeyEvent>
#include <QObject>
#include <QPointingDevice>
#include <QQmlContext>
#include <QQmlEngine>
#include <QWheelEvent>
#include <QWindow>
#include <QtQuickTest/quicktest.h>

namespace {

// Gives the tests the folder CMake put a stand-in game picture in, as the
// picture step's folder holds one for each game (ADR-0047). And, as
// `heldKey`, the keyboard's own repeat of a held key, which a child holding
// a key down sends and TestCase.keyPress cannot mark. And, as `wayland`,
// wheel events as Qt's Wayland platform makes them under labwc, which
// TestCase.mouseWheel cannot: seen headless with Qt 6.11.2 and labwc 0.20.2
// on 2026-12-11.
class Setup : public QObject {
    Q_OBJECT

public slots:
    void qmlEngineAvailable(QQmlEngine* engine) {
        engine->rootContext()->setContextProperty(QStringLiteral("standInPictures"),
                                                  QStringLiteral(STAND_IN_PICTURES));
        engine->rootContext()->setContextProperty(QStringLiteral("heldKey"), this);
        engine->rootContext()->setContextProperty(QStringLiteral("wayland"), this);
    }

    // One repeat of `key`, delivered to whatever has the focus in `window`.
    void repeat(QObject* window, int key) {
        QKeyEvent event(QEvent::KeyPress, key, Qt::NoModifier, QString(), true);
        QCoreApplication::sendEvent(window, &event);
    }

    // Two fingers moved `pixels` on a touchpad, at (x, y) in `window`: one
    // event of a gesture in `phase`. The angle is twelve times the pixels,
    // as Qt on Wayland makes it.
    void fingers(QObject* window, qreal x, qreal y, int pixels, int phase) {
        send(window, QPointF(x, y), QPoint(0, pixels), QPoint(0, pixels * 12),
             static_cast<Qt::ScrollPhase>(phase), Qt::MouseEventSynthesizedBySystem);
    }

    // A mouse wheel turned by `angle` at (x, y) in `window`: a notch is 120.
    void wheel(QObject* window, qreal x, qreal y, int angle) {
        send(window, QPointF(x, y), QPoint(), QPoint(0, angle), Qt::NoScrollPhase,
             Qt::MouseEventNotSynthesized);
    }

private:
    void send(QObject* window, QPointF position, QPoint pixelDelta, QPoint angleDelta,
              Qt::ScrollPhase phase, Qt::MouseEventSource source) {
        auto* target = qobject_cast<QWindow*>(window);
        if (target == nullptr) {
            return;
        }
        QWheelEvent event(position, target->mapToGlobal(position), pixelDelta, angleDelta,
                          Qt::NoButton, Qt::NoModifier, phase, false, source, &m_touchpad);
        event.setTimestamp(++m_timestamp);
        QCoreApplication::sendEvent(target, &event);
    }

    // Qt on Wayland names every wheel event this device's, a mouse wheel's
    // too.
    QPointingDevice m_touchpad{QStringLiteral("touchpad"),
                               1,
                               QInputDevice::DeviceType::TouchPad,
                               QPointingDevice::PointerType::Finger,
                               QInputDevice::Capability::Position |
                                   QInputDevice::Capability::Scroll,
                               5,
                               0};
    quint64 m_timestamp = 0;
};

} // namespace

QUICK_TEST_MAIN_WITH_SETUP(launcher, Setup)
#include "tst_navigation.moc"

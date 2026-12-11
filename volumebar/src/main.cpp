// SPDX-License-Identifier: Apache-2.0
#include "VolumeKeyWatch.h"
#include "VolumeLook.h"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
#include <QSGRendererInterface>

#include <cstdio>
#include <cstdlib>

// The kiosk's volume bar (ADR-0064): one for each kiosk session, started by
// labwc's autostart, out of sight until a volume key.
int main(int argc, char* argv[]) {
    // The bar is a wlr-layer-shell surface, which only a Wayland compositor
    // offers. Without one Qt would try X11, or stop with an error of its own.
    if (qEnvironmentVariableIsEmpty("WAYLAND_DISPLAY")) {
        std::fputs("cairn-volume-bar runs only in a Wayland session, such as the kiosk's.\n",
                   stderr);
        return EXIT_FAILURE;
    }
    qputenv("QT_QPA_PLATFORM", "wayland");
    // Drawn with the CPU: a small bar for two seconds needs no GPU, and a
    // program that never opens one stays small while it waits.
    QQuickWindow::setGraphicsApi(QSGRendererInterface::Software);

    const QGuiApplication application(argc, argv);
    // Also the name its notes have in the journal.
    QGuiApplication::setApplicationName(QStringLiteral("cairn-volume-bar"));
    QGuiApplication::setOrganizationName(QStringLiteral("Cairn Linux"));
    // labwc closes a layer surface when its screen goes, and the bar must
    // still be there for the next key.
    QGuiApplication::setQuitOnLastWindowClosed(false);

    VolumeKeyWatch watch;
    const QString path = VolumeKeyWatch::sessionPath();
    switch (watch.start(path)) {
    case VolumeKeyWatch::Start::Listening:
        break;
    case VolumeKeyWatch::Start::AnotherBarRuns:
        qInfo().noquote() << QStringLiteral(
            "Another volume bar is already running in this session, so this one stops.");
        return EXIT_SUCCESS;
    case VolumeKeyWatch::Start::Failed:
        qWarning().noquote()
            << QStringLiteral("Could not watch %1, so no bar shows the volume.").arg(path);
        return EXIT_FAILURE;
    }

    VolumeLook look;
    QObject::connect(&watch, &VolumeKeyWatch::heard, &look, &VolumeLook::show);

    QQmlApplicationEngine engine;
    engine.setInitialProperties({{QStringLiteral("look"), QVariant::fromValue(&look)}});
    engine.loadFromModule("Cairn.VolumeBar", "Main");
    if (engine.rootObjects().isEmpty()) {
        return EXIT_FAILURE;
    }

    // Qt ends the program when labwc goes at the end of the session, and
    // the kernel lets go of the lock.
    return QGuiApplication::exec();
}

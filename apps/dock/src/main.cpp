// SPDX-License-Identifier: GPL-3.0-or-later
// MangoOS Dock - a macOS-style Dock drawn in one layer-shell window.
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
#include <QQmlContext>

#include "dockhost.h"

#include <sys/prctl.h>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    // The process is called "Dock", as on macOS (Activity Monitor, top, ps).
    prctl(PR_SET_NAME, "Dock", 0, 0, 0);
    app.setApplicationName(QStringLiteral("mangoos-dock"));
    app.setOrganizationDomain(QStringLiteral("mangoos.org"));
    app.setDesktopFileName(QStringLiteral("org.mangoos.Dock"));
    app.setQuitOnLastWindowClosed(false);
    QQuickWindow::setDefaultAlphaBuffer(true);

    QQmlApplicationEngine engine;
    DockHost host;
    engine.rootContext()->setContextProperty(QStringLiteral("host"), &host);
    engine.load(QUrl(QStringLiteral("qrc:/qml/Main.qml")));
    if (engine.rootObjects().isEmpty())
        return 1;
    return app.exec();
}

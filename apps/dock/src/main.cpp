// SPDX-License-Identifier: GPL-3.0-or-later
// MacZite Dock - a macOS-style Dock drawn in one layer-shell window.
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
#include <QQmlContext>

#include "dockhost.h"

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("maczite-dock"));
    app.setOrganizationDomain(QStringLiteral("maczite.org"));
    app.setDesktopFileName(QStringLiteral("org.maczite.Dock"));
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

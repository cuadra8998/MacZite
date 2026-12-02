// SPDX-License-Identifier: GPL-3.0-or-later
// MacZite desktop items: disks and servers in the desktop's top-right
// corner, drawn in a layer just above the wallpaper and below windows.
#include <QApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QDir>
#include <QQuickWindow>

#include "finderhost.h"
#include "placesmodel.h"

int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("maczite-desktop-items"));
    app.setOrganizationDomain(QStringLiteral("maczite.org"));
    app.setQuitOnLastWindowClosed(false);
    QQuickWindow::setDefaultAlphaBuffer(true);

    QQmlApplicationEngine engine;
    FinderHost host(QUrl::fromLocalFile(QDir::homePath()));
    PlacesModel places;
    engine.rootContext()->setContextProperty(QStringLiteral("host"), &host);
    engine.rootContext()->setContextProperty(QStringLiteral("places"), &places);
    engine.load(QUrl(QStringLiteral("qrc:/qml/DesktopItems.qml")));
    if (engine.rootObjects().isEmpty())
        return 1;
    return app.exec();
}

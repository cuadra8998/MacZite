// SPDX-License-Identifier: GPL-3.0-or-later
// MacZite Finder - a macOS 26 Finder built on KDE's file libraries (KIO).
// The first instance owns the desktop and stays running (like macOS);
// later launches ask it for a window over D-Bus and exit.
#include <QApplication>
#include <QCommandLineParser>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDir>
#include <QLoggingCategory>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QUrl>

#include "finderbus.h"
#include "finderhost.h"
#include "foldermodel.h"
#include "placesmodel.h"
#include "thumbnails.h"

int main(int argc, char *argv[])
{
    // Quiet Qt's SVG size notice for very large icon renders.
    QLoggingCategory::setFilterRules(QStringLiteral("qt.svg.draw=false"));
    QQuickWindow::setDefaultAlphaBuffer(true);
    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("maczite-finder"));
    app.setApplicationDisplayName(QStringLiteral("Finder"));
    app.setOrganizationDomain(QStringLiteral("maczite.org"));
    app.setDesktopFileName(QStringLiteral("org.maczite.Finder"));
    QQuickStyle::setStyle(QStringLiteral("org.kde.desktop"));

    QCommandLineParser parser;
    parser.addPositionalArgument(QStringLiteral("url"), QStringLiteral("Folder to show"));
    const QCommandLineOption settingsOption(QStringLiteral("settings"), QStringLiteral("Open Finder Settings"));
    const QCommandLineOption desktopOption(QStringLiteral("desktop"), QStringLiteral("Start with the session: the desktop only"));
    parser.addOption(settingsOption);
    parser.addOption(desktopOption);
    parser.process(app);
    QUrl start;
    if (!parser.positionalArguments().isEmpty())
        start = QUrl::fromUserInput(parser.positionalArguments().first(), QDir::currentPath(), QUrl::AssumeLocalFile);

    // Already running? Hand the request over.
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.registerService(QStringLiteral("org.maczite.Finder"))) {
        if (!parser.isSet(desktopOption)) {
            auto call = QDBusMessage::createMethodCall(QStringLiteral("org.maczite.Finder"), QStringLiteral("/Finder"),
                QStringLiteral("org.maczite.Finder"), parser.isSet(settingsOption) ? QStringLiteral("ShowSettings") : QStringLiteral("OpenWindow"));
            if (!parser.isSet(settingsOption))
                call << start.toString();
            bus.call(call, QDBus::Block, 5000);
        }
        return 0;
    }
    app.setQuitOnLastWindowClosed(false);
    FinderBus finderBus;
    bus.registerObject(QStringLiteral("/Finder"), &finderBus, QDBusConnection::ExportScriptableSlots);
    // Take FileManager1 when nobody else has it (Nautilus may own it).
    if (bus.registerService(QStringLiteral("org.freedesktop.FileManager1")))
        bus.registerObject(QStringLiteral("/org/freedesktop/FileManager1"), new FileManagerBus(&finderBus),
                           QDBusConnection::ExportScriptableSlots);

    qmlRegisterType<FolderModel>("org.maczite.finder", 1, 0, "FolderModel");
    QQmlApplicationEngine engine;
    FinderHost host(QUrl{});
    PlacesModel places;
    engine.addImageProvider(QStringLiteral("thumb"), new ThumbnailProvider);
    engine.rootContext()->setContextProperty(QStringLiteral("host"), &host);
    engine.rootContext()->setContextProperty(QStringLiteral("places"), &places);
    engine.rootContext()->setContextProperty(QStringLiteral("finderBus"), &finderBus);
    engine.load(QUrl(QStringLiteral("qrc:/qml/App.qml")));
    if (engine.rootObjects().isEmpty())
        return 1;
    if (!parser.isSet(desktopOption))
        Q_EMIT finderBus.openRequested(start, parser.isSet(settingsOption));
    return app.exec();
}

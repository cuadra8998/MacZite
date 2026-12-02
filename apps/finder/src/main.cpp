// SPDX-License-Identifier: GPL-3.0-or-later
// MacZite Finder - a macOS 26 Finder built on KDE's file libraries (KIO).
#include <QApplication>
#include <QCommandLineParser>
#include <QDir>
#include <QLoggingCategory>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QUrl>

#include "finderhost.h"
#include "foldermodel.h"
#include "placesmodel.h"
#include "thumbnails.h"

int main(int argc, char *argv[])
{
    // Quiet Qt's SVG size notice for very large icon renders.
    QLoggingCategory::setFilterRules(QStringLiteral("qt.svg.draw=false"));
    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("maczite-finder"));
    app.setApplicationDisplayName(QStringLiteral("Finder"));
    app.setOrganizationDomain(QStringLiteral("maczite.org"));
    app.setDesktopFileName(QStringLiteral("org.maczite.Finder"));
    QQuickStyle::setStyle(QStringLiteral("org.kde.desktop"));

    QCommandLineParser parser;
    parser.addPositionalArgument(QStringLiteral("url"), QStringLiteral("Folder to show"));
    const QCommandLineOption settingsOption(QStringLiteral("settings"), QStringLiteral("Open Finder Settings"));
    parser.addOption(settingsOption);
    parser.process(app);
    QUrl start;
    if (!parser.positionalArguments().isEmpty())
        start = QUrl::fromUserInput(parser.positionalArguments().first(), QDir::currentPath(), QUrl::AssumeLocalFile);

    qmlRegisterType<FolderModel>("org.maczite.finder", 1, 0, "FolderModel");
    QQmlApplicationEngine engine;
    FinderHost host(start);
    PlacesModel places;
    engine.addImageProvider(QStringLiteral("thumb"), new ThumbnailProvider);
    engine.rootContext()->setContextProperty(QStringLiteral("host"), &host);
    engine.rootContext()->setContextProperty(QStringLiteral("places"), &places);
    engine.rootContext()->setContextProperty(QStringLiteral("openSettings"), parser.isSet(settingsOption));
    engine.load(QUrl(QStringLiteral("qrc:/qml/Main.qml")));
    if (engine.rootObjects().isEmpty())
        return 1;
    return app.exec();
}

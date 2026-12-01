// SPDX-License-Identifier: GPL-3.0-or-later
// MacZite System Settings: one macOS-style settings app for the whole system.
#include "modulehost.h"

#include <KLocalizedContext>
#include <KLocalizedString>

#include <QApplication>
#include <QIcon>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickStyle>
#include <QQuickWindow>

int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("maczite-system-settings"));
    app.setApplicationDisplayName(QStringLiteral("System Settings"));
    app.setDesktopFileName(QStringLiteral("org.maczite.SystemSettings"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("preferences-system")));
    KLocalizedString::setApplicationDomain("maczite-system-settings");
    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE"))
        QQuickStyle::setStyle(QStringLiteral("org.kde.desktop"));

    // KDE settings pages are created in our engine so they can be embedded.
    auto engine = std::make_shared<QQmlEngine>();
    engine->rootContext()->setContextObject(new KLocalizedContext(engine.get()));
    ModuleHost host(engine);
    engine->rootContext()->setContextProperty(QStringLiteral("moduleHost"), &host);
    engine->rootContext()->setContextProperty(QStringLiteral("startPage"),
                                              app.arguments().value(1));

    QQmlComponent component(engine.get(), QUrl(QStringLiteral("qrc:/qml/Main.qml")));
    QObject *root = component.create();
    if (!root) {
        qCritical().noquote() << component.errorString();
        return 1;
    }
    QObject::connect(engine.get(), &QQmlEngine::quit, &app, &QApplication::quit);
    const int rc = app.exec();
    delete root;
    return rc;
}

// SPDX-License-Identifier: GPL-3.0-or-later
// One System Settings per session: later launches (including KDE's
// "systemsettings <page>", which MangoOS routes here) ask the running one
// to show a page instead of opening a second window.
#pragma once
#include <QObject>
#include <QString>

class SettingsBus : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.mangoos.SystemSettings")
public:
    using QObject::QObject;
public Q_SLOTS:
    Q_SCRIPTABLE void ShowPage(const QString &page) { Q_EMIT pageRequested(page); }
Q_SIGNALS:
    void pageRequested(const QString &page);
};

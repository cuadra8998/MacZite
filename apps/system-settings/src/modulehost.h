// SPDX-License-Identifier: GPL-3.0-or-later
// MangoOS System Settings: loads KDE settings pages (KCMs) for the QML UI.
#pragma once

#include <QHash>
#include <QJSValue>
#include <QObject>
#include <QPointer>
#include <QVariantMap>
#include <memory>

class QQmlEngine;
class KQuickConfigModule;

class ModuleHost : public QObject
{
    Q_OBJECT
public:
    explicit ModuleHost(std::shared_ptr<QQmlEngine> engine, QObject *parent = nullptr);

    // Load a QML settings page by plugin id (e.g. "kcm_bluetooth").
    // Returns the KQuickConfigModule, or null if it is not a QML page.
    Q_INVOKABLE QObject *load(const QString &pluginId);
    // Error text from the last failed load().
    Q_INVOKABLE QString lastError() const { return m_lastError; }
    // True if the id exists as a classic (QWidget) page.
    Q_INVOKABLE bool isWidgetModule(const QString &pluginId) const;
    // The page's own name ("Night Light") for pages opened by plugin id.
    Q_INVOKABLE QString moduleName(const QString &pluginId) const;
    // Open a page in its own window (kcmshell6).
    Q_INVOKABLE void openExternal(const QString &pluginId) const;
    // Run a program and parse its JSON output (used for About data).
    Q_INVOKABLE QVariantMap runJson(const QString &program, const QStringList &args = {}) const;
    // Run a program and return its trimmed stdout.
    Q_INVOKABLE QString runText(const QString &program, const QStringList &args = {}) const;
    // Start a program without waiting.
    Q_INVOKABLE void launch(const QString &program, const QStringList &args = {}) const;
    // Run without blocking the window; callback(exitCode, stdout, stderr).
    // A run that never finishes is stopped after timeoutMs (0: never).
    Q_INVOKABLE void runAsync(const QString &program, const QStringList &args, const QJSValue &callback, int timeoutMs = 120000);

    // ── Plasma, KConfig and KWin (used by MangoOS's own pages) ──
    // Run a Plasma shell script (panels(), widgets, ...) and return what it print()s.
    Q_INVOKABLE QString plasmaScript(const QString &script) const;
    // Read/write a KDE config file; nested groups are separated with "/".
    Q_INVOKABLE QString readConfig(const QString &file, const QString &group, const QString &key,
                                   const QString &fallback = {}) const;
    Q_INVOKABLE void writeConfig(const QString &file, const QString &group, const QString &key,
                                 const QString &value) const;
    Q_INVOKABLE void deleteConfig(const QString &file, const QString &group, const QString &key) const;
    // Ask KWin to re-read its settings / switch effects live.
    Q_INVOKABLE void kwinReconfigure() const;
    Q_INVOKABLE bool kwinEffectLoaded(const QString &effect) const;
    Q_INVOKABLE void kwinLoadEffect(const QString &effect) const;
    Q_INVOKABLE void kwinUnloadEffect(const QString &effect) const;
    Q_INVOKABLE bool fileExists(const QString &path) const;

private:
    std::shared_ptr<QQmlEngine> m_engine;
    QHash<QString, QPointer<KQuickConfigModule>> m_modules;
    QString m_lastError;
};

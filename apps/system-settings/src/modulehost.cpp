// SPDX-License-Identifier: GPL-3.0-or-later
#include "modulehost.h"

#include <KPluginMetaData>
#include <KQuickConfigModule>
#include <KQuickConfigModuleLoader>

#include <QDir>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QQmlEngine>
#include <QStandardPaths>

namespace
{
const QString QuickDir = QStringLiteral("plasma/kcms/systemsettings");
const QString WidgetDir = QStringLiteral("plasma/kcms/systemsettings_qwidgets");

QString runProcess(const QString &program, const QStringList &args, int timeoutMs)
{
    QProcess process;
    QStringList path = qEnvironmentVariable("PATH").split(QLatin1Char(':'));
    path.prepend(QDir::homePath() + QStringLiteral("/.local/bin"));
    const QString exe = QStandardPaths::findExecutable(program, path);
    if (exe.isEmpty())
        return {};
    process.start(exe, args);
    if (!process.waitForFinished(timeoutMs)) {
        process.kill();
        return {};
    }
    return QString::fromUtf8(process.readAllStandardOutput()).trimmed();
}
} // namespace

ModuleHost::ModuleHost(std::shared_ptr<QQmlEngine> engine, QObject *parent)
    : QObject(parent)
    , m_engine(std::move(engine))
{
}

QObject *ModuleHost::load(const QString &pluginId)
{
    if (auto existing = m_modules.value(pluginId)) {
        existing->load();
        return existing;
    }
    const KPluginMetaData metaData = KPluginMetaData::findPluginById(QuickDir, pluginId);
    if (!metaData.isValid()) {
        m_lastError = QStringLiteral("Settings page %1 is not installed.").arg(pluginId);
        return nullptr;
    }
    const auto result = KQuickConfigModuleLoader::loadModule(metaData, this, {}, m_engine);
    if (!result.plugin) {
        m_lastError = result.errorString;
        return nullptr;
    }
    KQuickConfigModule *module = result.plugin;
    module->load();
    if (!module->mainUi()) {
        m_lastError = module->errorString();
        return nullptr;
    }
    m_modules.insert(pluginId, module);
    m_lastError.clear();
    return module;
}

bool ModuleHost::isWidgetModule(const QString &pluginId) const
{
    return KPluginMetaData::findPluginById(WidgetDir, pluginId).isValid();
}

void ModuleHost::openExternal(const QString &pluginId) const
{
    QProcess::startDetached(QStringLiteral("kcmshell6"), {pluginId});
}

QVariantMap ModuleHost::runJson(const QString &program, const QStringList &args) const
{
    const QString out = runProcess(program, args, 20000);
    return QJsonDocument::fromJson(out.toUtf8()).object().toVariantMap();
}

QString ModuleHost::runText(const QString &program, const QStringList &args) const
{
    return runProcess(program, args, 20000);
}

void ModuleHost::launch(const QString &program, const QStringList &args) const
{
    QProcess::startDetached(program, args);
}

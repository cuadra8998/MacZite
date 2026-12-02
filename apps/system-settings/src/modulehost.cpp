// SPDX-License-Identifier: GPL-3.0-or-later
#include "modulehost.h"

#include <KPluginMetaData>
#include <KQuickConfigModule>
#include <KQuickConfigModuleLoader>

#include <KConfigGroup>
#include <KSharedConfig>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDir>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QQmlEngine>
#include <QStandardPaths>
#include <QTimer>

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
    // The page's UI first, then its settings: some pages (Language & Region)
    // reach for their QML engine while loading, as KDE's own app allows.
    if (!module->mainUi()) {
        m_lastError = module->errorString();
        return nullptr;
    }
    module->load();
    // As on macOS, a change takes effect at once: there is no Apply button,
    // so save shortly after the page reports one (a slider drag or several
    // quick clicks land as one save).
    auto *applyTimer = new QTimer(module);
    applyTimer->setSingleShot(true);
    applyTimer->setInterval(250);
    connect(applyTimer, &QTimer::timeout, module, [module] {
        if (module->needsSave())
            module->save();
    });
    connect(module, &KAbstractConfigModule::needsSaveChanged, applyTimer, [module, applyTimer] {
        if (module->needsSave())
            applyTimer->start();
    });
    m_modules.insert(pluginId, module);
    m_lastError.clear();
    return module;
}

QString ModuleHost::moduleName(const QString &pluginId) const
{
    for (const QString &dir : {QuickDir, WidgetDir}) {
        const KPluginMetaData metaData = KPluginMetaData::findPluginById(dir, pluginId);
        if (metaData.isValid())
            return metaData.name();
    }
    return {};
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

QString ModuleHost::plasmaScript(const QString &script) const
{
    QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.kde.plasmashell"),
                                                       QStringLiteral("/PlasmaShell"),
                                                       QStringLiteral("org.kde.PlasmaShell"),
                                                       QStringLiteral("evaluateScript"));
    call << script;
    const QDBusMessage reply = QDBusConnection::sessionBus().call(call, QDBus::Block, 15000);
    if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty())
        return {};
    return reply.arguments().constFirst().toString().trimmed();
}

namespace
{
KConfigGroup configGroup(const QString &file, const QString &group)
{
    KSharedConfig::Ptr config = KSharedConfig::openConfig(file, KConfig::NoGlobals);
    config->reparseConfiguration();
    const QStringList path = group.split(QLatin1Char('/'), Qt::SkipEmptyParts);
    KConfigGroup g = config->group(path.value(0));
    for (int i = 1; i < path.size(); ++i)
        g = g.group(path.at(i));
    return g;
}

QDBusMessage kwinEffects(const QString &method, const QVariantList &args = {})
{
    QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"),
                                                       QStringLiteral("/Effects"),
                                                       QStringLiteral("org.kde.kwin.Effects"), method);
    call.setArguments(args);
    return QDBusConnection::sessionBus().call(call, QDBus::Block, 5000);
}
} // namespace

QString ModuleHost::readConfig(const QString &file, const QString &group, const QString &key,
                               const QString &fallback) const
{
    return configGroup(file, group).readEntry(key, fallback);
}

void ModuleHost::writeConfig(const QString &file, const QString &group, const QString &key,
                             const QString &value) const
{
    KConfigGroup g = configGroup(file, group);
    g.writeEntry(key, value, KConfig::Notify);
    g.sync();
}

void ModuleHost::deleteConfig(const QString &file, const QString &group, const QString &key) const
{
    KConfigGroup g = configGroup(file, group);
    g.deleteEntry(key, KConfig::Notify);
    g.sync();
}

void ModuleHost::kwinReconfigure() const
{
    QDBusConnection::sessionBus().call(QDBusMessage::createMethodCall(
        QStringLiteral("org.kde.KWin"), QStringLiteral("/KWin"), QStringLiteral("org.kde.KWin"),
        QStringLiteral("reconfigure")), QDBus::NoBlock);
}

bool ModuleHost::kwinEffectLoaded(const QString &effect) const
{
    const QDBusMessage reply = kwinEffects(QStringLiteral("isEffectLoaded"), {effect});
    return reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty()
        && reply.arguments().constFirst().toBool();
}

void ModuleHost::kwinLoadEffect(const QString &effect) const
{
    kwinEffects(QStringLiteral("loadEffect"), {effect});
}

void ModuleHost::kwinUnloadEffect(const QString &effect) const
{
    kwinEffects(QStringLiteral("unloadEffect"), {effect});
}

bool ModuleHost::fileExists(const QString &path) const
{
    return QFileInfo::exists(path);
}

void ModuleHost::runAsync(const QString &program, const QStringList &args, const QJSValue &callback, int timeoutMs)
{
    QStringList path = qEnvironmentVariable("PATH").split(QLatin1Char(':'));
    path.prepend(QDir::homePath() + QStringLiteral("/.local/bin"));
    const QString exe = QStandardPaths::findExecutable(program, path);
    auto *process = new QProcess(this);
    // Keep the callback alive with the process.
    auto done = std::make_shared<QJSValue>(callback);
    connect(process, &QProcess::finished, this, [process, done](int code, QProcess::ExitStatus status) {
        if (done->isCallable())
            done->call({status == QProcess::NormalExit ? code : -1,
                        QString::fromUtf8(process->readAllStandardOutput()).trimmed(),
                        QString::fromUtf8(process->readAllStandardError()).trimmed()});
        process->deleteLater();
    });
    connect(process, &QProcess::errorOccurred, this, [process, done](QProcess::ProcessError error) {
        if (error != QProcess::FailedToStart)
            return;
        if (done->isCallable())
            done->call({-1, QString(), process->errorString()});
        process->deleteLater();
    });
    if (timeoutMs > 0)
        QTimer::singleShot(timeoutMs, process, [process] { process->kill(); });
    process->start(exe.isEmpty() ? program : exe, args);
}

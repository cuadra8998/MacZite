// SPDX-License-Identifier: GPL-3.0-or-later
#include "finderhost.h"

#include <KApplicationTrader>
#include <KFileItemActions>
#include <KFileItemListProperties>
#include <QAction>
#include <QMenu>
#include <KIO/ApplicationLauncherJob>
#include <KIO/CommandLauncherJob>
#include <KIO/DirectorySizeJob>
#include <KIO/FileUndoManager>
#include <KIO/StatJob>
#include <kio/jobtracker.h>
#include <KJobTrackerInterface>
#include <sys/xattr.h>
#include <KFormat>
#include <KService>
#include <KIO/CopyJob>
#include <KIO/DeleteOrTrashJob>
#include <KIO/JobUiDelegateFactory>
#include <KIO/MkdirJob>
#include <KIO/OpenUrlJob>
#include <KIO/OpenWithHandlerInterface>
#include <KTerminalLauncherJob>
#include <KUrlMimeData>
#include <kio/paste.h>
#include <QClipboard>
#include <QDir>
#include <QCoreApplication>
#include <QProcess>
#include <QStandardPaths>
#include <QLocale>
#include <QDateTime>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QMimeData>
#include <QStorageInfo>

// File jobs: progress in KDE's notifications, and Ctrl+Z can undo them.
static void track(KJob *job)
{
    KIO::getJobTracker()->registerJob(job);
}

FinderHost::FinderHost(const QUrl &start, QObject *parent)
    : QObject(parent)
    , m_start(start)
    , m_settings(QStandardPaths::writableLocation(QStandardPaths::ConfigLocation) + QStringLiteral("/macziterc"), QSettings::IniFormat)
{
    if (!m_start.isValid()) {
        // "New Finder windows show" (Finder Settings > General).
        const QString start = setting(QStringLiteral("NewWindowTarget"), QStringLiteral("home")).toString();
        const QString path = start == QLatin1String("desktop") ? QStandardPaths::writableLocation(QStandardPaths::DesktopLocation)
            : start == QLatin1String("documents") ? QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation)
            : start == QLatin1String("downloads") ? QStandardPaths::writableLocation(QStandardPaths::DownloadLocation)
            : QDir::homePath();
        m_start = start == QLatin1String("recents") ? QUrl(QStringLiteral("recentdocuments:/")) : QUrl::fromLocalFile(path);
    }
    if (!QFile::exists(m_settings.fileName())) m_settings.sync();
    m_watcher.addPath(m_settings.fileName());
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this] {
        if (!m_watcher.files().contains(m_settings.fileName()) && QFile::exists(m_settings.fileName()))
            m_watcher.addPath(m_settings.fileName());
        m_settings.sync();
        Q_EMIT settingsChanged();
    });
}

QVariant FinderHost::setting(const QString &key, const QVariant &fallback) const
{
    const QVariant value = m_settings.value(QStringLiteral("Finder/") + key, fallback);
    // INI stores booleans as text.
    if (fallback.typeId() == QMetaType::Bool)
        return value.toString() == QLatin1String("true") || value.toBool();
    return value;
}

void FinderHost::setSetting(const QString &key, const QVariant &value)
{
    m_settings.setValue(QStringLiteral("Finder/") + key, value);
    m_settings.sync();
    Q_EMIT settingsChanged();
}

void FinderHost::newWindow(const QUrl &url) const
{
    // Finder sits next to this program (the desktop items use it too).
    const QString sibling = QDir(QCoreApplication::applicationDirPath()).filePath(QStringLiteral("maczite-finder"));
    const QString finder = QFileInfo::exists(sibling) ? sibling : QStringLiteral("maczite-finder");
    QProcess::startDetached(finder, url.isEmpty() ? QStringList() : QStringList{url.toString()});
}

void FinderHost::emptyTrash() const
{
    // Only from Finder's "Empty Trash" confirmation; it can't be undone.
    QProcess::startDetached(QStringLiteral("ktrash6"), {QStringLiteral("--empty")});
}

int FinderHost::trashLifetime() const
{
    // ktrashrc's group is the Trash's path, which QSettings can't address.
    const auto read = [](const QString &key) {
        QProcess p;
        p.start(QStringLiteral("kreadconfig6"), {QStringLiteral("--file"), QStringLiteral("ktrashrc"),
            QStringLiteral("--group"), QDir::homePath() + QStringLiteral("/.local/share/Trash"), QStringLiteral("--key"), key});
        p.waitForFinished(2000);
        return QString::fromUtf8(p.readAllStandardOutput()).trimmed();
    };
    if (read(QStringLiteral("UseTimeLimit")) != QLatin1String("true"))
        return 0;
    const int days = read(QStringLiteral("Days")).toInt();
    return days > 0 ? days : 7;
}

void FinderHost::setTrashLifetime(int days) const
{
    // KDE's trash cleans itself by age when UseTimeLimit is on (ktrashrc).
    QProcess::execute(QStringLiteral("kwriteconfig6"), {QStringLiteral("--file"), QStringLiteral("ktrashrc"),
        QStringLiteral("--group"), QDir::homePath() + QStringLiteral("/.local/share/Trash"),
        QStringLiteral("--key"), QStringLiteral("UseTimeLimit"), days > 0 ? QStringLiteral("true") : QStringLiteral("false")});
    if (days > 0)
        QProcess::execute(QStringLiteral("kwriteconfig6"), {QStringLiteral("--file"), QStringLiteral("ktrashrc"),
            QStringLiteral("--group"), QDir::homePath() + QStringLiteral("/.local/share/Trash"),
            QStringLiteral("--key"), QStringLiteral("Days"), QString::number(days)});
}

QUrl FinderHost::home() const
{
    return QUrl::fromLocalFile(QDir::homePath());
}

void FinderHost::open(const QUrl &url) const
{
    auto *job = new KIO::OpenUrlJob(url);
    job->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr));
    job->setRunExecutables(false);
    job->start();
}

void FinderHost::openWith(const QUrl &url) const
{
    auto *job = new KIO::OpenUrlJob(url);
    job->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr));
    job->setShowOpenOrExecuteDialog(false);
    job->setSuggestedFileName(QString());
    job->start();
}

void FinderHost::trash(const QList<QUrl> &urls) const
{
    if (urls.isEmpty())
        return;
    // Trash only; it can be restored, and undone (Ctrl+Z).
    KIO::CopyJob *job = KIO::trash(urls);
    KIO::FileUndoManager::self()->recordJob(KIO::FileUndoManager::Trash, urls, QUrl(QStringLiteral("trash:/")), job);
    track(job);
}

void FinderHost::newFolder(const QUrl &dir, const QString &name) const
{
    QUrl target = dir;
    QString candidate = name;
    for (int n = 2; dir.isLocalFile() && QFileInfo::exists(QDir(dir.toLocalFile()).filePath(candidate)); ++n)
        candidate = name + QLatin1Char(' ') + QString::number(n);
    target.setPath(QDir(dir.path()).filePath(candidate));
    auto *job = KIO::mkdir(target);
    KIO::FileUndoManager::self()->recordJob(KIO::FileUndoManager::Mkdir, {}, target, job);
}

void FinderHost::rename(const QUrl &url, const QString &name) const
{
    if (name.isEmpty() || name.contains(QLatin1Char('/')))
        return;
    QUrl target = url.adjusted(QUrl::RemoveFilename);
    target.setPath(target.path() + name);
    if (target != url) {
        KIO::CopyJob *job = KIO::moveAs(url, target, KIO::HideProgressInfo);
        KIO::FileUndoManager::self()->recordJob(KIO::FileUndoManager::Rename, {url}, target, job);
    }
}

void FinderHost::copyToClipboard(const QList<QUrl> &urls, bool cut) const
{
    auto *data = new QMimeData;
    KUrlMimeData::setUrls(urls, urls, data);
    KIO::setClipboardDataCut(data, cut);
    QGuiApplication::clipboard()->setMimeData(data);
}

void FinderHost::paste(const QUrl &dir) const
{
    const QMimeData *data = QGuiApplication::clipboard()->mimeData();
    const QList<QUrl> urls = KUrlMimeData::urlsFromMimeData(data);
    if (urls.isEmpty())
        return;
    KIO::CopyJob *job = KIO::isClipboardDataCut(data) ? KIO::move(urls, dir) : KIO::copy(urls, dir);
    KIO::FileUndoManager::self()->recordCopyJob(job);
    track(job);
}

void FinderHost::duplicate(const QList<QUrl> &urls) const
{
    for (const QUrl &url : urls) {
        if (!url.isLocalFile())
            continue;
        const QFileInfo info(url.toLocalFile());
        const QString suffix = info.isDir() ? QString() : (info.completeSuffix().isEmpty() ? QString() : QLatin1Char('.') + info.completeSuffix());
        const QString base = info.isDir() ? info.fileName() : info.baseName();
        QString name = base + tr(" copy") + suffix;
        for (int n = 2; QFileInfo::exists(info.dir().filePath(name)); ++n)
            name = base + tr(" copy %1").arg(n) + suffix;
        KIO::CopyJob *job = KIO::copyAs(url, QUrl::fromLocalFile(info.dir().filePath(name)));
        KIO::FileUndoManager::self()->recordCopyJob(job);
        track(job);
    }
}

void FinderHost::openTerminal(const QUrl &dir) const
{
    auto *job = new KTerminalLauncherJob(QString());
    job->setWorkingDirectory(dir.toLocalFile());
    job->start();
}

QUrl FinderHost::parentUrl(const QUrl &url) const
{
    const QUrl up = url.adjusted(QUrl::StripTrailingSlash | QUrl::RemoveFilename);
    return up == url ? QUrl() : up.adjusted(QUrl::StripTrailingSlash);
}

QVariantList FinderHost::pathParts(const QUrl &url) const
{
    QVariantList parts;
    QUrl u = url.adjusted(QUrl::StripTrailingSlash);
    while (u.isValid() && !u.isEmpty()) {
        QString name = u.fileName();
        if (u.isLocalFile() && u.path() == QDir::homePath()) name = QDir::home().dirName();
        if (name.isEmpty()) name = u.isLocalFile() ? tr("Macintosh HD") : (u.scheme() == QLatin1String("trash") ? tr("Trash") : u.toDisplayString());
        parts.prepend(QVariantMap{{QStringLiteral("name"), name}, {QStringLiteral("url"), u}});
        const QUrl up = parentUrl(u);
        if (!up.isValid() || up == u) break;
        u = up;
    }
    return parts;
}

QString FinderHost::itemsAvailable(const QUrl &dir, int count) const
{
    QString text = count == 1 ? tr("1 item") : tr("%1 items").arg(count);
    if (dir.isLocalFile()) {
        const QStorageInfo storage(dir.toLocalFile());
        if (storage.isValid())
            text += tr(", %1 available").arg(KFormat().formatByteSize(storage.bytesAvailable(), 1, KFormat::MetricBinaryDialect));
    }
    return text;
}

void FinderHost::drop(const QList<QUrl> &urls, const QUrl &target, bool copy) const
{
    QList<QUrl> sources;
    for (const QUrl &url : urls) {
        const QUrl dir = url.adjusted(QUrl::RemoveFilename | QUrl::StripTrailingSlash);
        if (dir.matches(target.adjusted(QUrl::StripTrailingSlash), QUrl::None) || url.matches(target, QUrl::StripTrailingSlash))
            continue; // already there, or onto itself
        sources << url;
    }
    if (sources.isEmpty())
        return;
    bool sameDisk = false;
    if (!copy && target.isLocalFile() && sources.first().isLocalFile()) {
        sameDisk = QStorageInfo(sources.first().toLocalFile()).device() == QStorageInfo(target.toLocalFile()).device();
    }
    KIO::CopyJob *job = (sameDisk || (!copy && target.scheme() == QLatin1String("trash")))
        ? KIO::move(sources, target) : KIO::copy(sources, target);
    KIO::FileUndoManager::self()->recordCopyJob(job);
    track(job);
}

QString FinderHost::readText(const QUrl &url) const
{
    QFile file(url.toLocalFile());
    if (!url.isLocalFile() || !file.open(QIODevice::ReadOnly))
        return {};
    return QString::fromUtf8(file.read(256 * 1024));
}

QString FinderHost::defaultAppName(const QString &mimeType) const
{
    const KService::Ptr service = KApplicationTrader::preferredService(mimeType);
    return service ? service->name() : QString();
}

void FinderHost::undo() const
{
    KIO::FileUndoManager::self()->undo();
}

bool FinderHost::canUndo() const
{
    return KIO::FileUndoManager::self()->isUndoAvailable();
}

QString FinderHost::undoText() const
{
    return KIO::FileUndoManager::self()->undoText();
}

// ---- Tags: the freedesktop "user.xdg.tags" attribute, like Dolphin -------
QStringList FinderHost::tags(const QUrl &url) const
{
    if (!url.isLocalFile())
        return {};
    const QByteArray path = QFile::encodeName(url.toLocalFile());
    char buffer[4096];
    const ssize_t size = getxattr(path.constData(), "user.xdg.tags", buffer, sizeof(buffer));
    if (size <= 0)
        return {};
    return QString::fromUtf8(buffer, size).split(QLatin1Char(','), Qt::SkipEmptyParts);
}

void FinderHost::toggleTag(const QList<QUrl> &urls, const QString &tag) const
{
    // Like macOS: if every item has the tag, remove it; otherwise add it.
    bool all = true;
    for (const QUrl &url : urls)
        all = all && tags(url).contains(tag);
    for (const QUrl &url : urls) {
        if (!url.isLocalFile())
            continue;
        QStringList list = tags(url);
        list.removeAll(tag);
        if (!all)
            list << tag;
        const QByteArray path = QFile::encodeName(url.toLocalFile());
        const QByteArray value = list.join(QLatin1Char(',')).toUtf8();
        if (list.isEmpty())
            removexattr(path.constData(), "user.xdg.tags");
        else
            setxattr(path.constData(), "user.xdg.tags", value.constData(), value.size(), 0);
    }
    Q_EMIT tagsChanged();
}

// ---- Open With -------------------------------------------------------------
QVariantList FinderHost::openWithApps(const QString &mimeType) const
{
    QVariantList list;
    const auto services = KApplicationTrader::queryByMimeType(mimeType);
    for (const KService::Ptr &service : services) {
        list << QVariantMap{{QStringLiteral("name"), service->name()},
                            {QStringLiteral("icon"), service->icon()},
                            {QStringLiteral("id"), service->storageId()}};
        if (list.size() >= 12)
            break;
    }
    return list;
}

void FinderHost::openWithApp(const QList<QUrl> &urls, const QString &serviceId) const
{
    const KService::Ptr service = KService::serviceByStorageId(serviceId);
    if (!service)
        return;
    auto *job = new KIO::ApplicationLauncherJob(service);
    job->setUrls(urls);
    job->start();
}

void FinderHost::chooseApp(const QList<QUrl> &urls) const
{
    // KDE's "Open With" chooser.
    auto *job = new KIO::ApplicationLauncherJob();
    job->setUrls(urls);
    job->setUiDelegate(KIO::createDefaultJobUiDelegate(KJobUiDelegate::AutoHandlingEnabled, nullptr));
    job->start();
}

// ---- Compress, alias, path -------------------------------------------------
void FinderHost::compress(const QList<QUrl> &urls) const
{
    if (urls.isEmpty() || !urls.first().isLocalFile())
        return;
    const QFileInfo first(urls.first().toLocalFile());
    const QString dir = first.absolutePath();
    QString base = urls.size() == 1 ? first.fileName() : tr("Archive");
    QString target = QDir(dir).filePath(base + QStringLiteral(".zip"));
    for (int n = 2; QFileInfo::exists(target); ++n)
        target = QDir(dir).filePath(base + QStringLiteral(" %1.zip").arg(n));
    QStringList args{QStringLiteral("-r"), QStringLiteral("-q"), target};
    for (const QUrl &url : urls)
        args << QFileInfo(url.toLocalFile()).fileName();
    auto *job = new KIO::CommandLauncherJob(QStringLiteral("zip"), args);
    job->setWorkingDirectory(dir);
    job->start();
}

void FinderHost::makeAlias(const QList<QUrl> &urls) const
{
    for (const QUrl &url : urls) {
        if (!url.isLocalFile())
            continue;
        const QFileInfo info(url.toLocalFile());
        QString name = info.fileName() + tr(" alias");
        for (int n = 2; QFileInfo::exists(info.dir().filePath(name)) || QFileInfo(info.dir().filePath(name)).isSymLink(); ++n)
            name = info.fileName() + tr(" alias %1").arg(n);
        QFile::link(info.absoluteFilePath(), info.dir().filePath(name));
    }
}

void FinderHost::copyPaths(const QList<QUrl> &urls) const
{
    QStringList paths;
    for (const QUrl &url : urls)
        paths << (url.isLocalFile() ? url.toLocalFile() : url.toDisplayString());
    QGuiApplication::clipboard()->setText(paths.join(QLatin1Char('\n')));
}

// ---- Get Info --------------------------------------------------------------
QVariantMap FinderHost::info(const QUrl &url) const
{
    QVariantMap map;
    if (!url.isLocalFile())
        return map;
    const QFileInfo info(url.toLocalFile());
    const auto when = [](const QDateTime &d) {
        return d.isValid() ? QLocale().toString(d, QStringLiteral("dddd, MMMM d, yyyy 'at' h:mm AP")) : QStringLiteral("--");
    };
    map[QStringLiteral("where")] = info.absolutePath();
    map[QStringLiteral("created")] = when(info.birthTime());
    map[QStringLiteral("modified")] = when(info.lastModified());
    map[QStringLiteral("opened")] = when(info.lastRead());
    map[QStringLiteral("bytes")] = info.isDir() ? -1 : info.size();
    map[QStringLiteral("owner")] = info.owner();
    map[QStringLiteral("writable")] = info.isWritable();
    map[QStringLiteral("hidden")] = info.isHidden();
    return map;
}

void FinderHost::measure(const QUrl &url)
{
    // A folder's total size, reported when KIO has walked it.
    auto *job = KIO::directorySize(url);
    connect(job, &KJob::result, this, [this, job, url] {
        Q_EMIT measured(url, qint64(job->totalSize()), qint64(job->totalFiles() + job->totalSubdirs()));
    });
}

void FinderHost::setDesktopFoldersFirst(bool first) const
{
    // Plasma's desktop is a folder view with its own "folders first" switch.
    const QString script = QStringLiteral("for (const d of desktops()) { d.currentConfigGroup = [\"General\"]; "
                                          "d.writeConfig(\"sortDirsFirst\", %1); d.reloadConfig(); }").arg(first ? "true" : "false");
    QProcess::startDetached(QStringLiteral("qdbus-qt6"), {QStringLiteral("org.kde.plasmashell"), QStringLiteral("/PlasmaShell"),
                                                          QStringLiteral("org.kde.PlasmaShell.evaluateScript"), script});
}

QString FinderHost::standardPath(const QString &name) const
{
    if (name == QLatin1String("desktop")) return QStandardPaths::writableLocation(QStandardPaths::DesktopLocation);
    if (name == QLatin1String("documents")) return QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation);
    if (name == QLatin1String("downloads")) return QStandardPaths::writableLocation(QStandardPaths::DownloadLocation);
    return QDir::homePath();
}

static QVariantList describe(QMenu *menu, QList<QPointer<QAction>> &store)
{
    QVariantList list;
    for (QAction *action : menu->actions()) {
        if (action->isSeparator()) {
            list << QVariantMap{{QStringLiteral("separator"), true}};
            continue;
        }
        if (!action->isVisible())
            continue;
        QString text = action->text();
        text.remove(QLatin1Char('&'));
        QVariantMap entry{{QStringLiteral("text"), text}, {QStringLiteral("icon"), action->icon().name()},
                          {QStringLiteral("enabled"), action->isEnabled()}};
        if (action->menu())
            entry[QStringLiteral("submenu")] = describe(action->menu(), store);
        else {
            entry[QStringLiteral("id")] = store.size();
            store << action;
        }
        list << entry;
    }
    return list;
}

QVariantList FinderHost::fileActions(const QList<QUrl> &urls, const QString &source)
{
    // The actions live as long as the next request (the open menu uses them).
    if (source == QLatin1String("plugins")) {
        delete m_fileActionOwner;
        m_fileActionOwner = new QObject(this);
        m_fileActions.clear();
    } else if (!m_fileActionOwner) {
        m_fileActionOwner = new QObject(this);
    }
    KFileItemList items;
    for (const QUrl &url : urls)
        items << KFileItem(url);
    if (items.isEmpty())
        return {};
    auto *actions = new KFileItemActions(m_fileActionOwner);
    actions->setItemListProperties(KFileItemListProperties(items));
    auto *menu = new QMenu();
    menu->setParent(nullptr);
    QObject::connect(m_fileActionOwner, &QObject::destroyed, menu, [menu] { delete menu; });
    actions->addActionsTo(menu, source == QLatin1String("plugins") ? KFileItemActions::MenuActionSource::Plugins
                                                                   : KFileItemActions::MenuActionSource::Services);
    return describe(menu, m_fileActions);
}

void FinderHost::triggerFileAction(int id)
{
    if (id >= 0 && id < m_fileActions.size() && m_fileActions.at(id))
        m_fileActions.at(id)->trigger();
}

void FinderHost::newFolderWith(const QUrl &dir, const QList<QUrl> &urls) const
{
    if (urls.isEmpty() || !dir.isLocalFile())
        return;
    QString name = tr("New Folder With Items");
    for (int n = 2; QFileInfo::exists(QDir(dir.toLocalFile()).filePath(name)); ++n)
        name = tr("New Folder With Items %1").arg(n);
    const QUrl target = QUrl::fromLocalFile(QDir(dir.toLocalFile()).filePath(name));
    auto *mkdir = KIO::mkdir(target);
    connect(mkdir, &KJob::result, this, [target, urls](KJob *job) {
        if (job->error()) return;
        KIO::CopyJob *move = KIO::move(urls, target);
        KIO::FileUndoManager::self()->recordCopyJob(move);
        track(move);
    });
}

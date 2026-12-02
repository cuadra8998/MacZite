// SPDX-License-Identifier: GPL-3.0-or-later
// File actions for QML: open, trash, new folder, rename, copy and paste,
// plus the user's home and special folders.
#pragma once
#include <QObject>
#include <QPointer>
class QAction;
#include <QFileSystemWatcher>
#include <QSettings>
#include <QStringList>
#include <QUrl>
#include <QVariant>

class FinderHost : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QUrl home READ home CONSTANT)
    Q_PROPERTY(QUrl startUrl READ startUrl CONSTANT)
public:
    explicit FinderHost(const QUrl &start, QObject *parent = nullptr);
    QUrl home() const;
    QUrl startUrl() const { return m_start; }
    Q_INVOKABLE void open(const QUrl &url) const;
    Q_INVOKABLE void openWith(const QUrl &url) const;
    Q_INVOKABLE void trash(const QList<QUrl> &urls) const;
    Q_INVOKABLE void newFolder(const QUrl &dir, const QString &name) const;
    Q_INVOKABLE void rename(const QUrl &url, const QString &name) const;
    Q_INVOKABLE void copyToClipboard(const QList<QUrl> &urls, bool cut) const;
    Q_INVOKABLE void paste(const QUrl &dir) const;
    Q_INVOKABLE void duplicate(const QList<QUrl> &urls) const;
    Q_INVOKABLE void openTerminal(const QUrl &dir) const;
    // Finder's drop: move within the same disk, copy to another one; copy
    // forces a copy. Dropping items onto their own folder does nothing.
    Q_INVOKABLE void drop(const QList<QUrl> &urls, const QUrl &target, bool copy) const;
    Q_INVOKABLE QUrl parentUrl(const QUrl &url) const;
    // Quick Look: the start of a local text file (up to 256 KB).
    Q_INVOKABLE QString readText(const QUrl &url) const;
    Q_INVOKABLE QString defaultAppName(const QString &mimeType) const;
    Q_INVOKABLE void undo() const;
    Q_INVOKABLE bool canUndo() const;
    Q_INVOKABLE QString undoText() const;
    Q_INVOKABLE QStringList tags(const QUrl &url) const;
    Q_INVOKABLE void toggleTag(const QList<QUrl> &urls, const QString &tag) const;
    Q_INVOKABLE QVariantList openWithApps(const QString &mimeType) const;
    Q_INVOKABLE void openWithApp(const QList<QUrl> &urls, const QString &serviceId) const;
    Q_INVOKABLE void chooseApp(const QList<QUrl> &urls) const;
    Q_INVOKABLE void compress(const QList<QUrl> &urls) const;
    Q_INVOKABLE void makeAlias(const QList<QUrl> &urls) const;
    Q_INVOKABLE void copyPaths(const QList<QUrl> &urls) const;
    Q_INVOKABLE QVariantMap info(const QUrl &url) const;
    Q_INVOKABLE void measure(const QUrl &url);
    // Finder Settings, in macziterc [Finder] (shared with the desktop items).
    Q_INVOKABLE QVariant setting(const QString &key, const QVariant &fallback) const;
    Q_INVOKABLE void setSetting(const QString &key, const QVariant &value);
    Q_INVOKABLE void newWindow(const QUrl &url) const;
    Q_INVOKABLE void emptyTrash() const;
    Q_INVOKABLE int trashLifetime() const;          // days, 0 = keep forever
    Q_INVOKABLE void setTrashLifetime(int days) const;
    Q_INVOKABLE void setDesktopFoldersFirst(bool first) const;
    Q_INVOKABLE QString standardPath(const QString &name) const;
    // KDE's file actions for the right-click menu: "plugins" (Quick Actions)
    // or "services" (Services). [{text, icon, id, submenu: [...]}]
    Q_INVOKABLE QVariantList fileActions(const QList<QUrl> &urls, const QString &source);
    Q_INVOKABLE void triggerFileAction(int id);
    // File > New Folder with Selection.
    Q_INVOKABLE void newFolderWith(const QUrl &dir, const QList<QUrl> &urls) const;
    // [{name, url}] from "/" (or the scheme root) down to url, for the path bar.
    Q_INVOKABLE QVariantList pathParts(const QUrl &url) const;
    Q_INVOKABLE QString itemsAvailable(const QUrl &dir, int count) const;
Q_SIGNALS:
    void tagsChanged() const;
    void measured(const QUrl &url, qint64 bytes, qint64 items);
    void settingsChanged();
private:
    QUrl m_start;
    mutable QSettings m_settings;
    QFileSystemWatcher m_watcher;
    QList<QPointer<QAction>> m_fileActions;
    QObject *m_fileActionOwner = nullptr;
};

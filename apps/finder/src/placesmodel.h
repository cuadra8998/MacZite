// SPDX-License-Identifier: GPL-3.0-or-later
// Finder's sidebar: Favorites (user places) and Locations (this computer,
// disks, network), from KDE's shared places list.
#pragma once
#include <KFilePlacesModel>

class PlacesModel : public KFilePlacesModel
{
    Q_OBJECT
public:
    enum Roles { NameRole = Qt::UserRole + 200, UrlRole2, IconRole2, SectionRole, EjectableRole, IsTrashRole };
    explicit PlacesModel(QObject *parent = nullptr);
    QHash<int, QByteArray> roleNames() const override;
    QVariant data(const QModelIndex &index, int role) const override;
    Q_INVOKABLE void eject(int row);
    // The sidebar in macOS order: [{section, name, url, iconName, row, ejectable}].
    Q_INVOKABLE QVariantList sidebar() const;
    Q_INVOKABLE QVariantList volumes() const;
    Q_INVOKABLE void mount(int row);
    QString category(const QModelIndex &index) const;
Q_SIGNALS:
    void sidebarChanged();
};

# SPDX-License-Identifier: GPL-3.0-or-later
cmake_minimum_required(VERSION 3.20)
project(maczite-finder VERSION 0.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

find_package(Qt6 6.6 REQUIRED COMPONENTS Core Gui Widgets Qml Quick QuickControls2 DBus)
find_package(KF6KIO REQUIRED)
find_package(KF6CoreAddons REQUIRED)
find_package(KF6Service REQUIRED)
find_package(KF6Solid REQUIRED)

add_executable(maczite-finder
    src/main.cpp src/finderbus.h src/foldermodel.cpp src/placesmodel.cpp src/thumbnails.cpp src/finderhost.cpp
    resources.qrc)
target_link_libraries(maczite-finder PRIVATE
    Qt6::Core Qt6::Gui Qt6::Widgets Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::DBus
    KF6::KIOCore KF6::KIOGui KF6::KIOWidgets KF6::KIOFileWidgets KF6::CoreAddons KF6::Service KF6::Solid)

include(GNUInstallDirs)
install(TARGETS maczite-finder RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
# Finder starts with the session and stays running (it is the desktop).
install(FILES maczite-finder-autostart.desktop DESTINATION ${CMAKE_INSTALL_FULL_SYSCONFDIR}/xdg/autostart RENAME maczite-finder.desktop)
install(FILES sounds/move-to-trash.wav sounds/drop.wav DESTINATION ${CMAKE_INSTALL_DATADIR}/maczite/sounds)
install(FILES org.maczite.Finder.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)

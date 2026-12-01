cmake_minimum_required(VERSION 3.16)
project(maczite_genie LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "" FORCE)
endif()

find_package(ECM REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${CMAKE_MODULE_PATH} ${ECM_MODULE_PATH})
include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)

# KWin::kwin's link interface needs these Qt targets to exist.
find_package(Qt6 6.6 REQUIRED COMPONENTS Core Gui Widgets DBus Quick OpenGL)
find_package(KF6 REQUIRED COMPONENTS Config)
find_package(KWin REQUIRED COMPONENTS kwineffects)

add_library(maczite_genie MODULE genie.cpp main.cpp)
target_link_libraries(maczite_genie PRIVATE KWin::kwin KF6::ConfigCore Qt6::Core Qt6::Gui)

install(TARGETS maczite_genie DESTINATION ${KDE_INSTALL_PLUGINDIR}/kwin/effects/plugins)

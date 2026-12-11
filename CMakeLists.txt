# SPDX-License-Identifier: Apache-2.0
cmake_minimum_required(VERSION 3.28)

project(cairn LANGUAGES C CXX)

# Cairn is an operating system, so its image installs under /usr (ADR-0038).
# The release preset keeps /usr/local, where provisioning puts its files.
if(CMAKE_INSTALL_PREFIX_INITIALIZED_TO_DEFAULT)
    set(CMAKE_INSTALL_PREFIX "/usr" CACHE PATH "Where cmake --install puts Cairn" FORCE)
endif()
include(cmake/CairnInstall.cmake)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

add_compile_options(-Wall -Wextra -Werror)
if(CMAKE_BUILD_TYPE STREQUAL "Debug")
    add_compile_options(-fsanitize=address,undefined -fno-omit-frame-pointer)
    add_link_options(-fsanitize=address,undefined -fno-omit-frame-pointer)
endif()

find_package(Qt6 REQUIRED COMPONENTS Quick QuickTest Test)
qt_standard_project_setup()
qt_policy(SET QTP0001 NEW)
set(QT_QML_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/qml")

enable_testing()
add_subdirectory(brand/qml/Cairn/Brand)
# Footpath, the terminal (ADR-0014): a submodule pinned to a tag. Its own
# tests run in its own repository.
set(FOOTPATH_BUILD_TESTS OFF)
add_subdirectory(external/footpath)
add_subdirectory(accounts)
add_subdirectory(launcher)
# The kiosk's volume bar, a program of its own beside the launcher (ADR-0064).
add_subdirectory(volumebar)
add_subdirectory(greeter)
add_subdirectory(guardian)
add_subdirectory(session)
add_subdirectory(provision)
add_subdirectory(cmake)

# SPDX-License-Identifier: Apache-2.0
# The kiosk's volume bar (ADR-0064): a program of its own, which labwc's
# autostart starts beside the launcher. It draws on a wlr-layer-shell
# surface through KDE's LayerShellQt, which Plasma brings. Only its QML
# module is used, and only when the bar runs, so there is no -devel to find:
# the build checks that the module is there.
if(NOT QT6_INSTALL_QML)
    message(FATAL_ERROR "Qt did not say where its QML modules are (QT6_INSTALL_QML)")
endif()
cmake_path(ABSOLUTE_PATH QT6_INSTALL_QML BASE_DIRECTORY "${QT6_INSTALL_PREFIX}"
    OUTPUT_VARIABLE qt_qml_dir)
if(NOT EXISTS "${qt_qml_dir}/org/kde/layershell/qmldir")
    message(FATAL_ERROR "The volume bar needs KDE's layer-shell-qt, which Plasma brings: "
        "dnf install layer-shell-qt")
endif()

set(volumebar_sources
    src/VolumeReading.h src/VolumeReading.cpp
    src/VolumeKeyWatch.h src/VolumeKeyWatch.cpp
    src/VolumeLook.h src/VolumeLook.cpp
)
set(volumebar_qml_files qml/Main.qml qml/VolumeBar.qml)
set_source_files_properties(qml/Main.qml PROPERTIES QT_RESOURCE_ALIAS Main.qml)
set_source_files_properties(qml/VolumeBar.qml PROPERTIES QT_RESOURCE_ALIAS VolumeBar.qml)

qt_add_executable(cairn-volume-bar src/main.cpp)
qt_add_qml_module(cairn-volume-bar
    URI Cairn.VolumeBar
    QML_FILES ${volumebar_qml_files}
    SOURCES ${volumebar_sources}
)
target_include_directories(cairn-volume-bar PRIVATE src)
target_link_libraries(cairn-volume-bar PRIVATE Qt6::Quick CairnBrand)

# Beside the launcher, with the same rpath to the brand's library; labwc's
# autostart runs the wrapper by name (ADR-0038).
set_target_properties(cairn-volume-bar PROPERTIES INSTALL_RPATH "${CAIRN_FULL_LIBDIR}")
install(TARGETS cairn-volume-bar RUNTIME DESTINATION "${CAIRN_LIBEXECDIR}")
configure_file(bin/cairn-volume-bar.in bin/cairn-volume-bar @ONLY)
install(PROGRAMS "${CMAKE_CURRENT_BINARY_DIR}/bin/cairn-volume-bar" DESTINATION "${CMAKE_INSTALL_BINDIR}")

qt_add_lupdate(
    SOURCE_TARGETS cairn-volume-bar
    TS_FILES i18n/volumebar_en.ts
    LUPDATE_TARGET volumebar_lupdate
)

qt_add_executable(tst_volumereading tests/tst_volumereading.cpp
    src/VolumeReading.h src/VolumeReading.cpp)
target_include_directories(tst_volumereading PRIVATE src)
target_link_libraries(tst_volumereading PRIVATE Qt6::Core Qt6::Test)
add_test(NAME volumereading COMMAND tst_volumereading)

qt_add_executable(tst_volumekeywatch tests/tst_volumekeywatch.cpp
    src/VolumeKeyWatch.h src/VolumeKeyWatch.cpp)
target_include_directories(tst_volumekeywatch PRIVATE src)
target_link_libraries(tst_volumekeywatch PRIVATE Qt6::Core Qt6::Test)
add_test(NAME volumekeywatch COMMAND tst_volumekeywatch)

qt_add_executable(tst_volumelook tests/tst_volumelook.cpp ${volumebar_sources})
target_include_directories(tst_volumelook PRIVATE src)
target_link_libraries(tst_volumelook PRIVATE Qt6::Qml Qt6::Test)
add_test(NAME volumelook COMMAND tst_volumelook)

# Compile the same module into the Quick Test host, the real Main.qml
# included. Each Quick Test host runs only its own file: the launcher's
# host reads every tst_*.qml under launcher/tests, so these live here.
qt_add_executable(tst_volumebar tests/tst_volumebar.cpp)
qt_add_qml_module(tst_volumebar
    URI Cairn.VolumeBar
    OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/tests/Cairn/VolumeBar"
    QML_FILES ${volumebar_qml_files}
    SOURCES ${volumebar_sources}
)
target_include_directories(tst_volumebar PRIVATE src)
target_link_libraries(tst_volumebar PRIVATE Qt6::Gui Qt6::QuickTest CairnBrand)
target_compile_definitions(tst_volumebar PRIVATE
    QUICK_TEST_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}/tests"
)
add_test(NAME volumebar COMMAND tst_volumebar -input "${CMAKE_CURRENT_SOURCE_DIR}/tests/tst_volumebar.qml")

# The wrapper labwc's autostart runs, as CMake made it, with stand-ins for
# the bar and for systemd-cat.
add_test(NAME volume_bar_wrapper
    COMMAND Python3::Interpreter "${CMAKE_CURRENT_SOURCE_DIR}/tests/test_wrapper.py"
        "${CMAKE_CURRENT_BINARY_DIR}/bin/cairn-volume-bar"
)

set_tests_properties(volumereading volumekeywatch volumelook volumebar volume_bar_wrapper PROPERTIES
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QML_IMPORT_PATH=${QT_QML_OUTPUT_DIRECTORY}"
)

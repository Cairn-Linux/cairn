# SPDX-License-Identifier: Apache-2.0
find_package(Qt6 REQUIRED COMPONENTS DBus LinguistTools WaylandClient)
find_package(PkgConfig REQUIRED)
pkg_get_variable(WLR_PROTOCOLS_DIR wlr-protocols pkgdatadir)
if(NOT WLR_PROTOCOLS_DIR)
    message(FATAL_ERROR "The launcher needs wlr-protocols-devel: dnf install wlr-protocols-devel")
endif()

# The client side of wlr-foreign-toplevel-management-unstable-v1, generated
# from the protocol XML that wlr-protocols-devel installs. It reports whether a
# window is hidden and which window it belongs to (ADR-0026). Only the window
# sources use it.
qt_add_library(cairn-foreign-toplevel STATIC
    src/ForeignToplevel.h src/ForeignToplevel.cpp
    src/ForeignToplevelList.h src/ForeignToplevelList.cpp
)
qt_generate_wayland_protocol_client_sources(cairn-foreign-toplevel
    FILES "${WLR_PROTOCOLS_DIR}/unstable/wlr-foreign-toplevel-management-unstable-v1.xml"
)
target_include_directories(cairn-foreign-toplevel PUBLIC src "${CMAKE_CURRENT_BINARY_DIR}")
# PRIVATE on purpose: the QML module targets that link this library would
# otherwise ask for a WaylandClient metatypes file Fedora does not ship.
target_link_libraries(cairn-foreign-toplevel PRIVATE Qt6::WaylandClient)

set(launcher_model_sources
    src/TileModel.h src/TileModel.cpp
    src/Manifest.h src/Manifest.cpp
    src/GamesFile.h src/GamesFile.cpp
    src/TileFiles.h src/TileFiles.cpp
    src/TilePicture.h src/TilePicture.cpp
    src/AppLauncher.h src/AppLauncher.cpp
    src/GrownUpLine.h src/GrownUpLine.cpp
    src/AppScope.h src/AppScope.cpp
    src/LaunchWindows.h src/LaunchWindows.cpp
    src/GiveUpWatch.h src/GiveUpWatch.cpp
    src/BootClock.h src/BootClock.cpp
    src/LogTail.h src/LogTail.cpp
    src/SteamAtLogin.h src/SteamAtLogin.cpp
    src/SteamContentLog.h src/SteamContentLog.cpp
    src/SteamGameWait.h src/SteamGameWait.cpp
    src/SteamJournalNote.h src/SteamJournalNote.cpp
    src/SteamLaunchLog.h src/SteamLaunchLog.cpp
    src/SteamLaunchRecord.h src/SteamLaunchRecord.cpp
    src/SteamQuestion.h src/SteamQuestion.cpp
    src/SteamQuestions.h src/SteamQuestions.cpp
    src/SteamReapers.h src/SteamReapers.cpp
    src/SteamRefusal.h src/SteamRefusal.cpp
    src/SteamRestart.h src/SteamRestart.cpp
    src/SteamSignIn.h src/SteamSignIn.cpp
    src/SteamStall.h src/SteamStall.cpp
    src/SteamStartup.h src/SteamStartup.cpp
    src/GridScroller.h src/GridScroller.cpp
    src/WheelRows.h src/WheelRows.cpp
    src/CloseRequest.h src/CloseRequest.cpp
    src/LogOut.h src/LogOut.cpp
    src/BatteryLook.h src/BatteryLook.cpp
)
# The reader of Steam's launch log and what it needs, for the tests that
# build only a few classes.
set(steam_launch_log_sources
    src/LogTail.h src/LogTail.cpp
    src/SteamLaunchLog.h src/SteamLaunchLog.cpp
    src/SteamQuestion.h src/SteamQuestion.cpp
    src/SteamRefusal.h src/SteamRefusal.cpp
)
# Needs a Wayland session to do anything, so it stays out of the model tests.
set(launcher_window_sources src/ForeignWindowList.h src/ForeignWindowList.cpp)
# What the launcher tells Footpath: the tiles are its doors.
set(launcher_terminal_sources src/DoorsFromTiles.h src/DoorsFromTiles.cpp)
# Reads UPower on the system bus (ADR-0034). Only the window and its tests
# need Qt DBus.
set(launcher_battery_sources src/UPowerDevice.h src/UPowerDevice.cpp)
set(launcher_qml_files qml/Main.qml qml/Tile.qml qml/GrownUpScreen.qml qml/LogOutScreen.qml
    qml/StartingScreen.qml qml/Battery.qml)
set_source_files_properties(qml/Main.qml PROPERTIES QT_RESOURCE_ALIAS Main.qml)
set_source_files_properties(qml/Tile.qml PROPERTIES QT_RESOURCE_ALIAS Tile.qml)
set_source_files_properties(qml/GrownUpScreen.qml PROPERTIES QT_RESOURCE_ALIAS GrownUpScreen.qml)
set_source_files_properties(qml/LogOutScreen.qml PROPERTIES QT_RESOURCE_ALIAS LogOutScreen.qml)
set_source_files_properties(qml/StartingScreen.qml PROPERTIES QT_RESOURCE_ALIAS StartingScreen.qml)
set_source_files_properties(qml/Battery.qml PROPERTIES QT_RESOURCE_ALIAS Battery.qml)

qt_add_executable(cairn-launcher src/main.cpp)
qt_add_qml_module(cairn-launcher
    URI Cairn.Launcher
    QML_FILES ${launcher_qml_files}
    SOURCES ${launcher_model_sources} ${launcher_window_sources} ${launcher_terminal_sources}
        ${launcher_battery_sources}
)
target_include_directories(cairn-launcher PRIVATE src)
target_link_libraries(cairn-launcher PRIVATE Qt6::Quick Qt6::DBus CairnBrand cairn-foreign-toplevel
    footpath footpathplugin)

# Installed beside its one shared library's directory, which it finds
# through its rpath; the session starts it through the wrapper (ADR-0038).
set_target_properties(cairn-launcher PROPERTIES INSTALL_RPATH "${CAIRN_FULL_LIBDIR}")
install(TARGETS cairn-launcher RUNTIME DESTINATION "${CAIRN_LIBEXECDIR}")
install(TARGETS CairnBrand LIBRARY DESTINATION "${CAIRN_LIBDIR}")
configure_file(bin/cairn-launcher.in bin/cairn-launcher @ONLY)
install(PROGRAMS "${CMAKE_CURRENT_BINARY_DIR}/bin/cairn-launcher" DESTINATION "${CMAKE_INSTALL_BINDIR}")
cairn_install_file(SOURCE ../provision/manifest.json DESTINATION "${CAIRN_DATADIR}" MODE 644)

qt_add_lupdate(
    SOURCE_TARGETS cairn-launcher
    TS_FILES i18n/launcher_en.ts
    LUPDATE_TARGET launcher_lupdate
)

qt_add_executable(tst_tilemodel tests/tst_tilemodel.cpp ${launcher_model_sources})
target_include_directories(tst_tilemodel PRIVATE src)
target_link_libraries(tst_tilemodel PRIVATE Qt6::Qml Qt6::Test)
add_test(NAME tilemodel COMMAND tst_tilemodel)

qt_add_executable(tst_manifest tests/tst_manifest.cpp ${launcher_model_sources})
target_include_directories(tst_manifest PRIVATE src)
target_link_libraries(tst_manifest PRIVATE Qt6::Qml Qt6::Test)
# The manifest the image and provisioning install, whose Draw command one
# test pins (ADR-0019).
target_compile_definitions(tst_manifest PRIVATE
    CAIRN_MANIFEST_JSON="${PROJECT_SOURCE_DIR}/provision/manifest.json"
)
add_test(NAME manifest COMMAND tst_manifest)

qt_add_executable(tst_tilefiles tests/tst_tilefiles.cpp ${launcher_model_sources})
target_include_directories(tst_tilefiles PRIVATE src)
target_link_libraries(tst_tilefiles PRIVATE Qt6::Qml Qt6::Test)
# A picture inside the test program, :/pictures/1001.jpg, for the rule to
# refuse: a game's picture is a file on the computer.
qt_add_resources(tst_tilefiles "picture_fixture" PREFIX "/pictures" BASE tests/fixtures
    FILES tests/fixtures/1001.jpg)
add_test(NAME tilefiles COMMAND tst_tilefiles)

qt_add_executable(tst_applauncher tests/tst_applauncher.cpp ${launcher_model_sources})
target_include_directories(tst_applauncher PRIVATE src)
target_link_libraries(tst_applauncher PRIVATE Qt6::Qml Qt6::Test)
add_test(NAME applauncher COMMAND tst_applauncher)

qt_add_executable(tst_grownupline tests/tst_grownupline.cpp ${launcher_model_sources})
target_include_directories(tst_grownupline PRIVATE src)
target_link_libraries(tst_grownupline PRIVATE Qt6::Qml Qt6::Test)
add_test(NAME grownupline COMMAND tst_grownupline)

qt_add_executable(tst_launchwindows tests/tst_launchwindows.cpp src/LaunchWindows.h src/LaunchWindows.cpp)
target_include_directories(tst_launchwindows PRIVATE src)
target_link_libraries(tst_launchwindows PRIVATE Qt6::Core Qt6::Test)
add_test(NAME launchwindows COMMAND tst_launchwindows)

qt_add_executable(tst_steamgamewait tests/tst_steamgamewait.cpp
    src/SteamGameWait.h src/SteamGameWait.cpp src/SteamJournalNote.h src/SteamJournalNote.cpp
    src/SteamSignIn.h src/SteamSignIn.cpp src/SteamStartup.h src/SteamStartup.cpp
    src/SteamContentLog.h src/SteamContentLog.cpp src/SteamStall.h src/SteamStall.cpp
    src/SteamReapers.h src/SteamReapers.cpp src/SteamQuestions.h src/SteamQuestions.cpp
    ${steam_launch_log_sources})
target_include_directories(tst_steamgamewait PRIVATE src)
target_link_libraries(tst_steamgamewait PRIVATE Qt6::Core Qt6::Test)
add_test(NAME steamgamewait COMMAND tst_steamgamewait)

qt_add_executable(tst_steamjournalnote tests/tst_steamjournalnote.cpp
    src/SteamJournalNote.h src/SteamJournalNote.cpp src/SteamQuestion.h src/SteamQuestion.cpp
    src/SteamRefusal.h src/SteamRefusal.cpp)
target_include_directories(tst_steamjournalnote PRIVATE src)
target_link_libraries(tst_steamjournalnote PRIVATE Qt6::Core Qt6::Test)
add_test(NAME steamjournalnote COMMAND tst_steamjournalnote)

# Every record the launcher can write is in the fixture Family's reader is
# tested against too, so the two cannot drift apart (ADR-0065).
qt_add_executable(tst_steamlaunchrecord tests/tst_steamlaunchrecord.cpp
    src/SteamLaunchRecord.h src/SteamLaunchRecord.cpp
    src/SteamJournalNote.h src/SteamJournalNote.cpp src/SteamQuestion.h src/SteamQuestion.cpp
    src/SteamRefusal.h src/SteamRefusal.cpp)
target_include_directories(tst_steamlaunchrecord PRIVATE src)
target_link_libraries(tst_steamlaunchrecord PRIVATE Qt6::Core Qt6::Test)
target_compile_definitions(tst_steamlaunchrecord PRIVATE
    FIXTURES="${CMAKE_CURRENT_SOURCE_DIR}/tests/fixtures")
add_test(NAME steamlaunchrecord COMMAND tst_steamlaunchrecord)

qt_add_executable(tst_steamreapers tests/tst_steamreapers.cpp src/SteamReapers.h src/SteamReapers.cpp)
target_include_directories(tst_steamreapers PRIVATE src)
target_link_libraries(tst_steamreapers PRIVATE Qt6::Core Qt6::Test)
add_test(NAME steamreapers COMMAND tst_steamreapers)

qt_add_executable(tst_steamstall tests/tst_steamstall.cpp
    src/SteamStall.h src/SteamStall.cpp src/SteamContentLog.h src/SteamContentLog.cpp
    ${steam_launch_log_sources})
target_include_directories(tst_steamstall PRIVATE src)
target_link_libraries(tst_steamstall PRIVATE Qt6::Core Qt6::Test)
add_test(NAME steamstall COMMAND tst_steamstall)

qt_add_executable(tst_steamquestions tests/tst_steamquestions.cpp
    src/SteamQuestions.h src/SteamQuestions.cpp ${steam_launch_log_sources})
target_include_directories(tst_steamquestions PRIVATE src)
target_link_libraries(tst_steamquestions PRIVATE Qt6::Core Qt6::Test)
add_test(NAME steamquestions COMMAND tst_steamquestions)

qt_add_executable(tst_logtail tests/tst_logtail.cpp src/LogTail.h src/LogTail.cpp)
target_include_directories(tst_logtail PRIVATE src)
target_link_libraries(tst_logtail PRIVATE Qt6::Core Qt6::Test)
add_test(NAME logtail COMMAND tst_logtail)

qt_add_executable(tst_steamquestion tests/tst_steamquestion.cpp
    src/SteamQuestion.h src/SteamQuestion.cpp)
target_include_directories(tst_steamquestion PRIVATE src)
target_link_libraries(tst_steamquestion PRIVATE Qt6::Core Qt6::Test)
add_test(NAME steamquestion COMMAND tst_steamquestion)

qt_add_executable(tst_steamrefusal tests/tst_steamrefusal.cpp
    src/SteamRefusal.h src/SteamRefusal.cpp)
target_include_directories(tst_steamrefusal PRIVATE src)
target_link_libraries(tst_steamrefusal PRIVATE Qt6::Core Qt6::Test)
add_test(NAME steamrefusal COMMAND tst_steamrefusal)

qt_add_executable(tst_steamlaunchlog tests/tst_steamlaunchlog.cpp
    ${steam_launch_log_sources})
target_include_directories(tst_steamlaunchlog PRIVATE src)
target_link_libraries(tst_steamlaunchlog PRIVATE Qt6::Core Qt6::Test)
add_test(NAME steamlaunchlog COMMAND tst_steamlaunchlog)

# The moment a time in Steam's logs means where the clocks change, and what
# each reader of those logs makes of it (#248). CTest sets the zone for this
# program alone, before it starts, so no other test runs in it and nothing
# changes the zone while Qt runs. The zone is Mountain time as a POSIX rule,
# which needs no time-zone database: the image's build stage may run the
# tests where there is none. Run in any other zone, the program skips, and
# CTest shows it as skipped.
qt_add_executable(tst_steamlogtime tests/tst_steamlogtime.cpp
    src/SteamContentLog.h src/SteamContentLog.cpp src/SteamStall.h src/SteamStall.cpp
    src/SteamStartup.h src/SteamStartup.cpp src/SteamSignIn.h src/SteamSignIn.cpp
    ${steam_launch_log_sources})
target_include_directories(tst_steamlogtime PRIVATE src)
target_link_libraries(tst_steamlogtime PRIVATE Qt6::Core Qt6::Test)
add_test(NAME steamlogtime COMMAND tst_steamlogtime)
set_tests_properties(steamlogtime PROPERTIES
    ENVIRONMENT "TZ=MST7MDT,M3.2.0,M11.1.0"
    SKIP_REGULAR_EXPRESSION "SKIP   : "
)

qt_add_executable(tst_steamcontentlog tests/tst_steamcontentlog.cpp
    src/SteamContentLog.h src/SteamContentLog.cpp ${steam_launch_log_sources})
target_include_directories(tst_steamcontentlog PRIVATE src)
target_link_libraries(tst_steamcontentlog PRIVATE Qt6::Core Qt6::Test)
add_test(NAME steamcontentlog COMMAND tst_steamcontentlog)

qt_add_executable(tst_steamstartup tests/tst_steamstartup.cpp
    src/SteamStartup.h src/SteamStartup.cpp ${steam_launch_log_sources})
target_include_directories(tst_steamstartup PRIVATE src)
target_link_libraries(tst_steamstartup PRIVATE Qt6::Core Qt6::Test)
add_test(NAME steamstartup COMMAND tst_steamstartup)

qt_add_executable(tst_steamsignin tests/tst_steamsignin.cpp
    src/SteamSignIn.h src/SteamSignIn.cpp src/SteamStartup.h src/SteamStartup.cpp
    ${steam_launch_log_sources})
target_include_directories(tst_steamsignin PRIVATE src)
target_link_libraries(tst_steamsignin PRIVATE Qt6::Core Qt6::Test)
add_test(NAME steamsignin COMMAND tst_steamsignin)

qt_add_executable(tst_giveupwatch tests/tst_giveupwatch.cpp ${launcher_model_sources})
target_include_directories(tst_giveupwatch PRIVATE src)
target_link_libraries(tst_giveupwatch PRIVATE Qt6::Qml Qt6::Test)
add_test(NAME giveupwatch COMMAND tst_giveupwatch)

qt_add_executable(tst_steamatlogin tests/tst_steamatlogin.cpp ${launcher_model_sources})
target_include_directories(tst_steamatlogin PRIVATE src)
target_link_libraries(tst_steamatlogin PRIVATE Qt6::Qml Qt6::Test)
add_test(NAME steamatlogin COMMAND tst_steamatlogin)

# Against stand-ins for steam, systemctl and systemd-run on PATH, so the test
# never stops or starts a real Steam.
qt_add_executable(tst_steamrestart tests/tst_steamrestart.cpp ${launcher_model_sources})
target_include_directories(tst_steamrestart PRIVATE src)
target_link_libraries(tst_steamrestart PRIVATE Qt6::Qml Qt6::Test)
add_test(NAME steamrestart COMMAND tst_steamrestart)

qt_add_executable(tst_appscope tests/tst_appscope.cpp src/AppScope.h src/AppScope.cpp)
target_include_directories(tst_appscope PRIVATE src)
target_link_libraries(tst_appscope PRIVATE Qt6::Core Qt6::Test)
add_test(NAME appscope COMMAND tst_appscope)

qt_add_executable(tst_gridscroller tests/tst_gridscroller.cpp ${launcher_model_sources})
target_include_directories(tst_gridscroller PRIVATE src)
target_link_libraries(tst_gridscroller PRIVATE Qt6::Qml Qt6::Test)
add_test(NAME gridscroller COMMAND tst_gridscroller)

qt_add_executable(tst_wheelrows tests/tst_wheelrows.cpp src/WheelRows.h src/WheelRows.cpp)
target_include_directories(tst_wheelrows PRIVATE src)
target_link_libraries(tst_wheelrows PRIVATE Qt6::Core Qt6::Test)
add_test(NAME wheelrows COMMAND tst_wheelrows)

qt_add_executable(tst_closerequest tests/tst_closerequest.cpp ${launcher_model_sources})
target_include_directories(tst_closerequest PRIVATE src)
target_link_libraries(tst_closerequest PRIVATE Qt6::Qml Qt6::Test)
add_test(NAME closerequest COMMAND tst_closerequest)

qt_add_executable(tst_logout tests/tst_logout.cpp ${launcher_model_sources})
target_include_directories(tst_logout PRIVATE src)
target_link_libraries(tst_logout PRIVATE Qt6::Qml Qt6::Test)
target_compile_definitions(tst_logout PRIVATE
    LOG_OUT_FIXTURE="${CMAKE_CURRENT_SOURCE_DIR}/tests/fixtures/log-out"
)
add_test(NAME logout COMMAND tst_logout)

qt_add_executable(tst_batterylook tests/tst_batterylook.cpp ${launcher_model_sources})
target_include_directories(tst_batterylook PRIVATE src)
target_link_libraries(tst_batterylook PRIVATE Qt6::Qml Qt6::Test)
add_test(NAME batterylook COMMAND tst_batterylook)

# Against a stand-in UPower on a session bus of its own, so the test never
# reads this computer's battery or reaches its real buses.
find_program(DBUS_RUN_SESSION dbus-run-session REQUIRED)
qt_add_executable(tst_upowerdevice tests/tst_upowerdevice.cpp ${launcher_battery_sources})
target_include_directories(tst_upowerdevice PRIVATE src)
target_link_libraries(tst_upowerdevice PRIVATE Qt6::DBus Qt6::Qml Qt6::Test)
add_test(NAME upowerdevice COMMAND "${DBUS_RUN_SESSION}" -- $<TARGET_FILE:tst_upowerdevice>)

qt_add_executable(tst_foreignwindowlist tests/tst_foreignwindowlist.cpp ${launcher_window_sources})
target_include_directories(tst_foreignwindowlist PRIVATE src)
target_link_libraries(tst_foreignwindowlist PRIVATE Qt6::Gui Qt6::Qml Qt6::Test cairn-foreign-toplevel)
add_test(NAME foreignwindowlist COMMAND tst_foreignwindowlist)

qt_add_executable(tst_tokens_loaded tests/tst_tokens_loaded.cpp)
target_link_libraries(tst_tokens_loaded PRIVATE Qt6::Quick Qt6::Test CairnBrand)
target_compile_definitions(tst_tokens_loaded PRIVATE
    CAIRN_TOKENS_JSON="${PROJECT_SOURCE_DIR}/brand/tokens.json"
)
add_test(NAME tokens_loaded COMMAND tst_tokens_loaded)

qt_add_executable(tst_doorsfromtiles tests/tst_doorsfromtiles.cpp
    ${launcher_model_sources} ${launcher_terminal_sources})
target_include_directories(tst_doorsfromtiles PRIVATE src)
target_link_libraries(tst_doorsfromtiles PRIVATE Qt6::Qml Qt6::Test footpath footpathplugin)
add_test(NAME doorsfromtiles COMMAND tst_doorsfromtiles)

# kidscan's own manifest and games file, read by the launcher (#97,
# ADR-0033). The first test scans a synthetic Steam library and writes both
# files, with stand-in pictures in a folder beside the games file, which
# the launcher finds by app id (ADR-0047); CTest always runs it before the
# second, which reads them, because one sets up the fixture the other needs.
find_package(Python3 REQUIRED COMPONENTS Interpreter)
set(kidscan_manifest "${CMAKE_CURRENT_BINARY_DIR}/kidscan-roundtrip.json")
set(kidscan_games "${CMAKE_CURRENT_BINARY_DIR}/kidscan-roundtrip-games.json")
add_test(NAME kidscan_writes_manifest
    COMMAND Python3::Interpreter
        "${PROJECT_SOURCE_DIR}/tools/kidscan/tests/roundtrip_manifest.py" "${kidscan_manifest}"
        "${kidscan_games}"
)
set_tests_properties(kidscan_writes_manifest PROPERTIES FIXTURES_SETUP kidscan_manifest)
qt_add_executable(tst_kidscanmanifest tests/tst_kidscanmanifest.cpp ${launcher_model_sources})
target_include_directories(tst_kidscanmanifest PRIVATE src)
target_link_libraries(tst_kidscanmanifest PRIVATE Qt6::Qml Qt6::Test)
add_test(NAME launcher_reads_kidscan COMMAND tst_kidscanmanifest)
# The wrapper the kiosk session starts, as CMake made it, with stand-ins
# for the launcher and the system's commands (ADR-0041).
add_test(NAME launcher_wrapper
    COMMAND Python3::Interpreter "${CMAKE_CURRENT_SOURCE_DIR}/tests/test_wrapper.py"
        "${CMAKE_CURRENT_BINARY_DIR}/bin/cairn-launcher"
)
set_tests_properties(launcher_reads_kidscan PROPERTIES
    FIXTURES_REQUIRED kidscan_manifest
    ENVIRONMENT "KIDSCAN_MANIFEST=${kidscan_manifest};KIDSCAN_GAMES=${kidscan_games};KIDSCAN_PICTURES=${CMAKE_CURRENT_BINARY_DIR}/kidscan-roundtrip-games-pictures"
)

# Compile the same module into the Quick Test host, including the real Main.qml.
qt_add_executable(tst_navigation tests/tst_navigation.cpp)
qt_add_qml_module(tst_navigation
    URI Cairn.Launcher
    OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/tests/Cairn/Launcher"
    QML_FILES ${launcher_qml_files}
    SOURCES ${launcher_model_sources} ${launcher_window_sources} ${launcher_terminal_sources}
        ${launcher_battery_sources}
)
target_include_directories(tst_navigation PRIVATE src)
target_link_libraries(tst_navigation PRIVATE Qt6::Gui Qt6::DBus Qt6::QuickTest CairnBrand
    cairn-foreign-toplevel footpath footpathplugin)
# A stand-in for a game's picture where the picture step would copy one, by
# its app id (ADR-0047): the brand's own mark, so no game's art is part of
# the tests.
set(launcher_stand_in_pictures "${CMAKE_CURRENT_BINARY_DIR}/tests/game-pictures")
configure_file("${PROJECT_SOURCE_DIR}/brand/mark.svg" "${launcher_stand_in_pictures}/1001.jpg"
    COPYONLY)
target_compile_definitions(tst_navigation PRIVATE
    QUICK_TEST_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}/tests"
    STAND_IN_PICTURES="${launcher_stand_in_pictures}"
)
add_test(NAME navigation COMMAND tst_navigation)

set_tests_properties(tilemodel manifest tilefiles applauncher grownupline appscope launchwindows giveupwatch steamatlogin steamrestart gridscroller wheelrows closerequest logout batterylook upowerdevice foreignwindowlist tokens_loaded doorsfromtiles navigation PROPERTIES
    ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QML_IMPORT_PATH=${QT_QML_OUTPUT_DIRECTORY}"
)

# These three write Steam's log lines from the clock, and the code they test
# reads the clock itself. In UTC no hour comes twice or is skipped, so they
# pass at any hour of the year; the hours the clocks change in have a test
# of their own (steamlogtime, #248). APPEND keeps the settings above.
set_property(TEST applauncher grownupline steamgamewait APPEND PROPERTY ENVIRONMENT "TZ=UTC")

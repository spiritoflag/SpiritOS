#!/usr/bin/env python3
"""Turns KWin's blur effect into a plugin of its own, "spiritblur", that also
blurs behind translucent windows which did not ask for it (the opacity is set
by the KWin script org.spiritos.glass). Stops if the source changed."""
import json
import pathlib
import sys

d = pathlib.Path(sys.argv[1])


def sub(name, pairs):
    f = d / name
    s = f.read_text(encoding="utf-8")
    for old, new in pairs:
        if s.count(old) != 1:
            sys.exit(f"{name}: expected once, found {s.count(old)}x: {old!r}")
        s = s.replace(old, new)
    f.write_text(s, encoding="utf-8")


sub("blur.cpp", [
    ("    if (content.has_value() || frame.has_value()) {\n        BlurEffectData &data",
     """    if (!content.has_value() && w->opacity() < 1.0 && !w->isFullScreen() && (w->isNormalWindow() || w->isDialog())) {
        content = RegionF(); // the whole window
    }

    if (content.has_value() || frame.has_value()) {
        BlurEffectData &data"""),
    ("    connect(w, &EffectWindow::windowDecorationChanged, this, [this, w]() {\n",
     """    connect(w, &EffectWindow::windowOpacityChanged, this, [this, w]() {
        updateBlurRegion(w);
    });
    connect(w, &EffectWindow::windowFullScreenChanged, this, [this, w]() {
        updateBlurRegion(w);
    });
    connect(w, &EffectWindow::windowDecorationChanged, this, [this, w]() {
"""),
    ("    // Must initialize resources manually because the effect is a static lib.\n    Q_INIT_RESOURCE(blur);\n",
     "    Q_INIT_RESOURCE(blur);\n"),
])
sub("main.cpp", [('"metadata.json.stripped"', '"metadata.json"')])
(d / "metadata.json").write_text(json.dumps({
    "KPlugin": {"Id": "spiritblur", "Name": "Spirit Glass Blur", "Category": "Appearance", "License": "GPL",
                "Description": "Frosted glass behind translucent windows", "EnabledByDefault": True},
    "org.kde.kwin.effect": {"enabledByDefaultMethod": True}}, indent=1))
(d / "CMakeLists.txt").write_text("""cmake_minimum_required(VERSION 3.20)
project(spiritblur CXX)
set(CMAKE_CXX_STANDARD 23)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
find_package(ECM REQUIRED NO_MODULE)
list(APPEND CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)
find_package(Qt6 REQUIRED COMPONENTS Core Gui Widgets DBus Quick)
find_package(KF6 REQUIRED COMPONENTS Config CoreAddons)
find_package(KDecoration3 REQUIRED)
find_package(KWin REQUIRED)
set(CMAKE_LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin)
set(blur_SOURCES blur.cpp blur.qrc main.cpp)
kconfig_add_kcfg_files(blur_SOURCES blurconfig.kcfgc)
kcoreaddons_add_plugin(spiritblur SOURCES ${blur_SOURCES} INSTALL_NAMESPACE "kwin/effects/plugins")
target_compile_options(spiritblur PRIVATE -Wno-error)
target_compile_definitions(spiritblur PRIVATE KWIN_BUILD_X11=1)
target_include_directories(spiritblur PRIVATE /usr/include/kwin)
target_link_libraries(spiritblur PRIVATE KWin::kwin KF6::ConfigGui KF6::CoreAddons KDecoration3::KDecoration xcb)
""")
print("blur patched")

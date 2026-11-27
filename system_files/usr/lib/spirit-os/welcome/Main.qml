import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ApplicationWindow {
    id: win
    visible: true
    width: 1000; height: 660
    minimumWidth: 860; minimumHeight: 560
    title: win.t("Welcome")
    // Glass like the other windows: the desktop shows through, blurred by KWin.
    color: "transparent"
    font.family: "Inter"
    font.pixelSize: 14

    property int page: 0
    property var picked: ({})   // app id -> true (install) or false (remove)
    // Follows light and dark mode, also when it changes while the window is open.
    readonly property bool dark: B.dark
    readonly property color bg: dark ? Qt.rgba(0.114, 0.125, 0.153, 0.80) : Qt.rgba(0.953, 0.965, 0.984, 0.80)
    readonly property color side: dark ? Qt.rgba(0, 0, 0, 0.22) : Qt.rgba(1, 1, 1, 0.38)
    readonly property color ink: dark ? "#f5f5f7" : "#1b1b1f"
    readonly property color dim: dark ? "#a9aeb8" : "#4a4e57"
    readonly property color accent: dark ? "#4ca0ff" : "#0a6cff"
    readonly property color accentHover: dark ? "#62acff" : "#2a80ff"
    readonly property color accentDown: dark ? "#3b87d8" : "#0058d6"
    readonly property color onAccent: dark ? "#06121f" : "#ffffff"
    readonly property color onAccentDim: dark ? "#0d2a4a" : "#dce9ff"
    readonly property color card: dark ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(1, 1, 1, 0.60)
    readonly property color cardHover: dark ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.85)
    readonly property color cardDown: dark ? Qt.rgba(1, 1, 1, 0.03) : Qt.rgba(1, 1, 1, 0.45)
    readonly property color line: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.10)
    readonly property color hover: dark ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.05)
    readonly property color selected: dark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.08)
    readonly property color toggleLine: dark ? "#8f95a1" : "#7b808b"
    readonly property color knob: dark ? "#c8ccd4" : "#5b606a"
    readonly property color warn: dark ? "#ffb95a" : "#9a5200"
    readonly property color bad: dark ? "#ff8a7d" : "#be2618"
    readonly property color off: dark ? "#5a6372" : "#b8bec8"

    // The text in the language of the account (see i18n.py); %1 becomes v.
    function t(s, v) { const x = B.tr[s] || s; return v === undefined ? x : x.replace("%1", v); }
    function want(id, installed) { return id in picked ? picked[id] : installed; }
    function toggle(id, installed) {
        const p = Object.assign({}, picked);
        if (want(id, installed) === installed) p[id] = !installed; else delete p[id];
        picked = p;
    }
    readonly property int changes: Object.keys(picked).length

    component Tile: Button {
        id: t
        property string glyph: ""
        property string sub: ""
        property bool big: false
        Layout.fillWidth: true
        Layout.preferredHeight: big ? 86 : 74
        contentItem: RowLayout {
            spacing: 14
            Label { text: t.glyph; font.pixelSize: t.big ? 30 : 24; Layout.leftMargin: 6 }
            ColumnLayout {
                spacing: 2; Layout.fillWidth: true
                Label { text: t.text; color: t.big ? win.onAccent : win.ink; font.pixelSize: t.big ? 17 : 15; font.weight: Font.DemiBold }
                Label { text: t.sub; color: t.big ? win.onAccentDim : win.dim; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            }
        }
        background: Rectangle {
            radius: 8
            color: t.big ? (t.down ? win.accentDown : t.hovered ? win.accentHover : win.accent) : (t.down ? win.cardDown : t.hovered ? win.cardHover : win.card)
            border.color: t.activeFocus ? win.accent : win.line
        }
    }
    component NavItem: ItemDelegate {
        id: n
        property int index: 0
        property string glyph: ""
        Layout.fillWidth: true; height: 40
        onClicked: win.page = index
        contentItem: Label { text: n.glyph + "   " + n.text; color: win.ink; verticalAlignment: Text.AlignVCenter; leftPadding: 10 }
        background: Rectangle {
            radius: 6; color: win.page === n.index ? win.selected : n.hovered ? win.hover : "transparent"
            Rectangle { visible: win.page === n.index; x: 2; anchors.verticalCenter: parent.verticalCenter; width: 3; height: 18; radius: 2; color: win.accent }
        }
    }
    component Toggle: Switch {
        id: s
        indicator: Rectangle {
            implicitWidth: 42; implicitHeight: 22; radius: 11; anchors.verticalCenter: parent.verticalCenter
            color: s.checked ? win.accent : "transparent"; border.color: s.checked ? win.accent : win.toggleLine
            Rectangle { width: 12; height: 12; radius: 6; y: 5; x: s.checked ? 25 : 5; color: s.checked ? win.onAccent : win.knob }
        }
    }
    component Setting: RowLayout {
        property alias title: tl.text
        property alias text: tx.text
        property alias checked: sw.checked
        signal toggled(bool on)
        Layout.fillWidth: true
        spacing: 16
        ColumnLayout {
            Layout.fillWidth: true; spacing: 2
            Label { id: tl; color: win.ink; font.pixelSize: 15 }
            Label { id: tx; color: win.dim; font.pixelSize: 12; wrapMode: Text.WordWrap; Layout.fillWidth: true }
        }
        Toggle { id: sw; onToggled: parent.toggled(checked) }
    }

    Rectangle { anchors.fill: parent; color: win.bg }
    RowLayout {
        anchors.fill: parent
        spacing: 0
        // --- left: navigation ---
        Rectangle {
            Layout.preferredWidth: 220; Layout.fillHeight: true; color: win.side
            ColumnLayout {
                anchors { fill: parent; margins: 14 }
                spacing: 4
                RowLayout {
                    spacing: 10; Layout.bottomMargin: 18; Layout.topMargin: 6
                    Image { source: logo; sourceSize.height: 30; Layout.preferredHeight: 30; Layout.preferredWidth: 30; fillMode: Image.PreserveAspectFit }
                    ColumnLayout {
                        spacing: 0
                        Label { text: "Spirit OS"; color: win.ink; font.pixelSize: 18; font.weight: Font.DemiBold }
                        Label { text: win.t("Based on Bazzite"); color: win.dim; font.pixelSize: 11 }
                    }
                }
                NavItem { index: 0; glyph: "🏠"; text: win.t("Welcome") }
                NavItem { index: 1; glyph: "📦"; text: win.t("Apps") }
                NavItem { index: 2; glyph: "🔧"; text: win.t("Settings") }
                Item { Layout.fillHeight: true }
                RowLayout {
                    Label { text: win.t("Show at startup"); color: win.dim; Layout.fillWidth: true; font.pixelSize: 13; wrapMode: Text.WordWrap }
                    Toggle { checked: B.showAtStart; onToggled: B.setShowAtStart(checked) }
                }
            }
        }
        StackLayout {
            Layout.fillWidth: true; Layout.fillHeight: true
            currentIndex: win.page

            // --- welcome ---
            ScrollView {
                clip: true
                contentWidth: availableWidth
                ColumnLayout {
                    width: parent.width
                    spacing: 14
                    ColumnLayout {
                        Layout.margins: 34; Layout.bottomMargin: 0; spacing: 8
                        Label { text: win.t("Welcome to Spirit OS"); color: win.ink; font.pixelSize: 28; font.weight: Font.DemiBold; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                        Label {
                            Layout.fillWidth: true; wrapMode: Text.WordWrap; color: win.dim; lineHeight: 1.25
                            text: B.live ? win.t("You are trying Spirit OS from the USB stick. Nothing on this PC changes until you install it. User: spirit, password: spirit.")
                                         : win.t("Everything is ready: your games, Windows programs and files. Here are a few places to start.")
                        }
                    }
                    GridLayout {
                        Layout.margins: 34; Layout.topMargin: 6
                        columns: 2; columnSpacing: 12; rowSpacing: 12
                        Tile { visible: B.live; big: true; Layout.columnSpan: 2; glyph: "💿"; text: win.t("Install Spirit OS"); sub: win.t("Put Spirit OS on this PC, next to Windows or instead of it"); onClicked: B.run("install") }
                        Tile { glyph: "📦"; text: win.t("Install apps"); sub: win.t("Browsers, chat, music, office and more, with one click"); onClicked: win.page = 1 }
                        Tile { glyph: "🛒"; text: win.t("Store"); sub: win.t("Find any other app"); onClicked: B.run("store") }
                        Tile { glyph: "🎮"; text: "Steam"; sub: win.t("Your games; Windows games run through Proton"); onClicked: B.run("steam") }
                        Tile { glyph: "🪟"; text: win.t("Windows programs"); sub: win.t("Double-click any .exe to install it. Settings here"); onClicked: B.run("winapps") }
                        Tile { glyph: "🔄"; text: win.t("System update"); sub: win.t("Spirit OS, drivers and apps"); onClicked: B.run("update") }
                        Tile { glyph: "💻"; text: win.t("This PC"); sub: win.t("Your drives: C:, D: and the others"); onClicked: B.run("pc") }
                        Tile { glyph: "🔧"; text: win.t("Settings"); sub: win.t("Display, sound, network, accounts"); onClicked: B.run("settings") }
                        Tile { glyph: "📊"; text: win.t("About this PC"); sub: win.t("Processor, graphics card, memory"); onClicked: B.run("about") }
                    }
                }
            }

            // --- apps ---
            ColumnLayout {
                spacing: 0
                ColumnLayout {
                    Layout.margins: 34; Layout.bottomMargin: 12; spacing: 6
                    Label { text: win.t("Install apps"); color: win.ink; font.pixelSize: 26; font.weight: Font.DemiBold }
                    Label { text: win.t("Tick what you want, untick what you want removed, then Apply. Apps come from Flathub and need the internet.")
                            color: win.dim; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                }
                ScrollView {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                    contentWidth: availableWidth
                    enabled: !B.busy
                    ColumnLayout {
                        width: parent.width
                        spacing: 6
                        Repeater {
                            model: B.categories
                            ColumnLayout {
                                required property var modelData
                                Layout.leftMargin: 34; Layout.rightMargin: 34; Layout.topMargin: 10
                                spacing: 4
                                Label { text: modelData.name; color: win.accent; font.pixelSize: 15; font.weight: Font.DemiBold; Layout.bottomMargin: 4 }
                                Repeater {
                                    model: modelData.apps
                                    ItemDelegate {
                                        id: row
                                        required property var modelData
                                        Layout.fillWidth: true; height: 48
                                        onClicked: win.toggle(modelData.id, modelData.installed)
                                        contentItem: RowLayout {
                                            spacing: 12
                                            Rectangle {
                                                width: 20; height: 20; radius: 4
                                                readonly property bool on: win.want(row.modelData.id, row.modelData.installed)
                                                color: on ? win.accent : "transparent"; border.color: on ? win.accent : win.toggleLine
                                                Label { anchors.centerIn: parent; visible: parent.on; text: "✓"; color: win.onAccent }
                                            }
                                            ColumnLayout {
                                                spacing: 0; Layout.fillWidth: true
                                                Label { text: row.modelData.name; color: win.ink }
                                                Label { text: row.modelData.text; color: win.dim; font.pixelSize: 12; elide: Text.ElideRight; Layout.fillWidth: true }
                                            }
                                            Label {
                                                color: row.modelData.id in win.picked ? win.warn : win.dim; font.pixelSize: 12
                                                text: row.modelData.id in win.picked ? (win.picked[row.modelData.id] ? win.t("will be installed") : win.t("will be removed"))
                                                                                    : row.modelData.installed ? win.t("installed") : ""
                                            }
                                        }
                                        background: Rectangle { radius: 6; color: row.hovered ? win.hover : "transparent" }
                                    }
                                }
                            }
                        }
                        Item { Layout.preferredHeight: 10 }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 64; color: win.side
                    RowLayout {
                        anchors { fill: parent; leftMargin: 34; rightMargin: 24 }
                        BusyIndicator { visible: B.busy; running: B.busy; Layout.preferredHeight: 30; Layout.preferredWidth: 30 }
                        Label {
                            Layout.fillWidth: true; elide: Text.ElideRight
                            color: B.error ? win.bad : win.dim
                            text: B.busy ? win.t(B.log.startsWith("install:") ? "Installing %1 …" : "Removing %1 …", B.log.split(":")[1])
                                 : B.error ? win.t("Could not change: %1. Check the internet connection.", B.error)
                                 : win.changes ? win.t("Changes: %1", win.changes) : ""
                        }
                        Button {
                            text: win.t("Apply")
                            enabled: win.changes > 0 && !B.busy
                            onClicked: {
                                const add = [], remove = [];
                                for (const id in win.picked) (win.picked[id] ? add : remove).push(id);
                                win.picked = {};
                                B.apply(add, remove);
                            }
                            contentItem: Label { text: parent.text; color: parent.enabled ? win.onAccent : win.dim; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                            background: Rectangle { implicitWidth: 120; implicitHeight: 36; radius: 6; color: parent.enabled ? (parent.hovered ? win.accentHover : win.accent) : win.off }
                        }
                    }
                }
            }

            // --- settings ---
            ColumnLayout {
                spacing: 22
                Label { text: win.t("Quick settings"); color: win.ink; font.pixelSize: 26; font.weight: Font.DemiBold; Layout.margins: 34; Layout.bottomMargin: 0 }
                ColumnLayout {
                    Layout.leftMargin: 34; Layout.rightMargin: 34; spacing: 22
                    Setting { title: win.t("Dark mode"); text: win.t("Dark windows, taskbar and Start menu."); checked: B.dark; onToggled: on => B.setDark(on) }
                    Setting { title: win.t("Start Steam when I sign in"); text: win.t("Steam opens in the background, ready for your games."); checked: B.steamAtLogin; onToggled: on => B.setSteamAtLogin(on) }
                    Setting { visible: !B.live; title: win.t("Automatic updates"); text: win.t("New versions download in the background and start with the next restart. Asks for your password.")
                              checked: B.updates; onToggled: on => B.setUpdates(on) }
                }
                Item { Layout.fillHeight: true }
            }
        }
    }
}

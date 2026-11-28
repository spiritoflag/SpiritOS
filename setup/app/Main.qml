import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

ApplicationWindow {
    id: win
    visible: true
    visibility: Window.FullScreen
    width: 1280; height: 800
    color: "#0b1024"
    title: B.t.setup
    font.family: "Inter"
    font.pixelSize: 15

    // answers
    property int page: 0
    property string layoutName: ""
    property string variantName: ""
    property var disk: null    // selected row
    property var target: null  // the row to install on
    property string zone: ""
    property string host: "SPIRIT-PC"
    property string fullName: ""
    property string userName: ""
    property string password: ""
    property bool location: false
    property bool updates: true
    // The startup password is typed before any layout is loaded: US keys only.
    readonly property bool cryptRuleOk: cp1.text.length >= 8 && /^[\x20-\x7e]+$/.test(cp1.text)
    readonly property bool cryptOk: !encrypt.checked || (cryptRuleOk && cp1.text === cp2.text)
    readonly property color ink: "#f5f5f7"
    readonly property color dim: "#b4b8c0"
    readonly property color accent: "#4ca0ff"
    readonly property color card: "#e61d2027"

    function pickLayout(list) {
        for (let i = 0; i < B.keyboardList.length; ++i) {
            const k = B.keyboardList[i];
            if (k.layout === list && k.variant === "")
                return i;
        }
        return 0;
    }
    function defaultLayout() {
        if (B.layout)
            return B.layout;
        for (const l of B.languages)
            if (l.code === B.lang)
                return l.layout;
        return "us";
    }

    Image { anchors.fill: parent; source: wallpaper; fillMode: Image.PreserveAspectCrop; sourceSize.width: 1920; asynchronous: false }

    // --- parts ---
    component Title: Label { color: win.ink; font.pixelSize: 27; font.weight: Font.DemiBold; wrapMode: Text.WordWrap; Layout.fillWidth: true }
    component Body: Label { color: win.dim; wrapMode: Text.WordWrap; Layout.fillWidth: true; lineHeight: 1.25 }
    component Bad: Label { color: "#ff8a7d"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
    component Btn: Button {
        id: b
        property bool primary: true
        implicitWidth: Math.max(120, contentItem.implicitWidth + 40)
        implicitHeight: 36
        contentItem: Label {
            text: b.text
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: b.primary ? (b.enabled ? "#06121f" : "#80000000") : win.ink
            opacity: b.enabled ? 1 : 0.6
        }
        background: Rectangle {
            radius: 5
            color: b.primary ? (b.enabled ? (b.down ? "#3b87d8" : b.hovered ? "#62acff" : win.accent) : "#5a6372")
                             : (b.down ? "#20ffffff" : b.hovered ? "#2effffff" : "#1effffff")
            border.color: b.activeFocus ? "#ffffff" : "transparent"
            border.width: 2
        }
        Keys.onReturnPressed: if (enabled) clicked()
        Keys.onEnterPressed: if (enabled) clicked()
    }
    component Field: TextField {
        id: f
        Layout.fillWidth: true
        implicitHeight: 38
        color: win.ink
        placeholderTextColor: "#8f95a1"
        selectByMouse: true
        leftPadding: 12
        background: Rectangle {
            radius: 5; color: "#24272f"; border.color: "#4a505c"
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                        height: f.activeFocus ? 2 : 1; color: f.activeFocus ? win.accent : "#8f95a1" }
        }
    }
    component Pick: ComboBox {
        id: c
        Layout.fillWidth: true
        implicitHeight: 38
        contentItem: Label { leftPadding: 12; text: c.displayText; color: win.ink; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight }
        indicator: Label { x: c.width - 28; anchors.verticalCenter: parent.verticalCenter; text: "⌄"; color: win.dim; font.pixelSize: 18 }
        background: Rectangle { radius: 5; color: "#2b2f38"; border.color: c.activeFocus ? win.accent : "#4a505c" }
        delegate: ItemDelegate {
            required property var model
            required property int index
            width: c.width; height: 36
            highlighted: c.highlightedIndex === index
            contentItem: Label { text: c.textAt(index); color: win.ink; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight }
            background: Rectangle { color: highlighted ? "#3a404c" : "transparent"; radius: 4 }
        }
        popup: Popup {
            y: c.height + 2; width: c.width; padding: 4
            implicitHeight: Math.min(contentItem.implicitHeight + 8, 320)
            contentItem: ListView {
                clip: true; implicitHeight: contentHeight; model: c.popup.visible ? c.delegateModel : null
                currentIndex: c.highlightedIndex; ScrollBar.vertical: ScrollBar {}
            }
            background: Rectangle { radius: 7; color: "#2b2f38"; border.color: "#4a505c" }
        }
    }
    component Choice: ListView { // a list to pick one row from, like the lists of Windows Setup
        id: v
        property string role: "name"
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        activeFocusOnTab: true
        highlightMoveDuration: 0
        keyNavigationEnabled: true
        onCountChanged: positionViewAtIndex(currentIndex, ListView.Center)
        Component.onCompleted: positionViewAtIndex(currentIndex, ListView.Center)
        ScrollBar.vertical: ScrollBar {}
        Rectangle { anchors.fill: parent; z: -1; radius: 5; color: "#24272f"; border.color: v.activeFocus ? win.accent : "#3a404c" }
        delegate: ItemDelegate {
            required property var modelData
            required property int index
            width: v.width; height: 38
            onClicked: { v.currentIndex = index; v.forceActiveFocus(); }
            contentItem: Label { text: modelData[v.role]; color: win.ink; verticalAlignment: Text.AlignVCenter; leftPadding: 8; elide: Text.ElideRight }
            background: Rectangle {
                radius: 4; color: v.currentIndex === index ? "#3a404c" : hovered ? "#2f343e" : "transparent"
                Rectangle { visible: v.currentIndex === index; x: 2; anchors.verticalCenter: parent.verticalCenter; width: 3; height: 18; radius: 2; color: win.accent }
            }
        }
    }
    component Toggle: Switch {
        id: s
        indicator: Rectangle {
            implicitWidth: 42; implicitHeight: 22; radius: 11
            color: s.checked ? win.accent : "transparent"; border.color: s.checked ? win.accent : "#8f95a1"
            anchors.verticalCenter: parent.verticalCenter
            Rectangle { width: 12; height: 12; radius: 6; y: 5; x: s.checked ? 25 : 5; color: s.checked ? "#06121f" : "#c8ccd4" }
        }
    }
    component NetPicker: ColumnLayout { // Wi-Fi networks and cable, in Setup and at the first start
        id: net
        spacing: 12
        property string chosen: ""
        property bool locked: false
        onVisibleChanged: if (visible) B.refreshNetworks()
        Timer { interval: 8000; repeat: true; running: net.visible; onTriggered: B.refreshNetworks() }
        Title { text: B.t.netTitle }
        Body { text: B.t.netText }
        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true; model: B.networks; spacing: 4
            ScrollBar.vertical: ScrollBar {}
            delegate: ItemDelegate {
                required property var modelData
                width: ListView.view.width; height: 44
                onClicked: if (modelData.wifi && !modelData.active) { net.chosen = modelData.name; net.locked = modelData.locked; }
                contentItem: RowLayout {
                    Label { text: (modelData.wifi ? "📶  " : "🖧  ") + modelData.name; color: win.ink; Layout.fillWidth: true; elide: Text.ElideRight }
                    Label { text: modelData.active ? B.t.netConnected : modelData.locked ? "🔒" : ""; color: win.dim }
                }
                background: Rectangle { radius: 5; color: net.chosen === modelData.name ? "#3a404c" : "#24272f" }
            }
        }
        RowLayout {
            visible: net.chosen !== ""
            Field { id: wifiPass; visible: net.locked; echoMode: TextInput.Password; placeholderText: B.t.netPassword }
            Btn { text: B.t.connect; enabled: B.state !== "busy" && (!net.locked || wifiPass.text.length >= 8); onClicked: B.connectWifi(net.chosen, wifiPass.text) }
        }
        Bad { visible: B.error === "wifi"; text: B.t.netFail }
    }
    component Spinner: Item { // dots running in a circle
        id: spin
        implicitWidth: 56; implicitHeight: 56
        property real phase: 0
        NumberAnimation on phase { from: 0; to: 1; duration: 1600; loops: Animation.Infinite; running: spin.visible }
        Repeater {
            model: 6
            Rectangle {
                required property int index
                readonly property real a: 2 * Math.PI * ((spin.phase + index * 0.055 + 0.12 * Math.sin(2 * Math.PI * spin.phase)) % 1)
                width: 5; height: 5; radius: 3; color: "#ffffff"
                x: spin.width / 2 - 2.5 + 22 * Math.sin(a); y: spin.height / 2 - 2.5 - 22 * Math.cos(a)
            }
        }
    }

    // --- installation: one dialog ---
    Rectangle {
        visible: !B.oobe && win.page < 7
        anchors.centerIn: parent
        width: Math.min(880, win.width - 60); height: Math.min(620, win.height - 60)
        radius: 10; color: win.card; border.color: "#40ffffff"

        RowLayout {
            id: head
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 18 }
            spacing: 10
            Image { source: logo; sourceSize.height: 22; Layout.preferredHeight: 22; Layout.preferredWidth: 22; fillMode: Image.PreserveAspectFit }
            Label { text: B.t.setup; color: win.ink; Layout.fillWidth: true }
        }
        StackLayout {
            id: setupPages
            anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: foot.top; leftMargin: 46; rightMargin: 46; topMargin: 22; bottomMargin: 14 }
            currentIndex: B.oobe ? -1 : win.page

            ColumnLayout { // 0 language
                spacing: 14
                Title { text: B.t.langTitle }
                Body { text: B.t.langLabel }
                Choice {
                    id: langList
                    model: B.languages
                    onCurrentIndexChanged: if (currentIndex >= 0 && !B.oobe) B.setLang(B.languages[currentIndex].code)
                }
            }
            ColumnLayout { // 1 keyboard
                spacing: 14
                Title { text: B.t.kbTitle }
                Body { text: B.t.kbLabel }
                Choice { id: kbList; model: B.keyboardList }
                Field { placeholderText: B.t.kbTest; visible: false }
            }
            NetPicker {} // 2 network: Wi-Fi now, kept for the installed system
            ColumnLayout { // 3 option
                spacing: 16
                Title { text: B.t.optTitle }
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 64; radius: 6; color: "#2b2f38"; border.color: win.accent; border.width: 2
                    Label { anchors.verticalCenter: parent.verticalCenter; x: 20; text: "●   " + B.t.optInstall; color: win.ink }
                }
                CheckBox {
                    id: agree
                    Layout.fillWidth: true
                    indicator: Rectangle {
                        implicitWidth: 20; implicitHeight: 20; radius: 4; anchors.verticalCenter: parent.verticalCenter
                        color: agree.checked ? win.accent : "transparent"; border.color: agree.checked || agree.activeFocus ? win.accent : "#8f95a1"
                        Label { anchors.centerIn: parent; visible: agree.checked; text: "✓"; color: "#06121f" }
                    }
                    contentItem: Label { leftPadding: 30; text: B.t.optAgree; color: win.ink; wrapMode: Text.WordWrap; verticalAlignment: Text.AlignVCenter }
                }
                Item { Layout.fillHeight: true }
                Btn { primary: false; text: B.t.optOff; onClicked: B.shutDown() }
            }
            ColumnLayout { // 4 license
                spacing: 14
                Title { text: B.t.licTitle }
                ScrollView {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                    Label { width: setupPages.width - 20; text: B.t.licText; color: win.dim; wrapMode: Text.WordWrap; lineHeight: 1.3 }
                }
            }
            ColumnLayout { // 5 disk
                spacing: 8
                Title { text: B.t.diskTitle }
                RowLayout {
                    Layout.leftMargin: 12; Layout.rightMargin: 12
                    Label { text: B.t.diskName; color: win.dim; Layout.fillWidth: true }
                    Label { text: B.t.diskSize; color: win.dim; Layout.preferredWidth: 100 }
                    Label { text: B.t.diskType; color: win.dim; Layout.preferredWidth: 210 }
                }
                ListView {
                    id: diskList
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true; model: B.disks; currentIndex: -1; activeFocusOnTab: true
                    highlightMoveDuration: 0
                    ScrollBar.vertical: ScrollBar {}
                    onModelChanged: currentIndex = -1
                    onCurrentIndexChanged: win.disk = currentIndex >= 0 ? B.disks[currentIndex] : null
                    Rectangle { anchors.fill: parent; z: -1; radius: 5; color: "#24272f"; border.color: diskList.activeFocus ? win.accent : "#3a404c" }
                    delegate: ItemDelegate {
                        id: diskRow
                        required property var modelData
                        required property int index
                        width: diskList.width; height: 34
                        onClicked: { diskList.currentIndex = index; diskList.forceActiveFocus(); }
                        contentItem: RowLayout {
                            Label {
                                text: (diskRow.modelData.kind === "disk" ? "" : "      ") + diskRow.modelData.name
                                color: win.ink; Layout.fillWidth: true; elide: Text.ElideRight
                                font.weight: diskRow.modelData.kind === "disk" ? Font.DemiBold : Font.Normal
                            }
                            Label { text: diskRow.modelData.size; color: win.ink; Layout.preferredWidth: 100 }
                            Label { text: diskRow.modelData.type; color: win.dim; Layout.preferredWidth: 198; elide: Text.ElideRight }
                        }
                        background: Rectangle {
                            radius: 4
                            color: diskList.currentIndex === diskRow.index ? "#3a404c" : diskRow.hovered ? "#2f343e" : "transparent"
                            Rectangle { visible: diskList.currentIndex === diskRow.index; x: 2; anchors.verticalCenter: parent.verticalCenter; width: 3; height: 18; radius: 2; color: win.accent }
                        }
                    }
                    Label { anchors.centerIn: parent; visible: diskList.count === 0; text: B.diskBusy ? "…" : B.t.diskNone; color: win.dim }
                }
                RowLayout {
                    spacing: 8
                    enabled: !B.diskBusy
                    Btn { primary: false; text: B.t.refresh; onClicked: B.refreshDisks() }
                    Btn { primary: false; text: B.t.delPart; enabled: win.disk !== null && win.disk.delete; onClicked: ask.show("delete") }
                    Btn { primary: false; text: B.t.fmtPart; enabled: win.disk !== null && win.disk.format; onClicked: ask.show("format") }
                    Btn { primary: false; text: B.t.newPart; enabled: win.disk !== null && win.disk.create; onClicked: ask.show("create") }
                    Btn { primary: false; text: B.t.shrinkPart; enabled: win.disk !== null && win.disk.shrink; onClicked: ask.show("shrink") }
                }
                Label {
                    color: B.diskError ? "#ff8a7d" : "#ffb95a"; wrapMode: Text.WordWrap; Layout.fillWidth: true
                    Layout.minimumHeight: 38; verticalAlignment: Text.AlignVCenter
                    text: B.diskError ? B.diskError : win.disk === null ? B.t.diskHint
                        : !win.disk.install ? B.t.diskSmall : win.disk.kind === "disk" || win.disk.kind === "empty" ? B.t.diskWarn
                        : win.disk.kind === "part" ? B.t.diskWarnPart : B.t.diskWarnFree
                }
            }
            ColumnLayout { // 6 ready
                spacing: 16
                Title { text: B.t.readyTitle }
                Body { text: B.t.readyOnce }
                Label { text: "✓  " + B.t.readyWhat + ":  " + B.edition; color: win.ink; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                Label { text: win.target ? "✓  " + B.t.readyWhere + ":  " + win.target.name + (win.target.kind !== "disk" && win.target.model ? "  –  " + win.target.model : "") + "  (" + win.target.size + ", " + win.target.disk + ")" : ""; color: win.ink; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                Label { text: !win.target ? "" : win.target.kind === "part" ? B.t.readyLosePart : win.target.kind === "free" ? B.t.readyLoseFree : B.t.readyLose; color: "#ffb95a"; wrapMode: Text.WordWrap; Layout.fillWidth: true }
                // Full-disk encryption (LUKS), like BitLocker with a startup password.
                RowLayout {
                    Layout.topMargin: 6
                    Label { text: B.t.encrypt; color: win.ink; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                    Toggle { id: encrypt }
                }
                Body { visible: encrypt.checked; text: B.t.encryptText + " " + B.t.encryptKb }
                RowLayout {
                    visible: encrypt.checked; spacing: 10
                    Field { id: cp1; placeholderText: B.t.encryptPass; echoMode: TextInput.Password; Layout.preferredWidth: 1 }
                    Field { id: cp2; placeholderText: B.t.encryptPass2; echoMode: TextInput.Password; Layout.preferredWidth: 1 }
                }
                Label {
                    visible: encrypt.checked && (cp1.text !== "" || cp2.text !== "") && !win.cryptOk
                    text: !win.cryptRuleOk ? B.t.encryptRule : B.t.passDiffer
                    color: "#ff8a7d"; wrapMode: Text.WordWrap; Layout.fillWidth: true
                }
                Item { Layout.fillHeight: true }
            }
        }
        RowLayout {
            id: foot
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 24; leftMargin: 46; rightMargin: 46 }
            Btn { primary: false; visible: win.page > 0; text: B.t.back; onClicked: win.page-- }
            Item { Layout.fillWidth: true }
            Btn {
                id: setupNext
                focus: !B.oobe
                text: win.page === 2 && !B.online ? B.t.skip : win.page === 4 ? B.t.accept : win.page === 6 ? B.t.install : B.t.next
                enabled: win.page === 2 ? B.state !== "busy" : win.page === 3 ? agree.checked
                       : win.page === 5 ? win.disk !== null && win.disk.install && !B.diskBusy
                       : win.page === 6 ? win.cryptOk : true
                onClicked: {
                    if (win.page === 0)
                        kbList.currentIndex = win.pickLayout(win.defaultLayout());
                    if (win.page === 4)
                        B.refreshDisks();
                    if (win.page === 5)
                        win.target = win.disk;
                    if (win.page === 6) {
                        const k = B.keyboardList[kbList.currentIndex];
                        win.page = 7;
                        B.install(win.target, k.layout, k.variant, encrypt.checked ? cp1.text : "");
                        cp1.text = ""; cp2.text = "";
                        return;
                    }
                    win.page++;
                }
            }
        }
    }

    // --- installation: "are you sure" for changes to partitions ---
    Popup {
        id: ask
        property string what: ""
        property var row: null
        readonly property var types: ["ntfs", "exfat", "fat32", "ext4", "btrfs"]
        property var limit: ({ gib: 0, error: "" })
        function show(kind) {
            what = kind; row = win.disk; gib.text = ""; fsPick.currentIndex = 0;
            // Reading the file system takes a moment; the button is busy meanwhile.
            limit = kind === "shrink" ? B.shrinkLimit(row) : { gib: 0, error: "" };
            open();
        }
        readonly property bool shrinkOk: what !== "shrink" || (limit.error === "" && limit.gib >= 1
            && parseInt(gib.text || "0") >= 1 && parseInt(gib.text || "0") <= limit.gib)
        anchors.centerIn: Overlay.overlay
        width: 520; padding: 26; modal: true; focus: true
        closePolicy: Popup.CloseOnEscape
        background: Rectangle { radius: 9; color: "#2b2f38"; border.color: "#4a505c" }
        Overlay.modal: Rectangle { color: "#99000000" }
        contentItem: ColumnLayout {
            spacing: 14
            Title { font.pixelSize: 20; text: ask.what === "delete" ? B.t.delPart : ask.what === "format" ? B.t.fmtPart : ask.what === "shrink" ? B.t.shrinkPart : B.t.newPart }
            Label { text: ask.row ? ask.row.name + "  (" + ask.row.size + ")" : ""; color: win.ink; Layout.fillWidth: true; wrapMode: Text.WordWrap }
            Label {
                color: ask.what === "shrink" && ask.limit.error !== "" ? "#ff8a7d" : "#ffb95a"; Layout.fillWidth: true; wrapMode: Text.WordWrap
                text: ask.what === "delete" ? B.t.delAsk : ask.what === "format" ? B.t.fmtAsk
                    : ask.what === "shrink" ? (ask.limit.error !== "" ? ask.limit.error
                        : ask.limit.gib < 1 ? B.t.shrinkFull : B.t.shrinkAsk.replace("%1", ask.limit.gib))
                    : B.t.newAsk
            }
            Field {
                id: gib
                visible: ask.what === "create" || (ask.what === "shrink" && ask.limit.error === "" && ask.limit.gib >= 1)
                placeholderText: ask.what === "shrink" ? B.t.shrinkSize.replace("%1", ask.limit.gib) : B.t.newSize
                inputMethodHints: Qt.ImhDigitsOnly; validator: IntValidator { bottom: 1; top: 999999 }
            }
            Label { visible: fsPick.visible; text: B.t.diskType; color: win.dim }
            Pick {
                id: fsPick
                visible: ask.what === "format" || ask.what === "create"
                model: [B.t.fsNtfs, B.t.fsExfat, B.t.fsFat32, B.t.fsExt4, B.t.fsBtrfs]
            }
            RowLayout {
                Item { Layout.fillWidth: true }
                Btn { primary: false; focus: true; text: B.t.cancel; onClicked: ask.close() }
                Btn {
                    text: B.t.ok
                    enabled: ask.shrinkOk
                    onClicked: {
                        const row = ask.row, n = parseInt(gib.text || "0"), fs = ask.types[Math.max(0, fsPick.currentIndex)];
                        ask.close();
                        if (ask.what === "delete") B.deletePartition(row);
                        else if (ask.what === "format") B.formatPartition(row, fs);
                        else if (ask.what === "shrink") B.shrinkPartition(row, n);
                        else B.createPartition(row, n, fs);
                    }
                }
            }
        }
    }

    // --- installation: progress, restart, error ---
    Rectangle {
        visible: !B.oobe && win.page >= 7
        anchors.fill: parent
        color: B.state === "error" ? "#0b1024" : "#cc05070f"
        ColumnLayout {
            anchors.centerIn: parent
            width: Math.min(760, win.width - 80)
            spacing: 18
            visible: B.state !== "error" && B.state !== "done"
            Spinner { Layout.alignment: Qt.AlignHCenter }
            Label { text: B.t.installing; color: win.ink; font.pixelSize: 28; Layout.alignment: Qt.AlignHCenter }
            Label { text: B.percent + "% " + B.t.complete; color: win.ink; font.pixelSize: 20; Layout.alignment: Qt.AlignHCenter }
            Label { text: B.t[B.step] ?? ""; color: win.dim; Layout.alignment: Qt.AlignHCenter }
            Label { text: B.t.keepOn + " " + B.t.mayRestart; color: win.dim; Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 40 }
        }
        ColumnLayout {
            id: doneBox
            anchors.centerIn: parent
            spacing: 18
            visible: B.state === "done"
            property int countdown: 15
            Timer { interval: 1000; repeat: true; running: doneBox.visible; onTriggered: if (--doneBox.countdown <= 0) { stop(); B.restart(); } }
            Label { text: B.t.doneTitle; color: win.ink; font.pixelSize: 28; Layout.alignment: Qt.AlignHCenter }
            Label { text: B.t.doneText + " " + doneBox.countdown + " " + B.t.seconds; color: win.dim; Layout.alignment: Qt.AlignHCenter }
            Btn { text: B.t.restartNow; Layout.alignment: Qt.AlignHCenter; onClicked: B.restart() }
        }
        ColumnLayout {
            anchors.centerIn: parent
            width: Math.min(820, win.width - 80)
            spacing: 14
            visible: B.state === "error"
            Title { text: B.t.errTitle }
            Body { text: B.t.errText }
            ScrollView {
                Layout.fillWidth: true; Layout.preferredHeight: 300; clip: true
                Label { width: 780; text: B.error; color: win.ink; wrapMode: Text.WrapAnywhere; font.family: "monospace"; font.pixelSize: 12 }
            }
            RowLayout {
                Btn { primary: false; text: B.t.optOff; onClicked: B.shutDown() }
                Btn { text: B.t.restartNow; onClicked: B.restart() }
            }
        }
    }

    // --- first start: picture on the left, questions on the right ---
    Rectangle {
        visible: B.oobe && win.page < 7
        anchors.centerIn: parent
        width: Math.min(1120, win.width - 60); height: Math.min(680, win.height - 60)
        radius: 12; color: win.card; border.color: "#40ffffff"
        clip: true
        RowLayout {
            anchors.fill: parent
            spacing: 0
            Item {
                Layout.preferredWidth: parent.width * 0.42; Layout.fillHeight: true
                Rectangle {
                    anchors.centerIn: parent
                    width: 260; height: 260; radius: 130
                    gradient: Gradient { GradientStop { position: 0; color: "#334ca0ff" } GradientStop { position: 1; color: "#117a5cff" } }
                }
                Image { anchors.centerIn: parent; source: logo; sourceSize.height: 170; height: 170; fillMode: Image.PreserveAspectFit }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                Layout.margins: 40
                spacing: 16
                StackLayout {
                    id: oobePages
                    Layout.fillWidth: true; Layout.fillHeight: true
                    currentIndex: B.oobe ? win.page : -1

                    ColumnLayout { // 0 country
                        spacing: 14
                        Title { text: B.t.countryTitle }
                        Choice {
                            id: countryListView
                            model: B.countryList
                            Component.onCompleted: {
                                for (let i = 0; i < B.countryList.length; ++i)
                                    if (B.countryList[i].code === B.country) currentIndex = i;
                                positionViewAtIndex(currentIndex, ListView.Center);
                            }
                        }
                        Pick {
                            id: zonePick
                            readonly property var zones: countryListView.currentIndex >= 0 ? B.countryList[countryListView.currentIndex].zones : []
                            visible: zones.length > 1
                            model: zones.map(z => ({ name: z.replace(/_/g, " "), id: z }))
                            textRole: "name"
                            currentIndex: 0
                        }
                    }
                    ColumnLayout { // 1 keyboard
                        spacing: 14
                        Title { text: B.t.oobeKbTitle }
                        Choice { id: oobeKb; model: B.keyboardList; Component.onCompleted: currentIndex = win.pickLayout(win.defaultLayout()) }
                    }
                    NetPicker {} // 2 network
                    ColumnLayout { // 3 device name
                        spacing: 14
                        Title { text: B.t.hostTitle }
                        Body { text: B.t.hostText }
                        Field { text: win.host; maximumLength: 15; onTextChanged: win.host = text }
                        Body { text: B.t.hostRule; font.pixelSize: 13 }
                        Item { Layout.fillHeight: true }
                    }
                    ColumnLayout { // 4 user
                        spacing: 14
                        Title { text: B.t.userTitle }
                        Body { text: B.t.userText }
                        Field {
                            id: nameField
                            placeholderText: B.t.userName; maximumLength: 60
                            onTextChanged: { win.fullName = text.trim(); win.userName = B.loginName(text); }
                        }
                        Body { visible: win.userName !== ""; text: B.t.userFolder + "  C:\\Users\\" + win.userName }
                        Bad { visible: nameField.text !== "" && win.userName === ""; text: B.t.userBad }
                        Bad { visible: win.userName !== "" && !B.nameFree(win.userName); text: B.t.userTaken }
                        Item { Layout.fillHeight: true }
                    }
                    ColumnLayout { // 5 password
                        spacing: 14
                        Title { text: B.t.passTitle }
                        Body { text: B.t.passText }
                        Field { id: p1; placeholderText: B.t.pass; echoMode: TextInput.Password; onTextChanged: win.password = text }
                        Field { id: p2; placeholderText: B.t.pass2; echoMode: TextInput.Password }
                        Bad { visible: p2.text !== "" && p1.text !== p2.text; text: B.t.passDiffer }
                        Item { Layout.fillHeight: true }
                    }
                    ColumnLayout { // 6 privacy
                        spacing: 18
                        Title { text: B.t.privTitle }
                        RowLayout {
                            ColumnLayout { Label { text: B.t.privLoc; color: win.ink } Body { text: B.t.privLocText; font.pixelSize: 13 } }
                            Toggle { checked: win.location; onToggled: win.location = checked }
                        }
                        RowLayout {
                            ColumnLayout { Label { text: B.t.privUpd; color: win.ink } Body { text: B.t.privUpdText; font.pixelSize: 13 } }
                            Toggle { checked: win.updates; onToggled: win.updates = checked }
                        }
                        Body { text: B.t.privNone }
                        Item { Layout.fillHeight: true }
                    }
                }
                RowLayout {
                    Btn { primary: false; visible: win.page > 0; text: B.t.back; onClicked: win.page-- }
                    Item { Layout.fillWidth: true }
                    Btn {
                        focus: B.oobe
                        text: win.page < 2 ? B.t.yes : win.page === 2 && !B.online ? B.t.noInternet : win.page === 6 ? B.t.accept : B.t.next
                        enabled: win.page === 3 ? B.hostnameValid(win.host)
                               : win.page === 4 ? win.userName !== "" && B.nameFree(win.userName)
                               : win.page === 5 ? p1.text !== "" && p1.text === p2.text : true
                        onClicked: {
                            if (win.page === 6) {
                                const k = B.keyboardList[oobeKb.currentIndex];
                                B.finishOobe({ user: win.userName, full: win.fullName, password: win.password, host: win.host,
                                               zone: zonePick.zones[Math.max(0, zonePick.currentIndex)], layout: k.layout, variant: k.variant,
                                               location: win.location, updates: win.updates });
                            }
                            win.page++;
                        }
                    }
                }
            }
        }
    }
    Rectangle {
        visible: B.oobe && win.page >= 7
        anchors.fill: parent
        color: "#f00b1024"
        ColumnLayout {
            anchors.centerIn: parent
            width: Math.min(760, win.width - 80)
            spacing: 22
            Spinner { Layout.alignment: Qt.AlignHCenter; visible: B.state !== "error" }
            Label {
                text: B.state === "error" ? B.error : (B.t[B.step] ?? "")
                color: win.ink; font.pixelSize: B.state === "error" ? 16 : 32; wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true
            }
            Label { visible: B.state !== "error" && B.step !== "hi"; text: B.t.wait; color: win.dim; Layout.alignment: Qt.AlignHCenter }
            Btn { visible: B.state === "error"; text: B.t.restartNow; Layout.alignment: Qt.AlignHCenter; onClicked: B.restart() }
        }
    }
}

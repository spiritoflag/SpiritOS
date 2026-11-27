// Spirit OS Start menu: search, pinned grid, all apps, recent items, power.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC
import org.kde.coreaddons as KCoreAddons
import org.kde.kcmutils as KCM
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.private.sessions as Sessions

PlasmoidItem {
    id: root

    Plasmoid.icon: "spirit-os"
    toolTipMainText: i18n("Start")
    toolTipSubText: ""
    preferredRepresentation: compactRepresentation
    activationTogglesExpanded: true
    hideOnWindowDeactivate: true

    // White plates glow softly on light glass and must be fainter on dark glass.
    readonly property bool dark: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark
    readonly property real plate: dark ? 0.22 : 1
    readonly property bool rtl: Application.layoutDirection === Qt.RightToLeft

    // Fallback: kicker-extra-favoritesrc (written by build.sh) replaces this list.
    readonly property var defaultPins: [
        "applications:org.kde.dolphin.desktop",
        "preferred://browser",
        "applications:steam.desktop",
        "applications:net.lutris.Lutris.desktop",
        "applications:systemsettings.desktop",
        "applications:winapp-uninstall.desktop",
        "applications:org.kde.konsole.desktop"
    ]

    Kicker.RootModel {
        id: rootModel
        property int revision: 0

        autoPopulate: false
        appletInterface: root
        flat: true
        sorted: true
        showSeparators: false
        showTopLevelItems: true
        showAllApps: true
        showAllAppsCategorized: false
        showRecentApps: false
        showRecentDocs: false
        showPowerSession: false
        showFavoritesPlaceholder: false
        onRefreshed: revision++

        Component.onCompleted: {
            favoritesModel.initForClient("org.spiritos.start.favorites.instance-" + Plasmoid.id);
            if (!Plasmoid.configuration.pinsInitialized) {
                favoritesModel.portOldFavorites(root.defaultPins);
                Plasmoid.configuration.pinsInitialized = true;
            }
            refresh();
        }
    }

    Kicker.RunnerModel {
        id: runnerModel
        appletInterface: root
        favoritesModel: rootModel.favoritesModel
        mergeResults: true
        runners: ["krunner_services", "krunner_systemsettings", "calculator", "baloosearch", "locations"]
    }

    Kicker.RecentUsageModel {
        id: recentModel
        favoritesModel: rootModel.favoritesModel
    }

    Sessions.SessionManagement { id: session }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: source => disconnectSource(source)
    }

    KCoreAddons.KUser { id: user }

    compactRepresentation: MouseArea {
        id: button
        property bool wasExpanded: false

        Layout.minimumWidth: Plasmoid.formFactor === PlasmaCore.Types.Horizontal ? height : -1
        Layout.minimumHeight: Plasmoid.formFactor === PlasmaCore.Types.Vertical ? width : -1
        hoverEnabled: true
        onPressed: wasExpanded = root.expanded
        onClicked: root.expanded = !wasExpanded

        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: 6
            color: "white"
            opacity: root.plate * (button.containsMouse && !root.expanded ? 0.40 : 0)
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.round(Math.min(parent.width, parent.height) * 0.74)
            height: width
            source: "spirit-os"
            scale: button.pressed ? 0.85 : 1
            Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        }
    }

    fullRepresentation: FocusScope {
        id: full

        property bool showAll: false
        property bool launchWhenFound: false
        readonly property bool searching: search.text.length > 0
        readonly property var resultsModel: runnerModel.count > 0 ? runnerModel.modelForRow(0) : null
        // Depends on revision: installing an app rebuilds the models.
        readonly property var appsModel: rootModel.revision >= 0 && rootModel.count > 0 ? rootModel.modelForRow(0) : null
        readonly property int pinCellHeight: 32 + 24 + 2 * Math.ceil(metrics.height)
        readonly property int recentLimit: 6

        Layout.preferredWidth: 640
        Layout.preferredHeight: Math.min(700, Screen.height - 110)
        Layout.minimumWidth: 480
        Layout.minimumHeight: 440

        FontMetrics { id: metrics; font: Kirigami.Theme.defaultFont }

        function launch(model, row, action, argument) {
            if (model && row >= 0 && model.trigger(row, action ?? "", argument ?? null)) {
                root.expanded = false;
            }
        }

        // Typing anywhere continues in the search box.
        function typeToSearch(event) {
            if (event.text > " " && event.text !== "\u007f"
                && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                search.forceActiveFocus(Qt.ShortcutFocusReason);
                search.insert(search.length, event.text);
                event.accepted = true;
            }
        }

        function focusContent() {
            const view = searching ? results : showAll ? allApps : pinned;
            if (view.count > 0) {
                if (view.currentIndex < 0) {
                    view.currentIndex = 0;
                }
                view.forceActiveFocus(Qt.TabFocusReason);
            }
        }

        // Keys shared by the pinned, all apps, results and recent views.
        function viewKey(event, view) {
            switch (event.key) {
            case Qt.Key_Return:
            case Qt.Key_Enter:
            case Qt.Key_Space:
                launch(view.model, view.currentIndex);
                event.accepted = true;
                break;
            case Qt.Key_Menu:
                if (view.currentItem) {
                    view.currentItem.openMenu(view.currentItem);
                }
                event.accepted = true;
                break;
            case Qt.Key_Escape:
            case Qt.Key_Backspace:
                if (showAll && !searching) {
                    showAll = false;
                    search.forceActiveFocus(Qt.BacktabFocusReason);
                    event.accepted = true;
                } else if (event.key === Qt.Key_Escape) {
                    root.expanded = false;
                    event.accepted = true;
                }
                break;
            default:
                typeToSearch(event);
            }
        }

        function reset() {
            tileMenu.close();
            powerMenu.close();
            search.text = "";
            showAll = false;
            launchWhenFound = false;
            pinned.positionViewAtBeginning();
            pinned.currentIndex = 0;
            search.forceActiveFocus();
        }

        Component.onCompleted: reset()
        onShowAllChanged: {
            allApps.currentIndex = 0;
            allApps.positionViewAtBeginning();
        }

        Connections {
            target: root
            function onExpandedChanged() { full.reset(); }
        }

        // Right-click: pin, unpin, and whatever the app itself offers.
        PC.Menu {
            id: tileMenu
            property var sourceModel
            property int row: -1
            property string favoriteId
            property var actions: []
            readonly property bool pinned: favoriteId !== "" && rootModel.favoritesModel.isFavorite(favoriteId)

            function open(model, row, favoriteId, actions, item) {
                sourceModel = model;
                tileMenu.row = row;
                tileMenu.favoriteId = "";      // re-evaluates "pinned"
                tileMenu.favoriteId = favoriteId;
                tileMenu.actions = (actions ?? []).filter(a => a.text && a.actionId && a.type !== "title" && !a.subActions);
                if (favoriteId === "" && tileMenu.actions.length === 0) {
                    return;
                }
                if (item) {
                    popup(item, 16, 16);
                } else {
                    popup();
                }
            }

            PC.MenuItem {
                text: tileMenu.pinned ? i18n("Unpin from Start") : i18n("Pin to Start")
                icon.name: tileMenu.pinned ? "window-unpin" : "window-pin"
                visible: tileMenu.favoriteId !== ""
                height: visible ? implicitHeight : 0
                onTriggered: tileMenu.pinned
                    ? rootModel.favoritesModel.removeFavorite(tileMenu.favoriteId)
                    : rootModel.favoritesModel.addFavorite(tileMenu.favoriteId)
            }
            PC.MenuItem {
                text: i18n("Move to front")
                icon.name: "go-first"
                visible: tileMenu.sourceModel === rootModel.favoritesModel && tileMenu.row > 0
                height: visible ? implicitHeight : 0
                onTriggered: rootModel.favoritesModel.moveRow(tileMenu.row, 0)
            }
            Instantiator {
                model: tileMenu.actions
                delegate: PC.MenuItem {
                    required property var modelData
                    text: modelData.text
                    icon.name: modelData.icon ?? ""
                    onTriggered: full.launch(tileMenu.sourceModel, tileMenu.row, modelData.actionId, modelData.actionArgument)
                }
                onObjectAdded: (index, object) => tileMenu.insertItem(2 + index, object)
                onObjectRemoved: (index, object) => tileMenu.removeItem(object)
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 14

            PC.TextField {
                id: search
                focus: true
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(36, implicitHeight)
                leftPadding: root.rtl ? 14 : 38
                rightPadding: root.rtl ? 38 : 14
                placeholderText: i18n("Search for apps, settings, and documents")
                placeholderTextColor: Qt.alpha(Kirigami.Theme.textColor, 0.86)
                Accessible.name: placeholderText
                onTextChanged: {
                    full.launchWhenFound = false;
                    results.currentIndex = 0;
                    runnerModel.query = text;
                }
                Keys.onEscapePressed: text.length > 0 ? text = "" : root.expanded = false
                Keys.onDownPressed: full.searching ? results.incrementCurrentIndex() : full.focusContent()
                Keys.onUpPressed: if (full.searching) results.decrementCurrentIndex()
                onAccepted: {
                    if (!full.searching) {
                        return;
                    }
                    if (results.count > 0) {
                        full.launch(results.model, Math.max(0, results.currentIndex));
                    } else {
                        full.launchWhenFound = true;
                    }
                }
                background: Rectangle {
                    radius: height / 2
                    color: Qt.alpha("white", root.plate * (search.activeFocus ? 0.75 : 0.5))
                    border.width: 1
                    border.color: search.activeFocus ? Kirigami.Theme.focusColor : "#80808080"
                }
                Kirigami.Icon {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    source: "search"
                }
            }

            // Search results
            PC.ScrollView {
                visible: full.searching
                Layout.fillWidth: true
                Layout.fillHeight: true
                PC.ScrollBar.horizontal.policy: PC.ScrollBar.AlwaysOff
                ListView {
                    id: results
                    clip: true
                    activeFocusOnTab: true
                    model: full.resultsModel
                    highlightMoveDuration: 0
                    Accessible.role: Accessible.List
                    Accessible.name: i18n("Search results")
                    onCountChanged: {
                        if (currentIndex < 0 || currentIndex >= count) {
                            currentIndex = 0;
                        }
                        if (full.launchWhenFound && count > 0) {
                            full.launchWhenFound = false;
                            full.launch(model, 0);
                        }
                    }
                    Keys.onUpPressed: currentIndex > 0 ? decrementCurrentIndex() : search.forceActiveFocus()
                    Keys.onPressed: event => full.viewKey(event, results)
                    delegate: Tile {
                        required property int index
                        required property var model
                        width: ListView.view.width
                        height: Math.max(48, 16 + 2 * Math.ceil(metrics.height))
                        vertical: false
                        plate: root.plate
                        text: model.display ?? ""
                        detail: model.description ?? ""
                        iconSource: model.decoration
                        current: ListView.isCurrentItem
                        focused: ListView.isCurrentItem && results.activeFocus
                        onClicked: full.launch(results.model, index)
                        onMenuRequested: item => tileMenu.open(results.model, index, model.favoriteId ?? "", model.actionList, item)
                    }
                    PC.Label {
                        anchors.centerIn: parent
                        width: parent.width - 32
                        visible: results.count === 0 && !runnerModel.querying
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        text: i18n("No results for “%1”", search.text)
                    }
                }
            }

            // Pinned / All apps
            RowLayout {
                visible: !full.searching
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                Kirigami.Heading {
                    Layout.fillWidth: true
                    level: 5
                    text: full.showAll ? i18n("All apps") : i18n("Pinned")
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                PillButton {
                    plate: root.plate
                    text: full.showAll ? i18n("Back") : i18n("All apps")
                    icon.name: full.showAll === root.rtl ? "go-next-symbolic" : "go-previous-symbolic"
                    iconAfter: !full.showAll
                    onClicked: full.showAll = !full.showAll
                    Keys.onDownPressed: full.focusContent()
                    Keys.onPressed: event => full.typeToSearch(event)
                }
            }
            GridView {
                id: pinned
                readonly property int columns: Math.max(1, Math.floor(width / 100))
                visible: !full.searching && !full.showAll
                Layout.fillWidth: true
                Layout.preferredHeight: 3 * cellHeight
                Layout.maximumHeight: 3 * cellHeight
                Layout.fillHeight: true
                clip: true
                activeFocusOnTab: true
                cellWidth: Math.floor(width / columns)
                cellHeight: full.pinCellHeight
                model: rootModel.favoritesModel
                highlightMoveDuration: 0
                boundsBehavior: Flickable.StopAtBounds
                Accessible.role: Accessible.List
                Accessible.name: i18n("Pinned apps")
                PC.ScrollBar.vertical: PC.ScrollBar {}
                Keys.onUpPressed: currentIndex >= columns ? moveCurrentIndexUp() : search.forceActiveFocus()
                Keys.onDownPressed: {
                    if (Math.floor(currentIndex / columns) < Math.floor((count - 1) / columns)) {
                        currentIndex = Math.min(currentIndex + columns, count - 1);
                    } else if (recent.count > 0) {
                        recent.currentIndex = 0;
                        recent.forceActiveFocus(Qt.TabFocusReason);
                    }
                }
                Keys.onPressed: event => full.viewKey(event, pinned)
                delegate: Tile {
                    required property int index
                    required property var model
                    width: pinned.cellWidth
                    height: pinned.cellHeight
                    plate: root.plate
                    text: model.display ?? ""
                    iconSource: model.decoration
                    focused: GridView.isCurrentItem && pinned.activeFocus
                    onClicked: full.launch(pinned.model, index)
                    onMenuRequested: item => tileMenu.open(pinned.model, index, model.favoriteId ?? "", model.actionList, item)
                }
                PC.Label {
                    anchors.centerIn: parent
                    width: parent.width - 32
                    visible: pinned.count === 0
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: i18n("Right-click an app and choose “Pin to Start”.")
                }
            }
            PC.ScrollView {
                visible: !full.searching && full.showAll
                Layout.fillWidth: true
                Layout.fillHeight: true
                PC.ScrollBar.horizontal.policy: PC.ScrollBar.AlwaysOff
                ListView {
                    id: allApps
                    clip: true
                    activeFocusOnTab: true
                    model: full.appsModel
                    highlightMoveDuration: 0
                    Accessible.role: Accessible.List
                    Accessible.name: i18n("All apps")
                    section.property: "group"
                    section.delegate: PC.Label {
                        required property string section
                        width: ListView.view.width
                        height: Math.ceil(metrics.height) + 12
                        leftPadding: 16
                        rightPadding: 16
                        verticalAlignment: Text.AlignVCenter
                        text: section
                        font.weight: Font.DemiBold
                    }
                    Keys.onUpPressed: currentIndex > 0 ? decrementCurrentIndex() : search.forceActiveFocus()
                    Keys.onPressed: event => full.viewKey(event, allApps)
                    delegate: Tile {
                        required property int index
                        required property var model
                        width: ListView.view.width
                        height: Math.max(44, 20 + Math.ceil(metrics.height))
                        vertical: false
                        plate: root.plate
                        text: model.display ?? ""
                        iconSource: model.decoration
                        focused: ListView.isCurrentItem && allApps.activeFocus
                        onClicked: full.launch(allApps.model, index)
                        onMenuRequested: item => tileMenu.open(allApps.model, index, model.favoriteId ?? "", model.actionList, item)
                    }
                }
            }

            // Recommended
            Kirigami.Heading {
                visible: recent.visible
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                level: 5
                text: i18n("Recommended")
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            GridView {
                id: recent
                visible: !full.searching && !full.showAll
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: cellHeight
                clip: true
                interactive: false
                activeFocusOnTab: count > 0
                cellWidth: Math.floor(width / 2)
                cellHeight: Math.max(52, 16 + 2 * Math.ceil(metrics.height))
                // Whole rows only, so no tile is cut in half.
                readonly property int shown: Math.min(full.recentLimit, 2 * Math.floor(height / cellHeight))
                model: recentModel
                highlightMoveDuration: 0
                Accessible.role: Accessible.List
                Accessible.name: i18n("Recommended")
                Keys.onUpPressed: currentIndex >= 2 ? currentIndex -= 2 : full.focusContent()
                Keys.onDownPressed: if (currentIndex + 2 < Math.min(count, shown)) currentIndex += 2
                Keys.onRightPressed: currentIndex = Math.min(currentIndex + 1, Math.min(count, shown) - 1)
                Keys.onLeftPressed: currentIndex = Math.max(0, currentIndex - 1)
                Keys.onPressed: event => full.viewKey(event, recent)
                delegate: Tile {
                    required property int index
                    required property var model
                    visible: index < recent.shown
                    width: recent.cellWidth
                    height: recent.cellHeight
                    vertical: false
                    plate: root.plate
                    text: model.display ?? ""
                    detail: model.description ?? ""
                    iconSource: model.decoration
                    focused: GridView.isCurrentItem && recent.activeFocus
                    onClicked: full.launch(recentModel, index)
                    onMenuRequested: item => tileMenu.open(recentModel, index, model.favoriteId ?? "", model.actionList, item)
                }
                PC.Label {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    visible: recent.count === 0
                    wrapMode: Text.Wrap
                    text: i18n("Apps and files you use will show up here.")
                }
            }

            // Footer: user and power
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Kirigami.Theme.textColor
                opacity: 0.12
            }
            RowLayout {
                Layout.leftMargin: 12
                Layout.rightMargin: 12
                spacing: 8
                PC.ToolButton {
                    Layout.maximumWidth: full.width / 2
                    text: user.fullName || user.loginName
                    icon.source: user.faceIconUrl
                    icon.name: user.faceIconUrl.toString() === "" ? "user-identity" : ""
                    Accessible.description: i18n("Account settings")
                    onClicked: {
                        root.expanded = false;
                        KCM.KCMLauncher.openSystemSettings("kcm_users");
                    }
                    Keys.onPressed: event => full.typeToSearch(event)
                }
                Item { Layout.fillWidth: true }
                PC.ToolButton {
                    text: root.dark ? i18n("Light mode") : i18n("Dark mode")
                    display: PC.AbstractButton.IconOnly
                    icon.name: root.dark ? "weather-clear" : "weather-clear-night"
                    PC.ToolTip.text: text
                    PC.ToolTip.visible: hovered
                    onClicked: {
                        root.expanded = false;
                        exec.connectSource("spirit-theme toggle");
                    }
                    Keys.onPressed: event => full.typeToSearch(event)
                }
                PC.ToolButton {
                    text: i18n("Power")
                    display: PC.AbstractButton.IconOnly
                    icon.name: "system-shutdown"
                    PC.ToolTip.text: text
                    PC.ToolTip.visible: hovered
                    onClicked: powerMenu.popup(this, 0, -powerMenu.implicitHeight)
                    Keys.onPressed: event => full.typeToSearch(event)
                    PC.Menu {
                        id: powerMenu
                        PC.MenuItem { text: i18n("Lock"); icon.name: "system-lock-screen"; enabled: session.canLock; onTriggered: session.lock() }
                        PC.MenuItem { text: i18n("Sign out"); icon.name: "system-log-out"; enabled: session.canLogout; onTriggered: session.requestLogout() }
                        PC.MenuItem { text: i18n("Sleep"); icon.name: "system-suspend"; enabled: session.canSuspend; onTriggered: session.suspend() }
                        PC.MenuItem { text: i18n("Shut down"); icon.name: "system-shutdown"; enabled: session.canShutdown; onTriggered: session.requestShutdown() }
                        PC.MenuItem { text: i18n("Restart"); icon.name: "system-reboot"; enabled: session.canReboot; onTriggered: session.requestReboot() }
                    }
                }
            }
        }
    }
}
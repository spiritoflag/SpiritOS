// One app, file or search result: a vertical tile or a horizontal row.
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

T.AbstractButton {
    id: tile

    property var iconSource
    property string detail: ""
    property bool vertical: true
    property bool current: false    // chosen search result
    property bool focused: false    // keyboard position
    property real plate: 1

    // item is set when the menu key was used, so there is no pointer position.
    signal menuRequested(Item item)

    function openMenu(item) { menuRequested(item); }

    focusPolicy: Qt.NoFocus
    hoverEnabled: true
    padding: 8
    Accessible.role: Accessible.ListItem
    Accessible.name: text
    Accessible.description: detail

    PC.ToolTip.text: text
    PC.ToolTip.visible: hovered && label.truncated
    PC.ToolTip.delay: Kirigami.Units.toolTipDelay

    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: tile.menuRequested(null)
    }
    TapHandler {
        acceptedDevices: PointerDevice.TouchScreen
        onLongPressed: tile.menuRequested(null)
    }

    background: Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        radius: 6
        color: Qt.alpha("white", tile.plate * (tile.down ? 0.30 : (tile.hovered || tile.current || tile.focused) ? 0.45 : 0))
        border.width: tile.focused ? 2 : 0
        border.color: Kirigami.Theme.focusColor
    }
    contentItem: GridLayout {
        columns: tile.vertical ? 1 : 2
        rowSpacing: 4
        columnSpacing: 12
        Kirigami.Icon {
            Layout.alignment: tile.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            source: tile.iconSource
        }
        ColumnLayout {
            spacing: 0
            Layout.fillWidth: true
            Layout.fillHeight: tile.vertical
            PC.Label {
                id: label
                Layout.fillWidth: true
                Layout.fillHeight: tile.vertical
                horizontalAlignment: tile.vertical ? Text.AlignHCenter : Text.AlignLeft
                verticalAlignment: tile.vertical ? Text.AlignTop : Text.AlignVCenter
                text: tile.text
                textFormat: Text.PlainText
                elide: Text.ElideRight
                wrapMode: tile.vertical ? Text.Wrap : Text.NoWrap
                maximumLineCount: tile.vertical ? 2 : 1
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.92
            }
            PC.Label {
                Layout.fillWidth: true
                visible: !tile.vertical && text !== "" && text !== label.text
                text: tile.detail
                textFormat: Text.PlainText
                elide: Text.ElideRight
                maximumLineCount: 1
                opacity: 0.9
                font: Kirigami.Theme.smallFont
            }
        }
    }
}
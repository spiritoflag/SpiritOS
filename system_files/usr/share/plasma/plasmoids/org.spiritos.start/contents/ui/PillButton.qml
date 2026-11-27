// Small rounded button; the icon can follow the text.
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC

T.AbstractButton {
    id: pill

    property real plate: 1
    property bool iconAfter: false

    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: implicitContentHeight + topPadding + bottomPadding
    padding: 6
    leftPadding: 10
    rightPadding: 10
    focusPolicy: Qt.TabFocus
    hoverEnabled: true
    Accessible.role: Accessible.Button
    Accessible.name: text
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()

    background: Rectangle {
        radius: 6
        color: Qt.alpha("white", pill.plate * (pill.down ? 0.35 : pill.hovered ? 0.6 : 0.45))
        border.width: pill.visualFocus ? 2 : 0
        border.color: Kirigami.Theme.focusColor
    }
    contentItem: RowLayout {
        spacing: 4
        layoutDirection: pill.iconAfter ? Qt.RightToLeft : Qt.LeftToRight
        Kirigami.Icon {
            Layout.preferredWidth: 12
            Layout.preferredHeight: 12
            source: pill.icon.name
        }
        PC.Label {
            text: pill.text
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.92
        }
    }
}
import Quickshell.Io
import QtQuick

import "../state"
import "../widgets"

Item {
    id: root

    // :> Label Text
    // The button's text
    property alias text: label.text
    // Scales the font size
    property real textScale: 1.2
    // Use a nerdfont-compatible font
    property bool icon: false
    // Use a monospace font
    property bool mono: false

    // :> Colours
    // The colour of the foreground (label)
    property alias colour: label.color
    // The colour of the background.
    property alias bgColour: bg.color
    // Whether to highlight the label with Theme.accent
    property bool accented: false

    // :> Interactivity
    // Whether the button can be interacted with (determines hover behaviour)
    property bool interactable: true
    // Whether right clicks should be accepted
    property bool rightClickable: false

    // Command to run on left click
    property var command: []
    // Command to run on right click
    property var rightCommand: []
    // Function to call on left click
    signal clicked()
    // Function to call on right click
    signal rightClicked()

    implicitWidth: parent.width
    implicitHeight: label.implicitHeight + 10

    Process {
        id: proc
    }

    Rectangle {
        id: bg
        anchors.fill: parent
        anchors.leftMargin: 5
        anchors.rightMargin: 5

        color: (root.interactable && mouseArea.containsMouse)
            ? Theme.crust : Theme.mantle
        radius: 15

        Behavior on color {
            ColorAnimation { duration: 150 }
        }
    }

    Text {
        id: label
        anchors.centerIn: parent
        horizontalAlignment: Text.AlignHCenter

        font.family: icon ? FontTheme.icon
            : mono ? FontTheme.mono
            : FontTheme.sans
        font.pixelSize: Qt.application.font.pixelSize * root.textScale
        color: accented ? Theme.accent
            : (root.interactable && mouseArea.containsMouse) ? Theme.accent
            : Theme.text


        Behavior on color {
            ColorAnimation { duration: 150 }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent

        acceptedButtons: Qt.LeftButton
            | (root.rightClickable ? Qt.RightButton : 0)
        hoverEnabled: root.interactable
        onClicked: (mouse) => {
            if (!root.interactable) return;

            let cmd = [];
            let sig = (() => {});
            switch (mouse.button) {
                case Qt.LeftButton:
                    cmd = root.command;
                    sig = root.clicked;
                    break;
                case Qt.RightButton:
                    cmd = root.rightCommand;
                    sig = root.rightClicked;
                    break;
                default:
                    return;
            }

            if (cmd.length > 0) {
                proc.command = cmd;
                proc.startDetached();
            }
            sig();
        }
    }
}

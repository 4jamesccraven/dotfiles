import Quickshell
import Quickshell.Services.Pipewire
import QtQuick

import "../state"
import "../widgets"

ShellButton {
    icon: true
    text: Audio.statusIcon + "\n" + (Audio.muted ? "-" : Audio.volumeStr)
    textScale: 0.85

    colour: (Audio.muted || Audio.volume > 1.0) ? Theme.red
        : Theme.text

    onRightClicked: Audio.toggleMute()
    rightClickable: true
    command: ["pavucontrol"]

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: (wheel) => {
            wheel.angleDelta.y > 0 ? Audio.increment() : Audio.decrement()
        }
    }
}

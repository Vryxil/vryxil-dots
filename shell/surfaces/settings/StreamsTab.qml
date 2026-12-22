// Qué está sonando y quién está escuchando, cada uno con su volumen.
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core
import qs.design

ColumnLayout {
    id: root
    property var page
    property int unfolded: -1
    spacing: 10
    Heading { visible: Sound.playing.length > 0; Layout.topMargin: 2; text: "Suenan ahora" }
    Repeater {
        model: ScriptModel { values: Sound.playing }
        StreamRow { required property var modelData; node: modelData; open: root.unfolded === modelData.id; onUnfold: root.unfolded = open ? -1 : modelData.id; onSettled: root.page.reveal(this) }
    }
    Heading { visible: Sound.recording.length > 0; text: "Te escuchan ahora" }
    Repeater {
        model: ScriptModel { values: Sound.recording }
        StreamRow { required property var modelData; node: modelData; open: root.unfolded === modelData.id; onUnfold: root.unfolded = open ? -1 : modelData.id; onSettled: root.page.reveal(this) }
    }
    ColumnLayout {
        visible: Sound.streams.length === 0
        Layout.fillWidth: true
        Layout.topMargin: 30
        spacing: 6
        Glyph { Layout.alignment: Qt.AlignHCenter; name: "music"; size: 34; color: Theme.ink3 }
        T { Layout.alignment: Qt.AlignHCenter; role: "serif"; size: 22; font.italic: true; color: Theme.ink2; text: "Nada suena ahora" }
        T { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; role: "caption"; text: "Cuando una aplicación haga ruido o use el micrófono, aparecerá aquí con su propio volumen." }
    }
}

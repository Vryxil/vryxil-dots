// Aplicaciones predeterminadas. Cada oficio es un doblez: se despliega y enseña quién puede hacerlo.
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.design

Page {
    id: root
    title: "Aplicaciones"
    lead: "Qué programa abre cada cosa. Vale en todo el escritorio, no solo en Plissé."
    property string unfolded: ""
    Component.onCompleted: { Apps.watching = true; Apps.scan(); }
    Component.onDestruction: Apps.watching = false

    T {
        visible: Apps.failure !== ""
        role: "caption"; color: Theme.bad; text: Apps.failure
        wrapMode: Text.WordWrap; Layout.fillWidth: true
    }
    ColumnLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 4                // sitio para el contorno del foco
        Layout.topMargin: 4
        spacing: 8
        Repeater {
            model: Apps.roles.length
            AppRole {
                required property int index
                info: Apps.roles[index]
                open: root.unfolded === info.id
                onToggled: root.unfolded = open ? "" : info.id
                onPicked: app => { root.unfolded = ""; Apps.pick(info.id, app); }
                onSettled: root.reveal(this)
            }
        }
    }
    T {
        role: "caption"
        text: "¿Falta alguna? Instálala y aparecerá aquí sola. Una aplicación ya abierta puede necesitar reiniciarse para enterarse del cambio."
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
        Layout.maximumWidth: 640
    }
}

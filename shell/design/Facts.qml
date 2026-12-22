// Datos sueltos en columnas: etiqueta pequeña y valor debajo. Los vacíos no se muestran.
import QtQuick
import qs.core

Flow {
    id: root
    property var rows: []               // [[etiqueta, valor], …]
    spacing: 28
    Repeater {
        model: root.rows.filter(r => r[1])
        Column {
            required property var modelData
            spacing: 3
            T { role: "caption"; size: 11; text: parent.modelData[0] }
            T { role: "mono"; size: 12; text: parent.modelData[1]; color: Theme.ink2 }
        }
    }
}

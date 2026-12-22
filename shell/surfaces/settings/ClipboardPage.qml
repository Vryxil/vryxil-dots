import QtQuick
import QtQuick.Layouts
import qs.core
import qs.design

Page {
    id: root
    title: "Portapapeles"
    lead: "Guarda lo que copias para volver a usarlo. Se abre con Super + V."
    readonly property var cfg: Config.clipboard
    readonly property var excluded: cfg.excludeApps ?? []
    property bool confirming: false
    Component.onCompleted: Clip.refresh()

    Setting {
        title: "Guardar historial"
        Toggle { checked: root.cfg.enabled ?? true; onToggled: v => Config.set("clipboard", "enabled", v) }
    }
    Setting {
        title: "Modo privado"; note: "Pausa la captura hasta que lo desactives o cierres la sesión."
        Toggle { checked: Clip.paused; onToggled: v => Clip.pause(v) }
    }
    Setting {
        title: "Dónde se guarda"
        note: root.cfg.persist === "disk" ? "En tu carpeta personal, con permisos solo para ti. Sobrevive al reinicio." : "En memoria. Se borra al cerrar la sesión o apagar."
        Choice {
            value: root.cfg.persist ?? "session"
            options: [{ value: "session", label: "Solo esta sesión" }, { value: "disk", label: "Siempre" }]
            // Lo cambia `plisse`, que además mueve el historial y borra la copia anterior.
            onPicked: v => Clip.persist(v)
        }
    }
    Setting {
        title: "Elementos"
        Choice {
            value: root.cfg.maxItems ?? 200
            options: [50, 100, 200, 500].map(n => ({ value: n, label: String(n) }))
            onPicked: v => Config.set("clipboard", "maxItems", v)
        }
    }
    Setting {
        title: "Guardar imágenes"
        Toggle { checked: root.cfg.images ?? true; onToggled: v => Config.set("clipboard", "images", v) }
    }
    Setting {
        title: "Pegar al elegir"; note: "Si lo desactivas, Enter solo copia y tú decides cuándo pegar."
        Toggle { checked: root.cfg.autoPaste ?? true; onToggled: v => Config.set("clipboard", "autoPaste", v) }
    }

    Heading { text: "Privacidad" }
    Setting {
        title: "Descartar secretos evidentes"; note: "Claves privadas, tokens de acceso conocidos y números de tarjeta."
        Toggle { checked: root.cfg.filterSecrets ?? true; onToggled: v => Config.set("clipboard", "filterSecrets", v) }
    }
    T {
        role: "caption"; Layout.fillWidth: true; wrapMode: Text.WordWrap
        text: "Lo que un gestor de contraseñas marca como sensible nunca se guarda. Una contraseña copiada desde una página web no lleva esa marca: para esos casos, usa el modo privado o borra la entrada."
    }
    T { role: "label"; size: 14; text: "Aplicaciones ignoradas" }
    Flow {
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: root.excluded
            Item {
                id: chip
                required property var modelData
                width: name.implicitWidth + 40; height: 30
                Sheet { anchors.fill: parent; radius: 7; petal: 14; color: Theme.raised }
                T { id: name; x: 12; anchors.verticalCenter: parent.verticalCenter; role: "caption"; size: 13; color: Theme.ink2; text: chip.modelData }
                Glyph { anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter } name: "close"; size: 12; color: over.hovered ? Theme.bad : Theme.ink3 }
                Tap { id: over; onClicked: Config.set("clipboard", "excludeApps", root.excluded.filter(a => a !== chip.modelData)) }
            }
        }
    }
    Field {
        Layout.preferredWidth: 340
        icon: "plus"
        placeholder: "Clase de la ventana, por ejemplo KeePassXC"
        onAccepted: { const v = text.trim(); if (v && !root.excluded.includes(v)) Config.set("clipboard", "excludeApps", [...root.excluded, v]); text = ""; }
    }
    Setting {
        title: "Borrar todo"
        note: Clip.entries.length ? `${Clip.entries.length} elementos guardados ahora.` : "No hay nada guardado."
        Row {
            spacing: 8
            Button { visible: root.confirming; text: "Cancelar"; onClicked: root.confirming = false }
            Button {
                kind: "danger"; icon: "trash"
                text: root.confirming ? "Sí, borrar" : "Borrar historial"
                enabled: Clip.entries.length > 0
                onClicked: { if (root.confirming) Clip.wipe(); root.confirming = !root.confirming; }
            }
        }
    }
}

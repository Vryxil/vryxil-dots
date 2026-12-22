import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import qs.core
import qs.design

Page {
    id: root
    title: "Fondos"
    lead: Wallpapers.scanning ? "Buscando imágenes…" : `${Wallpapers.items.length} fondos en la biblioteca.`
    readonly property var cfg: Config.wallpapers
    readonly property var folders: cfg.directories ?? []

    function expand(p: string): string { return p.trim().replace(/^~(?=\/|$)/, Config.home).replace(/(.)\/+$/, "$1"); }
    function save(list: var): void {
        Config.set("wallpapers", "directories", list);
        Wallpapers.rescan();
    }
    function add(path: string): void {
        const full = expand(path);
        if (full.startsWith("/") && !folders.map(expand).includes(full))
            save([...folders, Config.tilde(full)]);
        field.text = "";
    }

    Heading { text: "Carpetas" }
    Repeater {
        // Sin carpetas propias se usa la de imágenes del sistema, que es la primera del índice.
        model: root.folders.length ? root.folders : [Wallpapers.directories[0] ?? "~/Pictures/Wallpapers"]
        RowLayout {
            id: row
            required property var modelData
            readonly property var fault: Wallpapers.rejected.find(r => r.path === Config.tilde(root.expand(modelData)))
            Layout.fillWidth: true
            spacing: 12
            Glyph { name: "folder"; size: 18; color: row.fault ? Theme.bad : Theme.accent }
            ColumnLayout {
                spacing: 0
                Layout.fillWidth: true
                T { role: "label"; size: 14; text: Config.tilde(row.modelData); Layout.fillWidth: true; elide: Text.ElideMiddle }
                T { role: "caption"; color: row.fault ? Theme.bad : Theme.ink3; text: row.fault?.reason ?? (root.folders.length ? "" : "Carpeta predeterminada"); visible: text !== "" }
            }
            Button { visible: root.folders.length > 0; kind: "quiet"; icon: "close"; onClicked: root.save(root.folders.filter(f => f !== row.modelData)) }
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        RowLayout {
            spacing: 10
            Field {
                id: field
                Layout.fillWidth: true
                icon: "plus"
                placeholder: "Añadir una carpeta, por ejemplo ~/Imágenes/Paisajes"
                onAccepted: if (text.trim()) root.add(text)
                // Tabulador completa con la primera sugerencia, como en la terminal.
                Keys.onTabPressed: e => {
                    const first = hints.count ? hints.itemAt(0) : null;
                    if (text && first && root.expand(text) !== first.full) text = Config.tilde(first.full) + "/";
                    else e.accepted = false;
                }
            }
            Button { text: "Añadir"; kind: "solid"; enabled: field.text.trim().length > 1; onClicked: root.add(field.text) }
        }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            visible: field.text !== ""
            FolderListModel {
                id: dir
                readonly property string typed: root.expand(field.text || "/")
                readonly property string parentPath: field.text.endsWith("/") ? typed : typed.slice(0, typed.lastIndexOf("/")) || "/"
                readonly property string prefix: field.text.endsWith("/") ? "" : typed.slice(typed.lastIndexOf("/") + 1)
                folder: "file://" + encodeURI(parentPath)
                nameFilters: [prefix + "*"]
                showFiles: false
                caseSensitive: false
            }
            Repeater {
                id: hints
                model: field.text ? dir : null
                Item {
                    id: hint
                    required property string filePath
                    required property string fileName
                    required property int index
                    readonly property string full: filePath
                    visible: index < 8
                    width: visible ? label.implicitWidth + 24 : 0
                    height: 28
                    Sheet { anchors.fill: parent; radius: 6; petal: 12; color: over.hovered ? Theme.bloom : Theme.raised }
                    T { id: label; anchors.centerIn: parent; role: "caption"; text: hint.fileName; color: over.hovered ? Theme.bloomInk : Theme.ink2 }
                    Tap { id: over; onClicked: { field.text = Config.tilde(hint.full) + "/"; field.focusInput(); } }
                }
            }
        }
    }
    Setting {
        title: "Incluir subcarpetas"; note: "Cada subcarpeta aparece como una colección en la galería."
        Toggle { checked: root.cfg.recursive ?? true; onToggled: v => { Config.set("wallpapers", "recursive", v); Wallpapers.rescan(); } }
    }
    Setting {
        title: "Mostrar los fondos de Plissé"
        Toggle { checked: root.cfg.bundled ?? true; onToggled: v => { Config.set("wallpapers", "bundled", v); Wallpapers.rescan(); } }
    }
    Setting {
        title: "Biblioteca"
        note: Wallpapers.error || (Wallpapers.scanning ? "Actualizando…" : "Se actualiza sola al abrir la galería. No hace falta cerrar la sesión.")
        Row {
            spacing: 8
            Button { icon: "refresh"; text: "Actualizar"; enabled: !Wallpapers.scanning; onClicked: Wallpapers.rescan() }
            Button { icon: "gallery"; text: "Abrir galería"; onClicked: Ui.show("gallery") }
        }
    }
    ColumnLayout {
        visible: Wallpapers.rejected.length > 0
        spacing: 3
        T { role: "label"; text: "Archivos omitidos" }
        Repeater {
            model: Wallpapers.rejected.slice(0, 6)
            T { required property var modelData; role: "caption"; text: `${modelData.path}: ${modelData.reason}`; elide: Text.ElideMiddle; Layout.fillWidth: true; Layout.maximumWidth: 640 }
        }
        T { role: "caption"; visible: Wallpapers.rejected.length > 6; text: `y ${Wallpapers.rejected.length - 6} más` }
    }

    Heading { text: "Galería" }
    Setting {
        title: "Orden"
        Choice {
            value: root.cfg.sort ?? "name"
            options: [{ value: "name", label: "Nombre" }, { value: "recent", label: "Recientes" }, { value: "tone", label: "Tono" }]
            onPicked: v => { Config.set("wallpapers", "sort", v); Wallpapers.rescan(); }
        }
    }
    Setting {
        title: "Al iniciar sesión"
        Choice {
            value: root.cfg.onLogin ?? "last"
            options: [{ value: "last", label: "El último elegido" }, { value: "random", label: "Uno al azar" }]
            onPicked: v => Config.set("wallpapers", "onLogin", v)
        }
    }

    Heading { text: "Cambio de fondo" }
    Setting {
        title: "Transición"
        Choice {
            value: root.cfg.transition ?? "pleat"
            options: [{ value: "pleat", label: "Cortina plisada" }, { value: "veil", label: "Velo" }, { value: "none", label: "Ninguna" }]
            onPicked: v => Config.set("wallpapers", "transition", v)
        }
    }
    Setting {
        title: "Encuadre"
        Choice {
            value: root.cfg.fit ?? "cover"
            options: [{ value: "cover", label: "Llenar" }, { value: "contain", label: "Imagen completa" }]
            onPicked: v => Config.set("wallpapers", "fit", v)
        }
    }
    Setting {
        title: "Profundidad al cambiar de escritorio"; note: "El fondo se desliza unos píxeles detrás de las ventanas."
        Toggle { checked: root.cfg.parallax ?? true; onToggled: v => Config.set("wallpapers", "parallax", v) }
    }
}

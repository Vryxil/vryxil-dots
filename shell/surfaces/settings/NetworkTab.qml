// Wi-Fi, cable y VPN.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import qs.core
import qs.design

ColumnLayout {
    id: root
    required property var page
    spacing: 16
    property string unfolded: ""
    property var hold: []               // con algo desplegado, la lista no se reordena bajo el cursor
    property bool all: false
    readonly property int few: 7
    readonly property bool ready: Link.network?.ready ?? true

    // Primero la que está en uso, luego las conocidas y después por señal, en cuatro niveles para que no bailen.
    readonly property var near: {
        const level = n => Math.ceil(n.signalStrength * 4), list = Net.networks.filter(n => n.name && (n.signalStrength > 0 || n.connected));
        const place = n => { const i = hold.indexOf(n); return i < 0 ? 999 : i; };
        return list.sort((a, b) => hold.length ? place(a) - place(b) : b.connected - a.connected || b.known - a.known || level(b) - level(a) || a.name.localeCompare(b.name));
    }
    // Las que no están cerca se deciden con cada lectura completa: así, al olvidar una cercana no asoma aquí un momento.
    readonly property var reachable: { const out = []; for (const n of Net.networks) for (const s of n.nmSettings) out.push(s.uuid); return out; }
    property var away: []
    function sortAway(): void { away = Link.saved.filter(s => !reachable.includes(s.id)); }
    onReachableChanged: look.restart()
    Component.onCompleted: sortAway()
    Connections { target: Link; function onSavedChanged(): void { root.sortAway(); } }
    Timer { id: look; interval: 700; onTriggered: Link.scan() }
    function unfold(name: string): void {
        unfolded = unfolded === name ? "" : name;
        hold = unfolded ? [...near] : [];
    }

    Binding { target: Net.wifi; property: "scannerEnabled"; value: true; when: Net.wifi !== null && Net.wifiOn; restoreMode: Binding.RestoreBindingOrValue }

    // ------------------------------------------------ sin NetworkManager
    Fold {
        visible: !root.ready
        icon: "info"; title: Link.network?.other ? `La red la lleva ${Link.network.other}` : "NetworkManager no está en marcha"
        note: "Para ver y elegir redes aquí hace falta NetworkManager. Tu conexión actual sigue funcionando."
        noteColor: Theme.ink2
        open: root.unfolded === "manager"
        onPressed: root.unfold("manager")
        onUnfold: root.unfold("manager")
        onSettled: root.page.reveal(this)
        T {
            width: parent.width; role: "caption"; wrapMode: Text.WordWrap
            text: (Link.network?.installed ? "Está instalado, pero sin activar. " : "") + "El cambio corta la red un momento y hay que volver a escribir la contraseña del Wi-Fi, así que Plissé no lo hace por su cuenta. Los pasos están en docs/uso.md, en «Conectividad»."
        }
    }

    // ------------------------------------------------ portal de acceso
    Fold {
        visible: Net.portal
        icon: "globe"; title: "Esta red pide que inicies sesión"; note: "Ábrela en el navegador para tener Internet."
        noteColor: Theme.warn; lit: true; foldable: false
        onPressed: Quickshell.execDetached(["xdg-open", "http://ping.archlinux.org/"])
        trailing: T { role: "label"; text: "Abrir"; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter }
    }

    // ------------------------------------------------ cable
    Heading { visible: root.ready && cables.count > 0; text: "Cable" }
    Repeater {
        id: cables
        model: ScriptModel { values: Net.devices.filter(d => d.type === DeviceType.Wired) }
        WiredRow {
            required property var modelData
            device: modelData
            open: root.unfolded === modelData.name
            onUnfold: root.unfold(modelData.name)
            onSettled: root.page.reveal(this)
        }
    }

    // ------------------------------------------------ Wi-Fi
    Heading {
        visible: root.ready
        text: "Wi-Fi"
        Toggle { visible: Net.hasWifi; checked: Net.wifiOn; enabled: !Net.blocked; onToggled: Net.toggle(); Layout.topMargin: 6 }
    }
    T {
        visible: root.ready && text !== ""
        role: "caption"; Layout.fillWidth: true; wrapMode: Text.WordWrap
        text: !Net.hasWifi ? (Link.wifiCard ? "La tarjeta Wi-Fi está, pero NetworkManager no la maneja." : "Este equipo no tiene Wi-Fi, o su controlador no está cargado.")
            : Net.blocked ? "El Wi-Fi está apagado con un interruptor o una tecla del equipo (suele ser Fn y un avión)."
            : !Net.wifiOn ? (Link.airplane ? "Apagado por el modo avión." : "Apagado.")
            : root.near.length === 0 ? "Buscando redes…" : ""
    }
    ColumnLayout {
        visible: Net.hasWifi && Net.wifiOn
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: ScriptModel { values: root.all ? root.near : root.near.slice(0, root.few) }
            NetRow {
                required property var modelData
                network: modelData
                open: root.unfolded === modelData.name
                onUnfold: root.unfold(modelData.name)
                onSettled: root.page.reveal(this)
            }
        }
        Button {
            visible: root.near.length > root.few
            kind: "quiet"; text: root.all ? "Ver menos" : `Ver ${root.near.length - root.few} más`
            onClicked: root.all = !root.all
        }
        Fold {
            icon: "eye"; title: "Otra red"; note: "Si no aparece porque oculta su nombre."
            open: root.unfolded === " otra"
            onPressed: root.unfold(" otra")
            onUnfold: root.unfold(" otra")
            onSettled: root.page.reveal(this)
            Column {
                width: parent.width; spacing: 10
                Row {
                    width: parent.width; spacing: 10
                    Field { id: ssid; width: (parent.width - 20 - go.width) / 2; placeholder: "Nombre de la red"; onAccepted: secret.focusInput() }
                    Field { id: secret; width: ssid.width; placeholder: "Contraseña, si tiene"; input.echoMode: TextInput.Password; onAccepted: go.join() }
                    Button {
                        id: go
                        kind: "solid"; text: hiddenJob.running ? "Conectando…" : "Conectar"
                        enabled: ssid.text !== "" && !hiddenJob.running && (secret.text === "" || secret.text.length >= 8)
                        function join(): void { if (enabled) hiddenJob.go(ssid.text, secret.text); }
                        onClicked: join()
                    }
                }
                T { visible: text !== ""; width: parent.width; role: "caption"; color: Theme.bad; text: hiddenJob.failure; wrapMode: Text.WordWrap }
            }
        }
        Fold {
            visible: root.away.length > 0
            icon: "heart"; title: "Guardadas que no están cerca"
            note: root.away.length === 1 ? root.away[0].name : `${root.away.length} redes. Se conectan solas cuando vuelven a estar al alcance.`
            open: root.unfolded === " lejos"
            onPressed: root.unfold(" lejos")
            onUnfold: root.unfold(" lejos")
            onSettled: root.page.reveal(this)
            Column {
                width: parent.width; spacing: 2
                Repeater {
                    model: ScriptModel { values: root.away; objectProp: "id" }
                    Item {
                        required property var modelData
                        width: parent.width; height: 36
                        T { role: "body"; text: parent.modelData.name; width: parent.width - 100; anchors.verticalCenter: parent.verticalCenter }
                        Button { anchors.right: parent.right; kind: "danger"; implicitHeight: 30; text: "Olvidar"; anchors.verticalCenter: parent.verticalCenter; enabled: !Link.busy; onClicked: Link.run(["forget", parent.modelData.id]) }
                    }
                }
            }
        }
    }
    HiddenJob { id: hiddenJob; onDone: { ssid.text = ""; secret.text = ""; root.unfold(" otra"); } }

    // ------------------------------------------------ VPN
    Heading { visible: Link.vpn.length > 0; text: "VPN" }
    Repeater {
        model: ScriptModel { values: Link.vpn; objectProp: "id" }     // al releerlas no se rehacen las filas
        Setting {
            required property var modelData
            title: modelData.name
            note: Link.task.startsWith("vpn " + modelData.id) ? (modelData.on ? "Desconectando…" : "Conectando…") : modelData.on ? "Conectada" : "Desconectada"
            Toggle { checked: parent.parent.modelData.on; enabled: !Link.busy; onToggled: v => Link.run(["vpn", parent.parent.modelData.id, v ? "on" : "off"]) }
        }
    }
}

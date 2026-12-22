// Una red Wi-Fi. Pulsarla hace lo que toca: conectar, pedir la contraseña o enseñar los detalles.
import QtQuick
import Quickshell
import Quickshell.Networking
import qs.core
import qs.design

Fold {
    id: root
    property var network
    readonly property bool linked: network?.connected ?? false
    readonly property bool known: network?.known ?? false
    readonly property bool busy: network?.stateChanging ?? false
    readonly property bool business: Net.business(network)
    readonly property bool asks: !Net.open(network) && !business && (!known || wrong)
    property bool wrong: false          // la contraseña guardada o escrita no vale
    property bool fresh: false          // no estaba guardada antes de intentarlo
    property string failure: ""
    readonly property var profile: network?.nmSettings?.[0] ?? null

    arrives: true
    split: true
    lit: linked
    title: network?.name ?? ""
    note: failure || (busy ? (network.state === ConnectionState.Disconnecting ? "Desconectando…" : "Conectando…") : linked ? "Conectada" + (facts.band ? ` · ${facts.band}` : "") : (known ? "Guardada · " : "") + Net.guard(network))
    noteColor: failure ? Theme.bad : linked ? Theme.good : Theme.ink3
    lead: Signal { strength: root.network?.signalStrength ?? 0; color: root.linked ? Theme.accent : Theme.ink2 }
    trailing: Glyph { visible: !Net.open(root.network); name: "lock"; size: 15; color: Theme.ink3; anchors.verticalCenter: parent.verticalCenter }

    onPressed: {
        if (busy) return;
        if (linked || asks || (business && !known)) unfold();
        else join("");
    }
    onOpenChanged: {
        if (open && asks) password.focusInput();
        if (!open) drop();
    }
    Component.onDestruction: drop()
    // Un intento fallido deja la red guardada con una contraseña que no vale: si no se corrige, se retira.
    function drop(): void {
        password.text = "";
        if (wrong && fresh && !linked) network?.forget();
        wrong = false;
    }
    function join(secret: string): void {
        failure = "";
        before = Net.network;
        if (!known) fresh = true;
        if (secret) network.connectWithPsk(secret);
        else network.connect();
        watch.restart();
    }
    onLinkedChanged: if (linked) { watch.stop(); failure = ""; wrong = false; fresh = false; if (open) unfold(); }
    Connections {
        target: root.network
        function onConnectionFailed(reason: int): void {
            watch.stop();
            if (reason === ConnectionFailReason.WifiNetworkLost) { root.failure = "Ya no está al alcance."; return; }
            if (Net.open(root.network) || root.business) { root.failure = "No se ha podido conectar."; return; }
            root.wrong = true;
            root.failure = reason === ConnectionFailReason.WifiClientFailed ? "No se ha podido conectar. Comprueba la contraseña." : "La contraseña no es correcta.";
            // Queda seleccionada: se puede escribir encima.
            if (root.open) { password.focusInput(); password.input.selectAll(); }
            else root.unfold();
        }
    }
    // NetworkManager puede rechazar la petición sin más (por ejemplo, por permisos) y no llega ningún aviso.
    // Si entretanto se ha elegido otra red, no hay nada que contar.
    property var before: null
    Timer { id: watch; interval: 5000; onTriggered: if (!root.busy && !root.linked && Net.network === root.before && !Net.networks.some(n => n.stateChanging)) root.failure = "NetworkManager no ha aceptado la conexión." }

    Column {
        width: parent.width; spacing: 14
        Details { id: facts; width: parent.width; visible: root.linked; device: Net.wifi?.name ?? ""; wanted: root.linked && root.open }
        T {
            visible: root.business && !root.known
            width: parent.width; role: "caption"; wrapMode: Text.WordWrap
            text: "Las redes de empresa o universidad piden usuario y, a menudo, un certificado. Añádela con el editor de NetworkManager (paquete nm-connection-editor) y después aparecerá aquí como guardada."
        }
        Row {
            visible: root.asks
            width: parent.width; spacing: 10
            Field {
                id: password
                width: parent.width - peek.width - enter.width - 20
                icon: "lock"; placeholder: "Contraseña"
                input.echoMode: peek.current ? TextInput.Normal : TextInput.Password
                onAccepted: enter.join()
            }
            Button { id: peek; kind: "quiet"; icon: "eye"; onClicked: current = !current }
            Button {
                id: enter
                kind: "solid"; text: root.busy ? "Conectando…" : "Conectar"
                // WPA exige entre 8 y 63 letras, o 64 cifras hexadecimales.
                enabled: !root.busy && password.text.length >= 8 && password.text.length <= 64
                function join(): void { if (enabled) root.join(password.text); }
                onClicked: join()
            }
        }
        Row {
            visible: root.linked || !root.asks && (root.known || !root.business)
            spacing: 10
            Button { visible: root.linked; text: "Desconectar"; onClicked: { root.network.disconnect(); root.unfold(); } }
            Button { visible: !root.linked; kind: "solid"; text: "Conectar"; enabled: !root.busy; onClicked: root.join("") }
            Button { visible: root.known; kind: "danger"; text: "Olvidar"; onClicked: root.network.forget() }
        }
        Setting {
            visible: root.profile !== null && root.known && !root.asks
            width: parent.width
            title: "Conectar sola"; note: "Cuando esté al alcance."
            Toggle {
                id: auto
                property bool value: root.profile?.read()?.connection?.autoconnect ?? true
                checked: value
                onToggled: v => { value = v; root.profile.write({ connection: { autoconnect: v } }); }
            }
        }
    }
}

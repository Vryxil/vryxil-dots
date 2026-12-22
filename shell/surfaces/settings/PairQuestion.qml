// Lo que hay que confirmar o escribir para emparejar.
import QtQuick
import qs.core
import qs.design

Column {
    id: root
    property var question: null         // { event, kind, code }
    readonly property string kind: question?.event === "show" ? "show" : question?.kind ?? ""
    property bool eager: false          // la ha provocado quien está delante: el teclado ya espera en la respuesta
    spacing: 14
    onQuestionChanged: Qt.callLater(take)
    function take(): void {
        if (kind === "type") code.focusInput();
        else if (eager && kind !== "" && kind !== "show") yes.forceActiveFocus();
    }
    T {
        width: parent.width; role: "body"; wrapMode: Text.WordWrap; color: Theme.ink2
        text: ({ confirm: "¿Aparece este mismo número en el dispositivo?", show: "Escribe este código en el dispositivo y pulsa Intro.", allow: "¿Permitir que se empareje con este equipo?", type: "Escribe el código del dispositivo. Suele venir en su manual; prueba con 0000." })[root.kind] ?? ""
    }
    T { visible: text !== ""; role: "display"; size: 44; text: { const c = root.question?.code ?? ""; return c.length === 6 ? c.slice(0, 3) + " " + c.slice(3) : c; } }
    Row {
        spacing: 10
        Field { id: code; visible: root.kind === "type"; width: 180; placeholder: "0000"; onAccepted: Blue.answer(root.question.device, text) }
        Button {
            id: yes
            visible: root.kind !== "show"
            kind: "solid"; text: ({ confirm: "Sí, coincide", allow: "Permitir" })[root.kind] ?? "Aceptar"
            enabled: root.kind !== "type" || code.text !== ""
            onClicked: Blue.answer(root.question.device, root.kind === "type" ? code.text : true)
        }
        Button { text: root.kind === "confirm" ? "No" : "Cancelar"; onClicked: root.kind === "show" ? Blue.cancel(root.question.device) : Blue.answer(root.question.device, false) }
    }
}

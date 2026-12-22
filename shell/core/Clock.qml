pragma Singleton

import QtQuick
import Quickshell

Singleton {
    readonly property date now: clock.date
    readonly property var es: Qt.locale("es_ES")
    readonly property string time: Qt.formatTime(now, Config.clock24 ? "HH:mm" : "h:mm")
    readonly property string day: es.toString(now, "dddd")
    readonly property string date: es.toString(now, "d 'de' MMMM")
    readonly property string brief: es.toString(now, "ddd d")
    SystemClock { id: clock; precision: SystemClock.Minutes }
}

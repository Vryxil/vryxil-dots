pragma Singleton

// Lo último que se averiguó de cosas que casi nunca cambian. Las páginas de Ajustes se abren con esto ya puesto y
// lo confirman después: sin huecos en blanco y sin rehacerse a mitad del gesto.
import QtQuick
import Quickshell

Singleton {
    property var monitors: []           // `plisse display list`
    property var about: ({})            // `plisse about`
}

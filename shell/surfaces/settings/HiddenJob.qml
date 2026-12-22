// Conecta con una red oculta. La contraseña viaja por la entrada del proceso, no en su línea de órdenes.
import QtQuick
import Quickshell.Io
import qs.core

Process {
    id: root
    property string failure: ""
    property string secret
    signal done()
    function go(name: string, password: string): void {
        failure = "";
        secret = password;
        command = [Config.bin, "link", "hidden", "--", name];
        running = true;
    }
    stdinEnabled: true
    onStarted: { write(secret + "\n"); secret = ""; }
    stderr: StdioCollector { id: err }
    onExited: code => { code ? failure = err.text.trim().replace(/^plisse: /, "") : done(); }
}

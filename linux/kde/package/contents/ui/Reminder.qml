// Erinnerungen als KDE-Benachrichtigung (KNotification) mit den Knoepfen "Erledigt" und "In 15 Min nochmal" (seit 2.2.0).
// Ersetzt "notify-send --wait": Unter Ubuntu/Kubuntu 26.04 erlaubt das AppArmor-Profil von notify-send nur das Senden,
// Plasmas Antwort (welcher Knopf gedrueckt wurde) kam nie an - die Knoepfe taten nichts, und jede Erinnerung liess einen
// wartenden Prozess zurueck (gefunden 29.11.2026). Die Meldung geht jetzt direkt aus Plasma heraus.
// Eigene Datei, per Loader geladen: fehlt das Modul org.kde.notification, laeuft der Rest des Widgets trotzdem
// (main.qml nimmt dann notify-send ohne Knoepfe).
import QtQuick
import org.kde.notification

Item {
    id: rem
    // eigene Benachrichtigungs-Art "Task Board" (taskboard.notifyrc, legt das Setup an); fehlt die Datei, die allgemeine
    // von Plasma - die Meldung kommt dann trotzdem, nur unter dem Namen der Arbeitsflaeche
    property bool ownConfig: false
    signal done(string key)
    signal snooze(string key)

    Component {
        id: proto
        Notification {
            property string key: ""
            componentName: rem.ownConfig ? "taskboard" : "plasma_workspace"
            eventId: rem.ownConfig ? "reminder" : "notification"
            title: "Todo fällig"
            iconName: "checkbox"
            urgency: Notification.CriticalUrgency
            autoDelete: false
            actions: [
                NotificationAction { label: "Erledigt"; onActivated: rem.done(key) },
                NotificationAction { label: "In 15 Min nochmal"; onActivated: rem.snooze(key) }
            ]
            onClosed: destroy()
        }
    }

    // true = Meldung ist unterwegs
    function show(key, body) {
        var n = proto.createObject(rem, { key: key, text: body });
        if (!n) return false;
        n.sendEvent();
        return true;
    }
}

#!/bin/sh
# Task Board steuern - fuer die Eintraege im Startmenue (seit 2.2.0):
#   control.sh start     Task Board (wieder) zeigen: Pause aufheben, Plasma starten, falls es nicht laeuft, und das
#                        Widget auf den Desktop holen, wenn es dort fehlt (es liegt z. B. auf einer anderen Aktivitaet
#                        oder auf einem Bildschirm, der gerade nicht angeschlossen ist, oder wurde entfernt)
#   control.sh restart   Plasma neu starten (Task Board laeuft darin) und danach wie "start"
#   control.sh stop      Task Board bis zum naechsten Anmelden anhalten: Liste und Seitenleiste verschwinden, kein
#                        Abgleich, keine Erinnerungen. "start" oder "restart" holt es zurueck.
#   control.sh show      Liste nach vorn holen bzw. wieder wegschieben (Tastenkuerzel Meta+Shift+L, seit 2.3.0)
APP="Task Board"
PLUGIN_ID="io.github.fantastesy.taskboard"
SHORTCUT="Meta+Shift+T"
DIR="${XDG_DATA_HOME:-$HOME/.local/share}/taskboard"
CONF_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/taskboard"
CONF="$CONF_DIR/config"
# Merker fuer ein Widget, das gerade auf diesen Desktop umzieht (bricht der Umzug ab, holt "start" ihn hieraus nach)
MOVE_FILE="$CONF_DIR/widget-holen.json"
LOG="$DIR/update.log"
# Pause: liegt im Laufzeitordner der Sitzung, den das System beim Abmelden und Neustart leert - deshalb gilt sie
# nur bis dahin. Das Widget (main.qml) schaut alle 2 Sekunden nach diesem Merker.
STOP_FLAG="${XDG_RUNTIME_DIR:-/tmp}/taskboard-stopped-$(id -u)"
ACTION="${1:-start}"

log() { mkdir -p "$DIR"; printf '%s %s\n' "$(date +%FT%T)" "Startmenue $ACTION: $*" >> "$LOG"; }
note() { command -v notify-send >/dev/null 2>&1 && notify-send -a "$APP" -i checkbox "$1" "$2"; }

case "$ACTION" in start|restart|stop|show) ;; *) echo "Aufruf: control.sh start|restart|stop|show" >&2; exit 2 ;; esac

# Neustart abgekoppelt ausfuehren: als eigener kurzlebiger systemd-Dienst. Plasma startet Programme aus dem
# Startmenue zwar ohnehin getrennt von sich, so bleibt es aber auch bei anderen Startern sicher.
if [ "$ACTION" = restart ] && [ -z "${TASKBOARD_DETACHED:-}" ] && command -v systemd-run >/dev/null 2>&1; then
    systemd-run --user --quiet --collect --setenv=TASKBOARD_DETACHED=1 sh "$0" restart >/dev/null 2>&1 && exit 0
fi

# Starten/Neustarten nicht doppelt laufen lassen (zweimal schnell hintereinander geklickt)
if [ "$ACTION" != stop ] && [ "$ACTION" != show ] && command -v flock >/dev/null 2>&1; then
    exec 9>"${XDG_RUNTIME_DIR:-/tmp}/taskboard-control-$(id -u).lock"
    flock -n 9 || exit 0
fi

# Plasma-Skript ueber D-Bus ausfuehren und seine Ausgabe (print) zurueckgeben (qdbus6, qdbus oder gdbus)
plasma_query() {
    for q in qdbus6 qdbus-qt6 qdbus; do
        if command -v "$q" >/dev/null 2>&1; then
            "$q" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$1" 2>/dev/null && return 0
        fi
    done
    command -v gdbus >/dev/null 2>&1 && gdbus call --session --dest org.kde.plasmashell --object-path /PlasmaShell \
        --method org.kde.PlasmaShell.evaluateScript "$1" 2>/dev/null
}
# Wert aus der Ausgabe eines Plasma-Skripts: das Skript schreibt NAME=wert#NAME#
pick() { printf '%s' "$2" | tr -d '\n' | sed -n "s/.*$1=\(.*\)#$1#.*/\1/p"; }

plasma_running() { pgrep -u "$(id -u)" -x plasmashell >/dev/null 2>&1; }
plasma_ready() { case "$(plasma_query 'print("BEREIT")')" in *BEREIT*) return 0 ;; esac; return 1; }
wait_plasma() {   # bis Plasma Skripte annimmt, hoechstens 30 Sekunden; $1 = danach noch so lange warten (Desktops laden)
    i=0
    while [ $i -lt 30 ]; do
        if plasma_ready; then sleep "${1:-0}"; return 0; fi
        sleep 1; i=$((i + 1))
    done
    return 1
}
# Aktivitaeten-Dienst: ohne ihn zeigt Plasma keinen Desktop (also auch keine Liste), die Aktivitaetsleiste bleibt leer
activities_up() {
    command -v systemctl >/dev/null 2>&1 || return 0
    systemctl --user cat plasma-kactivitymanagerd.service >/dev/null 2>&1 || return 0
    systemctl --user is-active --quiet plasma-kactivitymanagerd.service && return 0
    log "Aktivitaeten-Dienst lief nicht - wird gestartet"
    systemctl --user start plasma-kactivitymanagerd.service >> "$LOG" 2>&1
}
start_plasma() {
    log "Plasma lief nicht - wird gestartet"
    systemctl --user start plasma-plasmashell.service >> "$LOG" 2>&1
    sleep 3
    plasma_running && return 0
    if command -v kstart >/dev/null 2>&1; then kstart plasmashell >> "$LOG" 2>&1; sleep 3; fi
    plasma_running || (setsid plasmashell >/dev/null 2>&1 < /dev/null &)
}
reload_plasma() {   # wie update.sh --reload
    if [ "$(systemctl --user is-active plasma-plasmashell.service 2>/dev/null)" = active ] && systemctl --user restart plasma-plasmashell.service >> "$LOG" 2>&1; then :
    else
        if command -v kquitapp6 >/dev/null 2>&1; then kquitapp6 plasmashell >> "$LOG" 2>&1; else pkill -u "$(id -u)" -x plasmashell; fi
        for i in 1 2 3 4 5 6 7 8 9 10; do plasma_running || break; sleep 0.5; done
        if command -v kstart >/dev/null 2>&1; then kstart plasmashell >> "$LOG" 2>&1; fi
        sleep 2
        plasma_running || (setsid plasmashell >/dev/null 2>&1 < /dev/null &)
    fi
}

# ---------- Widget auf diesen Desktop holen ----------
# Ergebnis in RESULT: da | geholt | neu | kein-desktop | fehler
#   da      Task Board liegt auf einem Desktop, der gerade zu sehen ist (oder steckt von Hand in einer Leiste)
#   geholt  lag woanders und ist umgezogen - mit allen Einstellungen, Platz und Tastenkuerzel
#   neu     war nirgends mehr und ist neu angelegt (Anzeige aus der Einrichtung, Kuerzel Meta+Shift+T)
# Umziehen in zwei Schritten wie beim Umzug in setup.sh (migrate_widget): in einem Schritt ordnet Plasma 6.6 das neue
# Widget danach neu an und verschiebt es.
JS_READ_ALL='function readAll(w, path, depth, res) {
    w.currentConfigGroup = path;
    var keys = w.configKeys, groups = w.configGroups;
    keys.forEach(function (k) { res.push([path, k, String(w.readConfig(k, ""))]); });
    if (depth < 3) groups.forEach(function (g) { readAll(w, path.concat([g]), depth + 1, res); });
    return res;
}
// Platz des Widgets: aus der gespeicherten Anordnung des Desktops ("Applet-27:256,160,432,562,0;"). Liegt der Desktop
// gerade nicht auf einem Bildschirm (andere Aktivitaet), meldet w.geometry verschobene Werte (Test 29.11.2026: x um
// die Bildschirmbreite nach links).
function savedGeo(d, w) {
    d.currentConfigGroup = [];
    var keys = ["ItemGeometriesHorizontal"].concat(d.configKeys.filter(function (k) { return k.indexOf("ItemGeometries-") === 0; }));
    for (var i = 0; i < keys.length; i++) {
        var m = new RegExp("Applet-" + w.id + ":(-?[0-9]+),(-?[0-9]+),([0-9]+),([0-9]+)").exec(String(d.readConfig(keys[i], "")));
        if (m) return { x: +m[1], y: +m[2], w: +m[3], h: +m[4] };
    }
    var g = w.geometry;
    return { x: g.x, y: g.y, w: g.width, h: g.height };
}'
place_widget() {   # $1 = JSON {x,y,w,h,sc,conf} oder leer (neu mit Standardwerten), $2 = Anzeige fuer ein neues Widget
    plasma_query "
var data = ${1:-null}, id = '$PLUGIN_ID', d = desktopForScreen(0);
if (!d) { print('PLATZ=kein-desktop#PLATZ#'); } else {
    // neu: manualOrder an, sonst sortiert das Widget die vorhandene Liste beim Start einmal nach Datum um
    // (gedacht fuer den Umstieg auf 1.3.0, hier wuerde es die eigene Reihenfolge zerstoeren - Test 29.11.2026)
    var g = screenGeometry(0), m = data || { x: g.width - 520, y: 60, w: 480, h: 560, sc: '$SHORTCUT',
        conf: [[['General'], 'mode', '${2:-both}'], [['General'], 'manualOrder', 'true']] };
    var w = Math.min(m.w, g.width), h = Math.min(m.h, g.height);
    var x = Math.max(0, Math.min(m.x, g.width - w)), y = Math.max(0, Math.min(m.y, g.height - h));
    var n = d.addWidget(id, x, y, w, h);
    if (!n) { print('PLATZ=fehler#PLATZ#'); } else {
        m.conf.forEach(function (c) { n.currentConfigGroup = c[0]; n.writeConfig(c[1], c[2]); });
        n.currentConfigGroup = ['General'];
        if (m.sc) n.globalShortcut = m.sc;
        n.reloadConfig();
        print('PLATZ=ok#PLATZ#');
    }
}"
}
ensure_widget() {
    RESULT=fehler
    # ein abgebrochener Umzug von vorhin? Dann zuerst den nachholen
    if [ -f "$MOVE_FILE" ]; then
        out="$(plasma_query "var n = 0; desktops().forEach(function (d) { n += d.widgets('$PLUGIN_ID').length; }); panels().forEach(function (p) { n += p.widgets('$PLUGIN_ID').length; }); print('ANZAHL=' + n + '#ANZAHL#');")"
        if [ "$(pick ANZAHL "$out")" = 0 ]; then
            case "$(pick PLATZ "$(place_widget "$(cat "$MOVE_FILE")")")" in
                ok) rm -f "$MOVE_FILE"; log "abgebrochenen Umzug nachgeholt"; RESULT=geholt; return 0 ;;
                kein-desktop) RESULT=kein-desktop; log "Plasma zeigt keinen Desktop an"; return 1 ;;
                *) log "Umzug nachholen fehlgeschlagen"; return 1 ;;
            esac
        fi
        [ -n "$(pick ANZAHL "$out")" ] && rm -f "$MOVE_FILE"
    fi
    out="$(plasma_query "
var id = '$PLUGIN_ID', shown = false, other = null, otherDesk = null, here = [];
$JS_READ_ALL
for (var i = 0; i < screenCount; i++) { var d = desktopForScreen(i); if (d) here.push(d); }
panels().forEach(function (p) { if (p.widgets(id).length) shown = true; });
here.forEach(function (d) { if (d.widgets(id).length) shown = true; });
if (!shown) desktops().forEach(function (d) { d.widgets(id).forEach(function (w) { if (!other) { other = w; otherDesk = d; } }); });
var state = !here.length ? 'kein-desktop' : shown ? 'da' : other ? 'woanders' : 'fehlt';
print('STAND=' + state + '#STAND#');
if (state === 'woanders') {
    var g = savedGeo(otherDesk, other);
    print('DATEN=' + JSON.stringify({ x: g.x, y: g.y, w: g.w, h: g.h, sc: String(other.globalShortcut || ''), conf: readAll(other, [], 0, []) }) + '#DATEN#');
}")"
    case "$(pick STAND "$out")" in
        da) RESULT=da; return 0 ;;
        kein-desktop) RESULT=kein-desktop; log "Plasma zeigt keinen Desktop an"; return 1 ;;
        woanders)
            json="$(pick DATEN "$out")"
            [ -n "$json" ] || { log "Widget nicht auslesbar"; return 1; }
            mkdir -p "$CONF_DIR"; printf '%s\n' "$json" > "$MOVE_FILE"
            # 1. altes Widget entfernen (Kuerzel vorher freigeben, sonst bekommt das neue es nicht)
            plasma_query "desktops().forEach(function (d) { d.widgets('$PLUGIN_ID').forEach(function (w) { w.globalShortcut = ''; w.remove(); }); });" >/dev/null
            sleep 3
            # 2. hier neu anlegen, mit allem, was das alte hatte
            case "$(pick PLATZ "$(place_widget "$json")")" in
                ok) rm -f "$MOVE_FILE"; RESULT=geholt; log "Widget auf diesen Desktop geholt"; return 0 ;;
                kein-desktop) RESULT=kein-desktop; log "Plasma zeigt keinen Desktop an - Umzug folgt beim naechsten Start"; return 1 ;;
                *) log "Widget konnte nicht angelegt werden - naechstes Mal aus $MOVE_FILE"; return 1 ;;
            esac ;;
        fehlt)
            mode="$(sed -n 's/^MODE=//p' "$CONF" 2>/dev/null | head -n1)"
            case "$mode" in sidebar|desktop|both) ;; panel) mode=sidebar ;; *) mode=both ;; esac
            case "$(pick PLATZ "$(place_widget "" "$mode")")" in
                ok) RESULT=neu; log "Widget fehlte - neu angelegt"; return 0 ;;
                kein-desktop) RESULT=kein-desktop; log "Plasma zeigt keinen Desktop an"; return 1 ;;
                *) log "Widget konnte nicht angelegt werden"; return 1 ;;
            esac ;;
    esac
    log "Plasma nicht erreichbar"
    return 1
}

report() {   # $1 = Ueberschrift, wenn alles geklappt hat
    case "$RESULT" in
        geholt) note "$1" "Die Liste lag auf einem anderen Desktop und ist jetzt hier." ;;
        neu) note "$1" "Die Liste fehlte auf dem Desktop und ist wieder da." ;;
        da) note "$1" "" ;;
        kein-desktop) note "$APP: kein Desktop" "Plasma zeigt gerade keinen Desktop an. Bitte im Startmenü „Task Board neu starten“ wählen oder dich ab- und wieder anmelden." ;;
        *) note "$APP ließ sich nicht starten" "Bitte im Startmenü „Task Board neu starten“ wählen oder dich ab- und wieder anmelden." ;;
    esac
}

case "$ACTION" in
    show)
        # genau einem Widget Bescheid geben; ist Task Board beendet, startet das Kuerzel es wieder
        [ -e "$STOP_FLAG" ] && exec sh "$0" start
        plasma_query "var w = null; panels().concat(desktops()).forEach(function (c) { c.widgets('$PLUGIN_ID').forEach(function (x) { w = w || x; }); });
if (w) { w.currentConfigGroup = ['General']; w.writeConfig('showTick', '$(date +%s%N)'); w.reloadConfig(); }" >/dev/null
        ;;
    stop)
        : > "$STOP_FLAG"
        log "angehalten bis zum naechsten Anmelden"
        note "$APP ist beendet" "Bis zum nächsten Anmelden – oder bis du im Startmenü „Task Board starten“ wählst."
        ;;
    start)
        was_stopped=0; [ -e "$STOP_FLAG" ] && was_stopped=1
        rm -f "$STOP_FLAG"
        activities_up
        if plasma_running; then wait_plasma 0; else start_plasma; wait_plasma 3; fi \
            || { RESULT=fehler; log "Plasma antwortet nicht"; report ""; exit 1; }
        ensure_widget
        log "fertig ($RESULT, vorher angehalten: $was_stopped)"
        if [ "$RESULT" = da ] && [ "$was_stopped" = 0 ]; then report "$APP läuft"; else report "$APP läuft wieder"; fi
        ;;
    restart)
        rm -f "$STOP_FLAG"
        activities_up
        log "Plasma wird neu gestartet"
        if plasma_running; then reload_plasma; else start_plasma; fi
        sleep 2
        wait_plasma 3 || { RESULT=fehler; log "Plasma antwortet nach dem Neustart nicht"; report ""; exit 1; }
        ensure_widget
        log "fertig ($RESULT)"
        report "$APP wurde neu gestartet"
        ;;
esac
exit 0

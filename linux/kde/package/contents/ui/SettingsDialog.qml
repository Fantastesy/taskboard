// Einstellungen (Zahnrad) - gleiche Aufteilung und Auswahl wie das Windows-Einstellungen-Fenster
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Dialogs
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import "../code/palette.js" as P

// normales randloses Fenster (kein Plasma-Dialog): nur so laesst KDE es an der Titelzeile verschieben
Window {
    // Test (main.qml "tagedit=Name"): "+ Neuer Tag" oeffnen und Text eintragen, "tagedit=" schliesst
    function testTagEdit(t) { if (t === "") { tagAdd.editing = false; return; } if (t === "!") { tagField.accepted(); return; } tagField.text = t; tagAdd.editing = true; tagField.forceActiveFocus(); }
    id: dlg
    property var app
    readonly property var cfg: Plasmoid.configuration

    function chooseFile() { fileDialog.open(); }
    title: "Task Board – Einstellungen"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool
    color: "transparent"
    width: body.width
    height: body.height

    // ---------- Tastenkuerzel aufnehmen ----------
    property bool recording: false
    property string recPreview: ""
    function niceKey(k) {
        if (!k) return "keins";
        return k.replace(/Ctrl/g, "Strg").replace(/Space/g, "Leertaste");
    }
    function startRecording() {
        recording = true;
        recPreview = "";
        requestActivate();
        body.forceActiveFocus();
    }
    function keyName(k) {
        if (k >= Qt.Key_A && k <= Qt.Key_Z) return String.fromCharCode(k);
        if (k >= Qt.Key_0 && k <= Qt.Key_9) return String.fromCharCode(k);
        if (k >= Qt.Key_F1 && k <= Qt.Key_F35) return "F" + (k - Qt.Key_F1 + 1);
        if (k === Qt.Key_Space) return "Space";
        return "";
    }
    function recordKey(e) {
        if (!recording) return false;
        if (e.key === Qt.Key_Escape) { recording = false; return true; }
        var mods = [];
        if (e.modifiers & Qt.ControlModifier) mods.push("Ctrl");
        if (e.modifiers & Qt.AltModifier) mods.push("Alt");
        if (e.modifiers & Qt.ShiftModifier) mods.push("Shift");
        if (e.modifiers & Qt.MetaModifier) mods.push("Meta");
        var name = keyName(e.key);
        if (!name) { recPreview = mods.length ? niceKey(mods.join("+")) + "+ …" : ""; return true; }
        var strong = (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) || name.charAt(0) === "F" && name.length > 1;
        if (!strong) { recPreview = "Mit Strg/Alt/Meta"; return true; }
        mods.push(name);
        app.setHotkey(mods.join("+"));
        recording = false;
        return true;
    }
    onVisibleChanged: if (!visible) recording = false

    function open() {
        visible = true;
        raise();
        requestActivate();
    }

    // Ueberschrift + Knoepfe einer Einstellung
    component Setting: ColumnLayout {
        id: s
        property string caption: ""
        property var options: []          // [[Beschriftung, Wert], ...]
        property var current
        property bool dots: false         // Akzentfarben als Farbpunkte
        signal picked(var value)
        spacing: Kirigami.Units.smallSpacing
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.smallSpacing * 3
        PC3.Label {
            text: s.caption
            color: P.accent(dlg.cfg.accent)
            font.weight: Font.DemiBold
        }
        Flow {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing * 1.5
            Repeater {
                model: s.options
                delegate: Chip {
                    readonly property bool isSel: String(modelData[1]) === String(s.current)
                    text: s.dots ? "●" : modelData[0]
                    textColor: s.dots ? P.check(modelData[1]) : (isSel ? P.text : P.note)
                    selected: isSel && !s.dots
                    // Farbpunkte: ausgewaehlter bekommt einen hellen Ring
                    border.color: s.dots && isSel ? "#E6FFFFFF" : (selected ? P.check(dlg.cfg.accent) : P.chipStroke)
                    border.width: s.dots && isSel ? 2 : 1
                    fontScale: s.dots ? 1.3 : 1.0
                    onClicked: s.picked(modelData[1])
                }
            }
        }
    }
    component Group: PC3.Label {
        Layout.topMargin: Kirigami.Units.smallSpacing * 2
        color: P.done
        font.pixelSize: Kirigami.Theme.smallFont.pixelSize
        font.weight: Font.DemiBold
        font.letterSpacing: 1.5
    }
    component Small: PC3.Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        color: P.done
        font: Kirigami.Theme.smallFont
    }
    // Schieberegler "Seitenleiste öffnen": 0 bis 1,5 s in Schritten von 0,1 s, gezeichnet wie unter Windows
    // (Linie, Anteil in der Akzentfarbe, runder Knopf, Wert daneben). Ziehen, klicken oder Mausrad;
    // gespeichert wird beim Loslassen bzw. bei jeder Mausrad-Raste.
    component DelaySlider: ColumnLayout {
        id: ds
        property string caption: ""
        property int value: 0
        property int maxMs: 1500
        property int stepMs: 100
        property int shown: value
        onValueChanged: shown = value
        signal picked(int value)
        spacing: Kirigami.Units.smallSpacing
        Layout.fillWidth: true
        Layout.topMargin: Kirigami.Units.smallSpacing * 3
        PC3.Label {
            text: ds.caption
            color: P.accent(dlg.cfg.accent)
            font.weight: Font.DemiBold
        }
        RowLayout {
            spacing: Kirigami.Units.largeSpacing
            Item {
                id: track
                implicitWidth: Kirigami.Units.gridUnit * 16
                implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.65)
                readonly property real x0: Kirigami.Units.gridUnit * 0.5
                readonly property real len: width - 2 * x0
                readonly property real frac: ds.shown / ds.maxMs
                function at(px) { return Math.max(0, Math.min(ds.maxMs, Math.round((px - x0) / len * ds.maxMs / ds.stepMs) * ds.stepMs)); }
                Rectangle { x: track.x0; anchors.verticalCenter: parent.verticalCenter; width: track.len; height: 4; radius: 2; color: P.chipStroke }
                Rectangle { x: track.x0; anchors.verticalCenter: parent.verticalCenter; width: Math.max(4, track.len * track.frac); height: 4; radius: 2; color: P.check(dlg.cfg.accent) }
                Rectangle {
                    width: Kirigami.Units.gridUnit; height: width; radius: width / 2
                    x: track.x0 + track.len * track.frac - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: P.text
                    border.color: P.check(dlg.cfg.accent); border.width: 2
                }
                MouseArea {
                    anchors.fill: parent
                    onPressed: m => ds.shown = track.at(m.x)
                    onPositionChanged: m => { if (pressed) ds.shown = track.at(m.x); }
                    onReleased: ds.picked(ds.shown)
                }
                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: function (ev) {
                        var d = ev.angleDelta.y !== 0 ? ev.angleDelta.y : ev.pixelDelta.y;
                        if (d === 0) return;
                        ds.shown = Math.max(0, Math.min(ds.maxMs, ds.shown + (d > 0 ? ds.stepMs : -ds.stepMs)));
                        ds.picked(ds.shown);
                    }
                }
            }
            PC3.Label {
                text: ds.shown <= 0 ? "Sofort" : (ds.shown / 1000).toFixed(1).replace(".", ",") + " s"
                color: P.note
                font.weight: Font.DemiBold
            }
        }
    }


    Rectangle {
        id: body
        width: Kirigami.Units.gridUnit * 46
        // auf kleinen Bildschirmen scrollbar statt abgeschnitten
        height: Math.min(content.implicitHeight + Kirigami.Units.largeSpacing * 3, Screen.desktopAvailableHeight - Kirigami.Units.gridUnit * 3)
        color: P.formBg
        radius: Kirigami.Units.gridUnit * 0.75
        Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
        Kirigami.Theme.inherit: false
        focus: true
        Keys.onPressed: e => { if (dlg.recordKey(e)) e.accepted = true; else if (e.key === Qt.Key_Escape) dlg.visible = false; }

        FileDialog {
            id: fileDialog
            title: "Todo-Datei wählen (vorhandene auswählen oder neuen Namen eingeben)"
            fileMode: FileDialog.SaveFile
            options: FileDialog.DontConfirmOverwrite
            nameFilters: ["Markdown (*.md)"]
            defaultSuffix: "md"
            onAccepted: dlg.app.chooseTodo(decodeURIComponent(selectedFile.toString().replace(/^file:\/\//, "")))
        }

        Flickable {
            id: flick
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing * 1.5
            contentHeight: content.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            PC3.ScrollBar.vertical: PC3.ScrollBar { id: sb; policy: flick.contentHeight > flick.height ? PC3.ScrollBar.AlwaysOn : PC3.ScrollBar.AlwaysOff }
        ColumnLayout {
            id: content
            width: flick.width - (sb.policy === PC3.ScrollBar.AlwaysOn ? sb.width + Kirigami.Units.smallSpacing * 2 : 0)
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                // an der Titelzeile ziehen = Fenster verschieben (KDE uebernimmt das Ziehen)
                PC3.Label {
                    text: "Einstellungen"
                    color: P.text
                    font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 1.3
                    font.weight: Font.DemiBold
                }
                // Titelzeile ziehen = Fenster verschieben
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    MouseArea {
                        anchors.fill: parent
                        anchors.leftMargin: -Kirigami.Units.gridUnit * 10   // auch ueber dem Titel
                        preventStealing: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.SizeAllCursor
                        onPressed: dlg.startSystemMove()
                    }
                }
                Chip { iconButton: true; iconName: "window-close"; textColor: P.done; onClicked: dlg.visible = false }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.gridUnit * 2
                // ----- linke Spalte: Aussehen -----
                ColumnLayout {
                    Layout.preferredWidth: 1
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 0
                    Group { text: "AUSSEHEN" }
                    Setting {
                        caption: "Anzeige"
                        options: [["Seitenleiste", "sidebar"], ["Desktop", "desktop"], ["Beides", "both"]]
                        current: dlg.cfg.mode
                        onPicked: v => dlg.cfg.mode = v
                    }
                    Small { text: "Seitenleiste: gleitet am Bildschirmrand herein. Desktop: liegt auf dem Hintergrund. Beides: liegt auf dem Desktop und gleitet am Rand als Seitenleiste herein." }
                    Setting {
                        caption: "Seite"
                        options: [["Links", "left"], ["Rechts", "right"]]
                        current: dlg.cfg.side
                        onPicked: v => dlg.cfg.side = v
                    }
                    Setting {
                        caption: "Breite"
                        options: [["Breit", 560], ["Normal", 460], ["Schmal", 380]]
                        current: dlg.cfg.listWidth
                        onPicked: v => dlg.cfg.listWidth = v
                    }
                    Setting {
                        caption: "Schriftgröße"
                        options: [["Groß", 1.15], ["Normal", 1], ["Klein", 0.9]]
                        current: dlg.cfg.fontScale
                        onPicked: v => dlg.cfg.fontScale = v
                    }
                    Setting {
                        caption: "Hintergrund"
                        options: [["Deckend", 250], ["Normal", 170], ["Leicht", 100], ["Durchsichtig", 1]]
                        current: dlg.cfg.opacity
                        onPicked: v => dlg.cfg.opacity = v
                    }
                    Setting {
                        caption: "Stil"
                        options: [["Schlicht", "plain"], ["Glas", "glass"]]
                        current: dlg.cfg.style
                        onPicked: v => dlg.cfg.style = v
                    }
                    Setting {
                        caption: "Akzentfarbe"
                        dots: true
                        options: P.ACCENT_NAMES.map(function (n) { return [n, n]; })
                        current: dlg.cfg.accent
                        onPicked: v => dlg.cfg.accent = v
                    }
                    // ----- Tags: anlegen, Farbe wechseln (Klick auf den Tag), loeschen (×) -----
                    Setting { caption: "Filter"; options: [] }
                    Flow {
                        Layout.fillWidth: true
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        spacing: Kirigami.Units.smallSpacing * 1.5
                        Repeater {
                            model: dlg.app.tagList
                            delegate: Row {
                                spacing: 2
                                Chip {
                                    text: modelData.name
                                    bold: true
                                    textColor: P.tagText(modelData.color)
                                    fill: hovered ? P.chipHover : P.tagFill(modelData.color)
                                    border.color: P.tagDot(modelData.color)
                                    onClicked: dlg.app.cycleTagColor(modelData.name)
                                }
                                // steckt der Filter noch in Eintraegen, einmal nachfragen
                                Chip {
                                    property bool ask: false
                                    iconName: ask ? "" : "window-close"
                                    text: ask ? "Löschen?" : ""
                                    textColor: ask ? P.danger : P.done
                                    onClicked: if (!ask && dlg.app.isUsed(modelData.name)) ask = true; else dlg.app.removeTag(modelData.name)
                                }
                            }
                        }
                        // "+ Neuer Tag" wird beim Klick selbst zum Eingabefeld (wie unter Windows):
                        // Enter = anlegen, Esc oder Wegklicken = abbrechen
                        Item {
                            id: tagAdd
                            property bool editing: false
                            visible: dlg.app.tagList.length < dlg.app.maxFilters
                            width: Math.max(addChip.implicitWidth, Kirigami.Units.gridUnit * 9)
                            height: addChip.implicitHeight
                            Chip {
                                id: addChip
                                anchors.fill: parent
                                visible: !tagAdd.editing
                                text: "+ Neuer Filter"
                                bold: true
                                textColor: P.accent(dlg.cfg.accent)
                                onClicked: { tagField.text = ""; tagAdd.editing = true; tagField.forceActiveFocus(); }
                            }
                            PC3.TextField {
                                id: tagField
                                anchors.fill: parent
                                visible: tagAdd.editing
                                leftPadding: Kirigami.Units.largeSpacing
                                rightPadding: Kirigami.Units.largeSpacing
                                topPadding: 0
                                bottomPadding: 0
                                verticalAlignment: TextInput.AlignVCenter
                                color: P.text
                                background: Rectangle { radius: Kirigami.Units.gridUnit * 0.45; color: "#FF1E2027"; border.width: 1; border.color: P.check(dlg.cfg.accent) }
                                onAccepted: { dlg.app.addTag(text); tagAdd.editing = false; }
                                Keys.onEscapePressed: tagAdd.editing = false
                                // Rausklicken: Tag trotzdem anlegen (leer = nichts)
                                onActiveFocusChanged: if (!activeFocus && tagAdd.editing) { if (text.trim() !== "") dlg.app.addTag(text); tagAdd.editing = false; }
                            }
                        }
                    }
                    Small { text: "Klick auf einen Filter wechselt seine Farbe. Zuweisen: in der Liste auf das „+“ neben dem Eintrag klicken. Löschen entfernt nur den Filter, die Einträge bleiben." }
                }
                // ----- rechte Spalte: Verhalten -----
                ColumnLayout {
                    Layout.preferredWidth: 1
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 0
                    Group { text: "VERHALTEN" }
                    Setting {
                        caption: "Tempo der Seitenleiste"
                        options: [["Schnell", "fast"], ["Normal", "normal"], ["Gemütlich", "slow"]]
                        current: dlg.cfg.speed
                        onPicked: v => dlg.cfg.speed = v
                    }
                    DelaySlider {
                        caption: "Seitenleiste öffnen"
                        value: dlg.cfg.openDelay
                        onPicked: v => dlg.cfg.openDelay = v
                    }
                    Small { text: "So lange muss die Maus am Rand bleiben, bevor die Liste kommt – kurz vorbeistreifen öffnet nichts. Ziehen, klicken oder Mausrad." }
                    Setting {
                        caption: "Beim Anmelden/Aufwachen einblenden"
                        options: [["20 s", 20], ["10 s", 10], ["5 s", 5], ["Aus", 0]]
                        current: dlg.cfg.revealPerItem
                        onPicked: v => dlg.cfg.revealPerItem = v
                    }
                    Small { text: "Sekunden pro offenem Eintrag (höchstens 2 Minuten)." }
                    Setting {
                        caption: "Erinnerungen"
                        options: [["15 Min vorher", 15], ["5 Min vorher", 5], ["Pünktlich", 0], ["Aus", "aus"]]
                        current: dlg.cfg.remindOn ? dlg.cfg.remindLead : "aus"
                        onPicked: v => { if (v === "aus") dlg.cfg.remindOn = false; else { dlg.cfg.remindOn = true; dlg.cfg.remindLead = v; } }
                    }
                    // Tastenkuerzel: aktuelles anzeigen, Klick darauf nimmt die naechste Tastenkombination auf
                    Setting { caption: "Tastenkürzel für neuen Eintrag"; options: [] }
                    RowLayout {
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        spacing: Kirigami.Units.smallSpacing * 1.5
                        Chip {
                            selected: true
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 7.5
                            text: dlg.recording ? (dlg.recPreview || "Tasten drücken …") : dlg.niceKey(dlg.app.hotkey)
                            onClicked: dlg.startRecording()
                        }
                        Chip { text: "Zurücksetzen"; onClicked: { dlg.recording = false; dlg.app.setHotkey("Meta+Shift+T"); } }
                    }
                    Small {
                        text: dlg.recording ? "Jetzt die neue Kombination drücken (mit Strg, Alt oder Meta) · Esc = abbrechen"
                                            : "Zum Ändern auf das Kürzel klicken und die neue Kombination drücken (Esc = abbrechen)."
                    }
                    // Speichern in: zwei Haekchen (mindestens eins an), Logik in main.qml storeClick()
                    Setting {
                        caption: "Speichern in"
                        options: []
                    }
                    RowLayout {
                        spacing: Kirigami.Units.smallSpacing * 1.5
                        Chip {
                            selected: dlg.app.obsidianOn
                            text: (dlg.app.obsidianOn ? "✓ " : "") + "Obsidian"
                            onClicked: dlg.app.storeClick("obsidian")
                        }
                        Chip {
                            selected: dlg.app.googleOn
                            text: (dlg.app.googleOn ? "✓ " : "") + "Google Tasks"
                            onClicked: dlg.app.storeClick("google")
                        }
                    }
                    Small {
                        text: dlg.app.obsidianOn ? dlg.app.todoFile
                            : dlg.app.googleOn ? "Nur bei Google gespeichert (mit einer Kopie auf diesem PC)."
                            : "Nur auf diesem PC gespeichert."
                        elide: Text.ElideMiddle
                        wrapMode: Text.NoWrap
                    }
                    Chip {
                        visible: dlg.app.obsidianOn
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        text: "Andere Datei wählen …"
                        onClicked: fileDialog.open()
                    }
                    Small {
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        text: dlg.app.googleHint !== "" ? dlg.app.googleHint
                            : dlg.app.googleStatus !== "" ? dlg.app.googleStatus : "Nicht mit Google verbunden."
                    }
                    RowLayout {
                        visible: dlg.app.googleConnected
                        Layout.topMargin: Kirigami.Units.smallSpacing
                        spacing: Kirigami.Units.smallSpacing * 1.5
                        Chip {
                            text: "Liste wählen …"
                            onClicked: dlg.app.googleRun("pick-list", "Einen Moment – Listen werden geladen …")
                        }
                        Chip {
                            text: "Verbindung trennen"
                            onClicked: dlg.app.googleRun("disconnect", "Verbindung wird getrennt …")
                        }
                    }
                    Setting {
                        caption: "Automatische Updates"
                        options: [["An", true], ["Aus", false]]
                        current: dlg.cfg.autoUpdate
                        onPicked: v => dlg.cfg.autoUpdate = v
                    }
                    // von Hand nach Updates suchen; gibt es eins, erscheint der Knopf "Jetzt aktualisieren"
                    RowLayout {
                        Layout.topMargin: Kirigami.Units.smallSpacing * 2
                        spacing: Kirigami.Units.smallSpacing * 1.5
                        Chip {
                            text: dlg.app.updateState === "checking" ? "Suche …" : "Nach Updates suchen"
                            onClicked: if (dlg.app.updateState !== "checking" && dlg.app.updateState !== "installing") dlg.app.checkForUpdates()
                        }
                        Chip {
                            visible: dlg.app.updateState === "available"
                            selected: true
                            text: "Jetzt aktualisieren"
                            onClicked: dlg.app.installUpdate()
                        }
                    }
                    Small {
                        visible: text !== ""
                        text: dlg.app.updateState === "current" ? "Du hast die neueste Version (" + dlg.app.version + ")."
                            : dlg.app.updateState === "available" ? "Version " + dlg.app.updateVersion + " ist da."
                            : dlg.app.updateState === "installing" ? "Wird installiert – die Liste lädt gleich neu …"
                            : dlg.app.updateState === "error" ? "Keine Verbindung zu GitHub – bitte später nochmal."
                            : ""
                    }
                }
            }

            // ----- Kurzhilfe ueber die ganze Breite -----
            PC3.Label {
                Layout.topMargin: Kirigami.Units.gridUnit * 1.5
                text: "So funktioniert's"
                color: P.accent(dlg.cfg.accent)
                font.weight: Font.DemiBold
            }
            Repeater {
                model: [
                    ["Klick", "Eintrag abhaken (nochmal klicken = rückgängig)"],
                    ["Rechtsklick", "Eintrag bearbeiten oder löschen"],
                    ["Ziehen", "Eintrag mit der Maus an eine andere Stelle schieben (neue Einträge mit Datum kommen von selbst nach oben)"],
                    ["Schnell-Eingabe", "unten eintippen, Enter speichert. Versteht zum Beispiel „Zahnarzt morgen 15 Uhr #privat“, „Müll jeden Dienstag“ oder „Abgabe in 2 Wochen“. Text in Anführungszeichen bleibt, wie er ist"],
                    ["Mehr", "öffnet das Formular mit allen Möglichkeiten, überall auch mit dem Tastenkürzel (siehe oben)"],
                    ["Liste zeigen", "Meta+Shift+L holt die Liste nach vorn, nochmal drücken schiebt sie weg (ändern: Systemeinstellungen, Kurzbefehle, „Task Board zeigen“)"],
                    ["Rückgängig", "steht nach jeder Änderung 12 Sekunden unter der Liste"],
                    ["Filter", "oben anklicken zeigt nur diese Einträge, nochmal klicken zeigt wieder alle. „+ Filter“ legt einen neuen an. Neue Einträge landen im gewählten Filter"],
                    ["▾ 1/4", "Unteraufgaben ein- und ausklappen"],
                    ["Titel „Todo“", dlg.app.obsidianOn ? "Liste in Obsidian öffnen" : "Google Tasks öffnen"],
                    ["Seitenleiste", "Maus an den Bildschirmrand – die Liste gleitet herein. Das ✕ oder ein Wechsel in ein anderes Fenster schiebt sie sofort wieder weg"],
                    ["Mausrad", "durch die Liste blättern, wenn nicht alle Einträge auf den Bildschirm passen"],
                    ["Anmelden, Aufwachen, Entsperren", "die Liste kommt kurz von selbst"],
                    ["Farben", "orange = heute fällig, rot = überfällig"],
                    ["Verschieben auf dem Desktop", "an der Kopfzeile (bei „Todo“) ziehen"],
                    ["Entfernen", "Rechtsklick auf die Liste oder im Startmenü „Task Board entfernen“"]
                ]
                delegate: PC3.Label {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    wrapMode: Text.WordWrap
                    textFormat: Text.StyledText
                    font: Kirigami.Theme.smallFont
                    color: P.note
                    text: "<font color='#FFFFFF'>" + modelData[0] + ":</font> " + modelData[1]
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.largeSpacing
                PC3.Label {
                    text: "Archiv öffnen ↗"
                    color: P.accent(dlg.cfg.accent)
                    font.weight: Font.DemiBold
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: dlg.app.openInObsidian(dlg.app.archiveFile) }
                }
                Item { Layout.fillWidth: true }
                PC3.Label { text: "Task Board " + dlg.app.version; color: P.done; font: Kirigami.Theme.smallFont }
            }
        }
        }
    }
}

// Liste der Punkte im Windows-Look: dunkel, halbdurchsichtig, abgerundet
import QtQuick
import QtQuick.Effects
import org.kde.plasma.plasmoid
import QtQuick.Layouts
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import "../code/palette.js" as P
import "../code/todo.js" as Core

Rectangle {
    id: view
    property var app
    // im Panel der Seitenleiste (SidePanel.qml): Maus rein/raus steuert das Hinausgleiten
    property bool inPanel: false
    // so hoch darf die Liste hoechstens werden (Bildschirmhoehe); passen nicht alle Eintraege hinein,
    // blaettert man mit dem Mausrad (wie unter Windows)
    property real maxHeight: 1e6
    function scrollTop() { flick.contentY = 0; }
    // unter der Schnell-Eingabe angeklickt
    property string pickDate: ""
    property var pickTags: []
    function clearQuick() { quick.text = ""; pickDate = ""; pickTags = []; }
    function flipTag(n) { pickTags = pickTags.indexOf(n) >= 0 ? pickTags.filter(function (t) { return t !== n; }) : pickTags.concat([n]); }
    function testPick(t) { var a = t.split("|"); quick.text = a[0]; pickDate = Core.iso(Core.addDays(Core.today(), 1)); flipTag(a[1]); if (a[2]) { app.quickAdd(quick.text, pickDate, pickTags); clearQuick(); } }   // nur fuer Tests
    function focusQuick() { quick.forceActiveFocus(); }
    function testType(t) { quick.text = t; }     // nur fuer Tests
    function testBar() { return "undo:" + undoChip.visible + " archivieren:" + cleanLabel.visible; }

    // Plasmas Halter des Widgets auf dem Desktop (ItemContainer)
    function deskContainer() {
        for (var p = view.parent; p; p = p.parent)
            if (p.editModeCondition !== undefined && p.editMode !== undefined) return p;
        return null;
    }
    property var box: null
    property int savedCondition: -1
    function setDirectMove(on) {
        if (!box) box = deskContainer();
        if (!box) return;
        if (on) {
            if (savedCondition < 0) savedCondition = box.editModeCondition;
            box.editModeCondition = 3;          // ItemContainer.AfterPress
        } else if (!box.dragActive && savedCondition >= 0) {
            box.editModeCondition = savedCondition;
            savedCondition = -1;
        }
    }
    // Plasmas Halter so hoch machen wie die Liste (sonst ist der Rahmen beim Verschieben viel groesser)
    function fitBox() {
        if (inPanel || !visible) return;
        if (!box) box = deskContainer();
        if (!box || box.dragActive || !box.layout) return;
        var h = Math.ceil(implicitHeight);
        if (Math.abs(box.height - h) > 1) { box.height = h; box.layout.save(); }
    }
    onImplicitHeightChanged: fitTimer.restart()
    onVisibleChanged: fitTimer.restart()
    Component.onCompleted: fitTimer.restart()
    Timer { id: fitTimer; interval: 400; onTriggered: view.fitBox() }
    Connections {
        target: view.box
        // nach dem Ziehen: Bearbeitungsrahmen wieder weg, normales Verhalten zurueck
        function onDragActiveChanged() {
            if (view.box.dragActive) return;
            view.box.editMode = false;
            if (!headHover.hovered) view.setDirectMove(false);
            view.fitBox();
        }
    }

    color: P.bg(Plasmoid.configuration.opacity)
    radius: Kirigami.Units.gridUnit * 0.75
    // feine helle Umrandung, damit man den Kasten auch bei wenig/keinem Hintergrund sieht
    border.width: 1
    border.color: Plasmoid.configuration.opacity <= 100 ? "#5AFFFFFF" : "#28FFFFFF"
    // dunkle Farbgruppe, damit Eingabefelder und Texte von Plasma hell auf dunkel erscheinen
    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
    Kirigami.Theme.inherit: false

    // Glas (Einstellung "Stil"): Schimmer von oben und eine helle Kante, bei wenig Hintergrund etwas kraeftiger
    Rectangle {
        visible: Plasmoid.configuration.style === "glass"
        anchors.fill: parent
        anchors.margins: 1
        radius: parent.radius - 1
        readonly property bool strong: Plasmoid.configuration.opacity <= 100
        gradient: Gradient {
            GradientStop { position: 0; color: Plasmoid.configuration.opacity <= 100 ? "#40FFFFFF" : "#2CFFFFFF" }
            GradientStop { position: 0.35; color: "#10FFFFFF" }
            GradientStop { position: 1; color: "#04FFFFFF" }
        }
        Rectangle {
            x: parent.radius; width: parent.width - 2 * parent.radius; height: 1
            color: parent.strong ? "#A0FFFFFF" : "#70FFFFFF"
        }
    }

    // ---------- Punkte verschieben (Ziehen in TaskRow) ----------
    property int dragFrom: -1
    property int dragTo: -1
    function dragStart(i) { dragFrom = i; dragTo = i; app.editing = true; }   // waehrenddessen nicht neu aufbauen
    // Zielplatz = offener Punkt unter der Maus (oberhalb des ersten -> erster, unterhalb des letzten -> letzter)
    function dragMove(scenePos) {
        if (dragFrom < 0) return;
        var p = rowsList.mapFromItem(null, scenePos.x, scenePos.y);
        var target = -1;
        for (var i = 0; i < rowsRep.count; i++) {
            var it = rowsRep.itemAt(i);
            if (!it || app.rows[i].done) continue;
            if (target < 0 || p.y >= it.y) target = i;
        }
        if (target >= 0) dragTo = target;
    }
    function dragEnd() {
        var from = dragFrom, to = dragTo;
        dragFrom = -1; dragTo = -1;
        app.editing = false;
        if (from < 0 || to < 0 || from === to) return;
        var a = app.rows[from], b = app.rows[to];
        if (a && b) app.moveTask(a.line, a.orig, b.line, b.orig);
    }
    // Linie, wo der Punkt landet: nach unten gezogen unter dem Ziel, nach oben darueber
    Rectangle {
        z: 10
        visible: view.dragFrom >= 0 && view.dragTo >= 0 && view.dragTo !== view.dragFrom
        readonly property var target: visible ? rowsRep.itemAt(view.dragTo) : null
        x: col.x + rowsCol.x
        width: rowsCol.width
        height: 3
        radius: 1.5
        color: P.check(Plasmoid.configuration.accent)
        // Zeilen liegen im blaetterbaren Bereich (flick): dessen Lage und Verschiebung mitrechnen
        y: target ? col.y + rowsCol.y + flick.y - flick.contentY
            + (view.dragTo > view.dragFrom ? target.y + target.height : target.y) - 1 : 0
    }

    // ---------- Blaettern ----------
    // Hoehe von allem ausser den Zeilen (Kopf, "+ Neuer Eintrag", Hinweise); daraus der Platz fuer die Zeilen
    readonly property real indH: Math.round(Kirigami.Units.gridUnit * 1.3)
    readonly property real chromeH: head.implicitHeight + quickRow.implicitHeight + quickRow.Layout.topMargin
        + (filterRow.visible ? filterRow.implicitHeight + filterRow.Layout.topMargin + filterRow.Layout.bottomMargin : 0)
        + (quickPicks.visible ? quickPicks.implicitHeight + quickPicks.Layout.topMargin : 0)
        + (quickHint.visible ? quickHint.implicitHeight : 0)
        + (addRow.visible ? addRow.implicitHeight + addRow.Layout.topMargin : 0)
        + (moreLabel.visible ? moreLabel.implicitHeight + moreLabel.Layout.topMargin : 0)
        + (setupHint.visible ? setupHint.implicitHeight + col.spacing : 0)
        + col.spacing + Kirigami.Units.largeSpacing * 2 + 2
    readonly property bool overflow: rowsList.implicitHeight > maxHeight - chromeH
    // Platz fuer den unteren Hinweis; der obere bekommt seine Zeile nur, solange geblaettert ist (dann wird der
    // Zeilenbereich um genau so viel kleiner - die Liste behaelt ihre Hoehe, wie unter Windows)
    readonly property real rowsMax: Math.max(Kirigami.Units.gridUnit * 4, maxHeight - chromeH - (overflow ? indH : 0))
    // Anzahl Zeilen, die mindestens zur Haelfte oberhalb bzw. unterhalb des sichtbaren Bereichs liegen
    function hiddenRows(above, contentY, height, count) {
        var n = 0;
        for (var i = 0; i < count; i++) {
            var it = rowsRep.itemAt(i);
            if (!it) continue;
            var mid = it.y + it.height / 2;
            if (above ? mid < contentY : mid > contentY + height) n++;
        }
        return n;
    }
    function scrollBy(dy) {
        flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, flick.contentY + dy));
    }

    implicitWidth: Kirigami.Units.gridUnit * 24
    implicitHeight: col.implicitHeight + Kirigami.Units.largeSpacing * 2
    Layout.preferredWidth: implicitWidth
    Layout.minimumWidth: Kirigami.Units.gridUnit * 16
    Layout.preferredHeight: implicitHeight
    Layout.minimumHeight: implicitHeight

    // Klick auf eine freie Stelle der Liste: ein offenes Eingabefeld (Notiz, Unteraufgabe) verliert den
    // Fokus und uebernimmt den Text, wie beim Rausklicken. Der Klick selbst geht normal weiter.
    MouseArea {
        anchors.fill: parent
        z: -1
        onPressed: function(mouse) { view.forceActiveFocus(); mouse.accepted = false; }
    }

    // Durchsichtig: harter dunkler Schatten 1 px nach rechts unten wie unter Windows (Rainmeter
    // StringEffect=Shadow, FontEffectColor 0,0,0,210). Eine schwarze Kopie der Spalte liegt versetzt
    // darunter, die Schrift selbst bleibt scharf obendrauf.
    MultiEffect {
        visible: Plasmoid.configuration.opacity <= 1
        source: col
        x: col.x + 1
        y: col.y + 1
        width: col.width
        height: col.height
        colorization: 1.0
        colorizationColor: "black"
        brightness: -1.0
        opacity: 210 / 255
    }

    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.smallSpacing

        // ---------- Kopf ----------
        RowLayout {
            id: head
            Layout.fillWidth: true
            // Desktop: Liste an der Kopfzeile ziehen = verschieben (wie unter Windows, ohne Bearbeitungsmodus).
            // Plasma verschiebt Widgets selbst erst nach langem Druecken. Ueber der Kopfzeile stellen wir seinen
            // Halter (ItemContainer) auf "schon beim Druecken" um; danach wieder zurueck.
            HoverHandler {
                id: headHover
                enabled: !view.inPanel && !Plasmoid.immutable
                cursorShape: Qt.SizeAllCursor
                onHoveredChanged: view.setDirectMove(hovered)
            }
            PC3.Label {
                text: "Todo"
                color: P.text
                font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 1.45 * Plasmoid.configuration.fontScale
                font.bold: true
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: view.app.openInObsidian() }
                PC3.ToolTip { text: view.app.obsidianOn ? "In Obsidian öffnen" : "Google Tasks öffnen" }
            }
            // Zahnrad: Einstellungen (wie unter Windows)
            Chip {
                iconButton: true
                // Zahnrad als Schriftzeichen (Breeze hat kein verlaessliches Zahnrad-Symbol); FE0E = nicht als Emoji
                text: "\u2699\uFE0E"
                fontScale: 1.35
                bold: false
                textColor: P.done
                Layout.leftMargin: Kirigami.Units.smallSpacing
                onClicked: view.app.openSettings()
            }
            Item { Layout.fillWidth: true }
            // nach dem Einblenden auf dem Desktop: sofort wieder ausblenden (in der Seitenleiste macht das das X)
            Chip {
                visible: view.app.revealed && !view.inPanel
                text: "Ausblenden"
                onClicked: view.app.hideReveal()
            }
            PC3.Label {
                text: view.app.configMissing ? "nicht eingerichtet"
                    : view.app.fileMissing ? "Datei fehlt"
                    : view.app.model ? view.app.model.openCount + " offen" + (view.app.dueCount > 0 ? " · <font color='" + P.today.replace("#FF", "#") + "'>" + view.app.dueCount + " heute</font>" : "") : ""
                textFormat: Text.StyledText
                color: view.app.fileMissing || view.app.configMissing ? P.over : P.muted(Plasmoid.configuration.opacity <= 1)
                font.weight: Font.DemiBold
            }
            // Einklappen nur auf dem Desktop
            Chip {
                iconButton: true
                iconName: view.app.collapsed ? "arrow-down" : "arrow-up"
                visible: !view.inPanel
                textColor: P.done
                onClicked: view.app.collapsed = !view.app.collapsed
            }
            // in der Seitenleiste an derselben Stelle ein X: faehrt sie sofort hinaus (beendet auch das Einblenden)
            Chip {
                iconButton: true
                text: "✕"
                visible: view.inPanel
                textColor: P.done
                onClicked: view.app.hideReveal()
            }
        }

        PC3.Label {
            id: setupHint
            visible: view.app.configMissing && (!view.app.collapsed || view.inPanel)
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            color: P.note
            text: "Noch nicht eingerichtet – bitte das Task-Board-Setup ausführen."
        }

        // ---------- Punkte ----------
        ColumnLayout {
            id: rowsCol
            visible: (!view.app.collapsed || view.inPanel) && !view.app.configMissing
            Layout.fillWidth: true
            spacing: 0

            // Filter: Alle | Heute | Tags (nur wenn es etwas zu filtern gibt)
            Flow {
                id: filterRow
                visible: view.app.model !== null
                Layout.fillWidth: true
                Layout.topMargin: 2
                Layout.bottomMargin: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing
                Repeater {
                    model: view.app.filters
                    delegate: Chip {
                        text: modelData.label + "  " + modelData.count
                        fontScale: 0.85
                        implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.35)
                        selected: view.app.filter === modelData.key
                        textColor: selected ? P.text : modelData.key === "today" ? P.today
                            : modelData.key === "" ? P.note : P.tagText(view.app.tagColor(modelData.label))
                        // nochmal auf den gewaehlten Filter klicken = wieder alle
                        onClicked: { view.scrollTop(); view.app.filter = selected ? "" : modelData.key; }
                    }
                }
                // "+ Filter" wird beim Klick zum Eingabefeld: Enter oder Wegklicken legt an, Esc bricht ab
                Item {
                    id: filterAdd
                    property bool editing: false
                    visible: view.app.tagList.length < view.app.maxFilters
                    width: editing ? Kirigami.Units.gridUnit * 7 : filterChip.implicitWidth
                    height: filterChip.implicitHeight
                    function finish(save) {
                        if (!editing) return;
                        editing = false;
                        view.app.typing = false;
                        if (save) view.app.addTag(filterField.text);
                    }
                    Chip {
                        id: filterChip
                        visible: !filterAdd.editing
                        text: "+ Filter"
                        fontScale: 0.85
                        implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.35)
                        textColor: P.accent(Plasmoid.configuration.accent)
                        onClicked: { filterField.text = ""; filterAdd.editing = true; view.app.typing = true; filterField.forceActiveFocus(); }
                    }
                    PC3.TextField {
                        id: filterField
                        anchors.fill: parent
                        visible: filterAdd.editing
                        placeholderText: "Name"
                        placeholderTextColor: P.done
                        color: P.text
                        font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 0.85
                        leftPadding: Kirigami.Units.largeSpacing
                        topPadding: 0
                        bottomPadding: 0
                        verticalAlignment: TextInput.AlignVCenter
                        background: Rectangle { radius: Kirigami.Units.gridUnit * 0.45; color: P.btnFill; border.width: 1; border.color: P.check(Plasmoid.configuration.accent) }
                        onAccepted: filterAdd.finish(true)
                        Keys.onEscapePressed: filterAdd.finish(false)
                        onActiveFocusChanged: if (!activeFocus) filterAdd.finish(true)
                    }
                }
            }

            // Hinweis "weiter oben stehen noch Eintraege" (nur wenn geblaettert ist), Klick = eine Seite zurueck
            PC3.Label {
                id: upLabel
                readonly property int n: view.hiddenRows(true, flick.contentY, flick.height, rowsRep.count)
                visible: view.overflow && flick.contentY > 0
                Layout.fillWidth: true
                Layout.preferredHeight: view.indH
                Layout.leftMargin: Kirigami.Units.smallSpacing
                verticalAlignment: Text.AlignVCenter
                color: P.accent(Plasmoid.configuration.accent)
                font: Kirigami.Theme.smallFont
                text: "▴ " + Math.max(1, n) + " weitere"
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: view.scrollBy(-flick.height * 0.9) }
            }

            // die Zeilen: hoechstens so hoch wie Platz ist, der Rest per Mausrad
            Flickable {
                id: flick
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(rowsList.implicitHeight, view.rowsMax - (upLabel.visible ? view.indH : 0))
                contentWidth: width
                contentHeight: rowsList.implicitHeight
                clip: true
                // nicht mit der Maus ziehen (das ist zum Verschieben der Eintraege da), nur Mausrad
                interactive: false
                boundsBehavior: Flickable.StopAtBounds
                onContentHeightChanged: if (contentY > Math.max(0, contentHeight - height)) contentY = Math.max(0, contentHeight - height)

                ColumnLayout {
                    id: rowsList
                    width: flick.width
                    spacing: 0
                    Repeater {
                        id: rowsRep
                        model: view.app.rows
                        delegate: TaskRow {
                            Layout.fillWidth: true
                            app: view.app
                            row: modelData
                            list: view
                            rowIndex: index
                        }
                    }
                }
                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: function (ev) {
                        view.scrollBy(ev.pixelDelta.y !== 0 ? -ev.pixelDelta.y : -ev.angleDelta.y / 120 * Kirigami.Units.gridUnit * 3);
                    }
                }
            }

            // Hinweis "weiter unten stehen noch Eintraege", Klick = eine Seite weiter
            PC3.Label {
                visible: view.overflow
                Layout.fillWidth: true
                Layout.preferredHeight: view.indH
                Layout.leftMargin: Kirigami.Units.smallSpacing
                verticalAlignment: Text.AlignVCenter
                color: P.accent(Plasmoid.configuration.accent)
                font: Kirigami.Theme.smallFont
                readonly property int n: view.hiddenRows(false, flick.contentY, flick.height, rowsRep.count)
                text: n > 0 ? "▾ " + n + " weitere" : ""
                HoverHandler { cursorShape: parent.n > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor }
                TapHandler { onTapped: view.scrollBy(flick.height * 0.9) }
            }

            PC3.Label {
                id: moreLabel
                readonly property int hidden: view.app.hiddenByLimit
                visible: (view.app.model !== null && view.app.rows.length === 0) || hidden > 0
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.smallSpacing
                Layout.topMargin: Kirigami.Units.smallSpacing
                color: P.muted(Plasmoid.configuration.opacity <= 1)
                text: moreLabel.hidden > 0 ? "+ " + moreLabel.hidden + (view.app.obsidianOn ? " weitere in Obsidian" : " weitere bei Google") : view.app.filter !== "" ? "Noch nichts in diesem Filter – unten eintippen legt es hier an" : "Alles erledigt"
                wrapMode: Text.WordWrap
                HoverHandler { cursorShape: moreLabel.hidden > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor }
                TapHandler { onTapped: if (moreLabel.hidden > 0) view.app.openInObsidian() }
            }

            // Schnell-Eingabe: "Zahnarzt morgen 15 Uhr #privat", Enter speichert; "Mehr" oeffnet das Formular
            RowLayout {
                id: quickRow
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing
                PC3.TextField {
                    id: quick
                    Layout.fillWidth: true
                    color: P.text
                    placeholderTextColor: P.done
                    placeholderText: "+ Neuer Eintrag, z. B. Zahnarzt morgen 15 Uhr"
                    font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * Plasmoid.configuration.fontScale
                    topPadding: Kirigami.Units.smallSpacing * 1.5
                    bottomPadding: Kirigami.Units.smallSpacing * 1.5
                    leftPadding: Kirigami.Units.largeSpacing
                    background: Rectangle {
                        radius: Kirigami.Units.gridUnit * 0.45
                        color: P.btnFill
                        border.width: 1
                        border.color: quick.activeFocus ? P.check(Plasmoid.configuration.accent) : P.btnStroke
                    }
                    readonly property bool busy: activeFocus && text.trim() !== ""
                    onBusyChanged: view.app.typing = busy
                    onAccepted: if (text.trim() !== "") { view.app.quickAdd(text, view.pickDate, view.pickTags); view.clearQuick(); }
                    Keys.onEscapePressed: { view.clearQuick(); view.forceActiveFocus(); }
                }
                Chip {
                    iconButton: true
                    text: "Mehr"
                    textColor: P.accent(Plasmoid.configuration.accent)
                    onClicked: { view.app.quickMore(quick.text, view.pickDate, view.pickTags); view.clearQuick(); }
                }
            }
            // Termin und Filter zum Anklicken, sobald etwas im Feld steht
            Flow {
                id: quickPicks
                visible: quick.text.trim() !== ""
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.smallSpacing
                spacing: Kirigami.Units.smallSpacing
                Repeater {
                    model: [["Heute", 0], ["Morgen", 1]]
                    delegate: Chip {
                        readonly property string day: Core.iso(Core.addDays(Core.today(), modelData[1]))
                        text: modelData[0]
                        fontScale: 0.85
                        implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.35)
                        selected: view.pickDate === day
                        onClicked: view.pickDate = selected ? "" : day
                    }
                }
                Repeater {
                    model: view.app.tagList
                    delegate: Chip {
                        readonly property bool on: view.pickTags.indexOf(modelData.name) >= 0
                        text: (on ? "✓ " : "") + modelData.name
                        fontScale: 0.85
                        implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.35)
                        fill: on ? P.tagDot(modelData.color) : (hovered ? P.chipHover : P.chip)
                        textColor: on ? P.text : P.tagText(modelData.color)
                        onClicked: view.flipTag(modelData.name)
                    }
                }
            }
            PC3.Label {
                id: quickHint
                visible: text !== ""
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                elide: Text.ElideRight
                color: P.accent(Plasmoid.configuration.accent)
                font: Kirigami.Theme.smallFont
                text: quick.text.trim() === "" ? "" : Core.quickInfo(view.app.quickForm(quick.text, view.pickDate, view.pickTags))
            }

            // Rueckgaengig bzw. Fehlermeldung, rechts "Erledigte archivieren"
            RowLayout {
                id: addRow
                // nicht nach "visible" der Kinder fragen: das ist false, solange die Zeile selbst unsichtbar ist
                readonly property bool canUndo: view.app.undo !== null
                readonly property string info: view.app.notice !== "" ? view.app.notice : canUndo ? view.app.undo.label : ""
                readonly property bool canClean: info === "" && !!view.app.model && view.app.model.doneCount > 0
                visible: info !== "" || canClean
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.smallSpacing
                PC3.Label {
                    id: noticeLabel
                    visible: addRow.info !== ""
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font: Kirigami.Theme.smallFont
                    color: view.app.notice !== "" ? P.over : P.note
                    text: addRow.info
                }
                Chip {
                    id: undoChip
                    visible: addRow.canUndo
                    iconButton: true
                    text: "↶ Rückgängig"
                    textColor: P.accent(Plasmoid.configuration.accent)
                    onClicked: view.app.undoLast()
                }
                Item { visible: addRow.canClean; Layout.fillWidth: true }
                PC3.Label {
                    id: cleanLabel
                    visible: addRow.canClean
                    text: "Erledigte archivieren"
                    color: P.muted(Plasmoid.configuration.opacity <= 1)
                    font: Kirigami.Theme.smallFont
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: view.app.cleanup() }
                }
            }
        }
    }
}

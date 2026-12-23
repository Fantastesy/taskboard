// Ein Punkt der Liste: Kaestchen, Text, Termin, Unteraufgaben, aufklappbare Notizen (Windows-Look)
import QtQuick
import org.kde.plasma.plasmoid
import QtQuick.Layouts
import QtQuick.Dialogs
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import "../code/palette.js" as P

ColumnLayout {
    id: taskRow
    property var app
    // Hintergrund "Durchsichtig": hellere Termine, deckende Tag-Etiketten (palette.js)
    readonly property bool clear: Plasmoid.configuration.opacity <= 1
    property var row
    // Liste (TodoView) und Platz in ihr: zum Verschieben per Ziehen
    property var list: null
    property int rowIndex: -1
    opacity: list && list.dragFrom === rowIndex ? 0.45 : 1
    // laufende Eingabe direkt in der Liste: '' | 'note' | 'sub' | 'addnote' | 'addsub'
    property string editKind: ""
    property int editLine: -1
    property string editOrig: ""
    readonly property real fs: Plasmoid.configuration.fontScale

    spacing: 0

    function startEdit(kind, line, orig, text) {
        editKind = kind; editLine = line; editOrig = orig || "";
        editor.text = text || "";
        app.editing = true;
        editor.forceActiveFocus();
    }
    function finishEdit(save) {
        var kind = editKind, text = editor.text;
        editKind = "";
        app.editing = false;
        if (!save) return;
        if (kind === "addnote") app.addChild(row.line, row.orig, "note", text);
        else if (kind === "addsub") app.addChild(row.line, row.orig, "sub", text);
        else app.editChild(row.line, row.orig, editLine, editOrig, text);
    }

    // ---------- Kopfzeile: Kaestchen, Text, Termin direkt dahinter, Bueroklammer rechts (wie unter Windows) ----------
    Rectangle {
        id: headBg
        Layout.fillWidth: true
        implicitHeight: Math.max(Kirigami.Units.gridUnit * 2.1, head.implicitHeight + Kirigami.Units.smallSpacing * 2)
        radius: Kirigami.Units.gridUnit * 0.3
        color: rowHover.hovered ? P.hover : "transparent"
        HoverHandler { id: rowHover }
        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: taskRow.app.openForm(taskRow.row)
        }
        // offenen Punkt an eine andere Stelle ziehen (erst nach ein paar Pixeln Bewegung, Klicks bleiben Klicks)
        DragHandler {
            id: rowDrag
            target: null
            xAxis.enabled: false
            enabled: !taskRow.row.done && taskRow.list !== null
            cursorShape: Qt.ClosedHandCursor
            onActiveChanged: active ? taskRow.list.dragStart(taskRow.rowIndex) : taskRow.list.dragEnd()
            onCentroidChanged: if (active) taskRow.list.dragMove(centroid.scenePosition)
        }

        RowLayout {
            id: head
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.largeSpacing

            Check {
                Layout.alignment: Qt.AlignVCenter
                checked: taskRow.row.done
                onToggled: taskRow.app.toggle(taskRow.row.line, taskRow.row.orig)
            }
            PC3.Label {
                id: titleLabel
                // so breit wie noetig, damit der Termin direkt dahinter steht; lange Texte brechen um
                Layout.maximumWidth: head.width - checkW - dueRow.implicitWidth - tagRow.implicitWidth - progress.width - clip.implicitWidth - head.spacing * 7
                readonly property real checkW: Kirigami.Units.gridUnit
                text: taskRow.row.title
                wrapMode: Text.WordWrap
                font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 1.1 * taskRow.fs
                font.weight: Font.DemiBold
                font.strikeout: taskRow.row.done
                color: taskRow.row.done ? P.done : P.text
            }
            RowLayout {
                id: dueRow
                visible: taskRow.row.dueLabel !== ""
                spacing: 3
                Kirigami.Icon {
                    source: taskRow.row.repeat ? "view-refresh" : "view-calendar"
                    implicitWidth: Kirigami.Units.iconSizes.small
                    implicitHeight: Kirigami.Units.iconSizes.small
                    color: P.dueColor(taskRow.row.dueState, taskRow.clear)
                    isMask: true
                }
                PC3.Label {
                    text: taskRow.row.dueLabel
                    font.weight: Font.DemiBold
                    font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * taskRow.fs
                    color: P.dueColor(taskRow.row.dueState, taskRow.clear)
                }
            }
            // Tags als farbige Etiketten (Farbe aus den Einstellungen)
            RowLayout {
                id: tagRow
                spacing: 4
                Repeater {
                    model: taskRow.row.tags
                    delegate: Rectangle {
                        radius: height / 2   // Pille, ganz rund
                        color: P.tagFill(modelData.color, taskRow.clear)
                        border.width: 1
                        border.color: P.tagBorder(modelData.color, taskRow.clear)
                        implicitWidth: tagLabel.implicitWidth + Kirigami.Units.smallSpacing * 4
                        implicitHeight: tagLabel.implicitHeight + 4
                        PC3.Label {
                            id: tagLabel
                            anchors.centerIn: parent
                            text: modelData.name
                            color: P.tagText(modelData.color, taskRow.clear)
                            font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 0.85 * taskRow.fs
                            font.weight: Font.DemiBold
                        }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: taskRow.app.togglePick(taskRow.row.key) }
                    }
                }
                // Filter zuweisen: klappt darunter die Filter zum Anklicken auf
                Rectangle {
                    id: pickBtn
                    implicitWidth: Math.round(Kirigami.Units.gridUnit * 1.15)
                    implicitHeight: implicitWidth
                    radius: height / 2
                    color: pickHover.hovered || taskRow.row.picking ? P.btnHover : "transparent"
                    border.width: 1
                    border.color: P.btnStroke
                    PC3.Label { anchors.centerIn: parent; text: taskRow.row.picking ? "×" : "+"; color: pickHover.hovered ? P.text : P.done }
                    HoverHandler { id: pickHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: taskRow.app.togglePick(taskRow.row.key) }
                    PC3.ToolTip { text: "Filter zuweisen"; visible: pickHover.hovered }
                }
            }
            Item { Layout.fillWidth: true }
            // Fortschritt der Unteraufgaben; Klick klappt sie ein oder aus
            Item {
                id: progress
                visible: taskRow.row.subs.length > 0
                implicitWidth: visible ? progressRow.implicitWidth : 0
                implicitHeight: progressRow.implicitHeight + 5
                RowLayout {
                    id: progressRow
                    spacing: 3
                    PC3.Label { text: taskRow.row.folded ? "▸" : "▾"; color: progressHover.hovered ? P.text : P.muted(taskRow.clear) }
                    PC3.Label {
                        text: taskRow.row.subsDone + "/" + taskRow.row.subs.length
                        font.weight: Font.DemiBold
                        color: progressHover.hovered ? P.text : P.muted(taskRow.clear)
                    }
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width; height: 3; radius: 1.5
                    color: P.chipStroke
                    Rectangle {
                        width: parent.width * taskRow.row.subsDone / Math.max(1, taskRow.row.subs.length)
                        height: parent.height; radius: parent.radius
                        color: P.check(Plasmoid.configuration.accent)
                    }
                }
                HoverHandler { id: progressHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: taskRow.app.toggleSubs(taskRow.row.key) }
            }
            Chip {
                id: clip
                flat: true
                iconName: "mail-attachment"
                text: taskRow.row.notes.length > 0 ? taskRow.row.notes.length : ""
                textColor: taskRow.row.open ? P.accent(Plasmoid.configuration.accent) : P.done
                onClicked: taskRow.app.toggleNotes(taskRow.row.key)
            }
        }
    }
    // ---------- Filter zum Anklicken (nach Klick auf "+") ----------
    Flow {
        visible: taskRow.row.picking
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.gridUnit * 1.6
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing
        Repeater {
            model: taskRow.row.picking ? taskRow.app.tagList : []
            delegate: Chip {
                readonly property bool on: taskRow.row.tags.some(function (t) { return t.name.toLowerCase() === modelData.name.toLowerCase(); })
                text: (on ? "✓ " : "") + modelData.name
                fontScale: 0.85
                implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.35)
                fill: on ? P.tagDot(modelData.color) : (hovered ? P.chipHover : P.chip)
                textColor: on ? P.text : P.tagText(modelData.color)
                onClicked: taskRow.app.toggleFilter(taskRow.row.line, taskRow.row.orig, modelData.name)
            }
        }
        PC3.Label {
            visible: taskRow.app.tagList.length === 0
            text: "Noch keine Filter – oben „+ Filter“ anklicken"
            color: P.done
            font: Kirigami.Theme.smallFont
        }
    }

    // ---------- Unteraufgaben (einklappbar ueber den Fortschritt) ----------
    Repeater {
        model: taskRow.row.subs
        delegate: RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.gridUnit * 1.6
            Layout.topMargin: 2
            visible: !taskRow.row.folded && !(taskRow.editKind === "sub" && taskRow.editLine === modelData.line)
            spacing: Kirigami.Units.largeSpacing
            Check {
                size: Kirigami.Units.gridUnit * 0.85
                checked: modelData.done
                onToggled: taskRow.app.toggleSub(taskRow.row.line, taskRow.row.orig, modelData.line, modelData.orig)
            }
            PC3.Label {
                Layout.fillWidth: true
                text: modelData.title + (modelData.dueLabel ? "  · " + modelData.dueLabel : "")
                wrapMode: Text.WordWrap
                font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * taskRow.fs
                font.strikeout: modelData.done
                color: modelData.done ? P.done : P.note
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: taskRow.startEdit("sub", modelData.line, modelData.orig, taskRow.app.childInput(modelData.line))
                }
            }
        }
    }

    // ---------- Notizen (aufgeklappt) ----------
    ColumnLayout {
        visible: taskRow.row.open
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.gridUnit * 1.6
        Layout.topMargin: 2
        spacing: 3

        Repeater {
            model: taskRow.row.notes
            delegate: PC3.Label {
                Layout.fillWidth: true
                visible: !(taskRow.editKind === "note" && taskRow.editLine === modelData.line)
                text: modelData.text
                wrapMode: Text.WordWrap
                font.pixelSize: Kirigami.Theme.defaultFont.pixelSize * 0.95 * taskRow.fs
                font.underline: modelData.link !== ""
                color: modelData.link !== "" ? P.accent(Plasmoid.configuration.accent) : P.note
                HoverHandler { cursorShape: modelData.link !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor }
                TapHandler {
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onTapped: (point, button) => {
                        if (button === Qt.RightButton) taskRow.startEdit("note", modelData.line, modelData.orig, taskRow.app.childInput(modelData.line));
                        else taskRow.app.openLink(modelData.link);
                    }
                }
            }
        }

        RowLayout {
            visible: taskRow.editKind === ""
            spacing: Kirigami.Units.largeSpacing
            Repeater {
                model: [["+ Notiz", "addnote"], ["+ Unteraufgabe", "addsub"], ["+ Datei", "file"]]
                delegate: PC3.Label {
                    text: modelData[0]
                    color: P.accent(Plasmoid.configuration.accent)
                    font: Kirigami.Theme.smallFont
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: modelData[1] === "file" ? fileDialog.open() : taskRow.startEdit(modelData[1], -1, "", "")
                    }
                }
            }
        }
    }

    // ---------- Eingabefeld fuer Notiz / Unteraufgabe ----------
    PC3.TextField {
        id: editor
        visible: taskRow.editKind !== ""
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.gridUnit * 1.6
        Layout.topMargin: 2
        color: P.text
        placeholderTextColor: P.done
        topPadding: Kirigami.Units.smallSpacing * 2
        bottomPadding: Kirigami.Units.smallSpacing * 2
        leftPadding: Kirigami.Units.largeSpacing
        placeholderText: taskRow.editKind === "addsub" || taskRow.editKind === "sub" ? "Unteraufgabe (Enter speichert, leer = löschen)" : "Notiz oder Link (Enter speichert, leer = löschen)"
        background: Rectangle { radius: Kirigami.Units.gridUnit * 0.4; color: P.field; border.color: P.check(Plasmoid.configuration.accent); border.width: 1 }
        onAccepted: taskRow.finishEdit(true)
        Keys.onEscapePressed: taskRow.finishEdit(false)
        // Rausklicken: wie Enter - Text wird uebernommen, ein leeres Feld darf weg
        onActiveFocusChanged: if (!activeFocus && taskRow.editKind !== "") taskRow.finishEdit(true)
    }

    FileDialog {
        id: fileDialog
        title: "Datei an Todo anhängen"
        fileMode: FileDialog.OpenFiles
        onAccepted: {
            selectedFiles.forEach(function (u) {
                var p = decodeURIComponent(u.toString().replace(/^file:\/\//, ""));
                taskRow.app.addChild(taskRow.row.line, taskRow.row.orig, "note", p);
            });
        }
    }
}

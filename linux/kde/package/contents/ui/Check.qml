// Kaestchen wie unter Windows: abgerundet, offen mit hellem Rahmen, abgehakt lila mit Haken
import QtQuick
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import "../code/palette.js" as P

Rectangle {
    id: box
    property bool checked: false
    property int size: Math.round(Kirigami.Units.gridUnit * 0.9)
    signal toggled()
    // sofort zeigen, was gleich gespeichert wird (die Liste kommt erst nach dem Schreiben neu)
    property bool pending: false
    readonly property bool shownChecked: pending ? !checked : checked
    onCheckedChanged: pending = false
    Timer { interval: 3000; running: box.pending; onTriggered: box.pending = false }
    SequentialAnimation {
        id: pop
        NumberAnimation { target: box; property: "scale"; to: 1.3; duration: 90; easing.type: Easing.OutQuad }
        NumberAnimation { target: box; property: "scale"; to: 1; duration: 160; easing.type: Easing.OutBack }
    }

    implicitWidth: size
    implicitHeight: size
    radius: Math.max(2, size / 6)
    color: shownChecked ? P.check(Plasmoid.configuration.accent) : (hov.hovered ? P.hover : "transparent")
    border.width: shownChecked ? 0 : 1.2
    border.color: P.box

    // Haken selbst gezeichnet (Symbol-Icons werden nicht ueberall weiss eingefaerbt)
    Canvas {
        anchors.fill: parent
        visible: box.shownChecked
        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            ctx.strokeStyle = "white";
            ctx.lineWidth = Math.max(1.5, width / 8);
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            ctx.beginPath();
            ctx.moveTo(width * 0.24, height * 0.52);
            ctx.lineTo(width * 0.43, height * 0.70);
            ctx.lineTo(width * 0.77, height * 0.32);
            ctx.stroke();
        }
        onWidthChanged: requestPaint()
        onVisibleChanged: requestPaint()
    }
    HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: if (!box.pending) { box.pending = true; pop.start(); box.toggled(); } }
}

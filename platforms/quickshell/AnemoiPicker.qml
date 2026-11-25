import QtQuick
import qs
import qs.components

// Profile 4: glass — Anemoi Atmosphere, Seasonal & Time Simulation Control Panel
// Sleek expandable acrylic card matching the macOS Control Center design.
Rectangle {
    id: root

    signal touched // Emitted on any interaction to pin panel open

    readonly property var seasons: [
        { id: "spring", name: "Spring", wind: "Zephyrus", glyph: "\u{F0595}", desc: "Sakura Blossom" },
        { id: "summer", name: "Summer", wind: "Notus", glyph: "\u{F0599}", desc: "Sunlight & Fireflies" },
        { id: "monsoon", name: "Monsoon", wind: "Pluvia", glyph: "\u{F0597}", desc: "Rain & Thunderstorms" },
        { id: "autumn", name: "Autumn", wind: "Eurus", glyph: "\u{F0590}", desc: "Maple & Ginkgo Foliage" },
        { id: "winter", name: "Winter", wind: "Boreas", glyph: "\u{F0598}", desc: "Snowdrifts & Snowballs" }
    ]

    readonly property bool isAuto: (Theme.state.anemoiMode || "auto") === "auto"
    readonly property int currentSeasonIdx: {
        const m = Theme.state.anemoiMode || "auto";
        for (let i = 0; i < seasons.length; i++) {
            if (seasons[i].id === m) return i;
        }
        return Theme.state.anemoiSeasonIndex !== undefined ? Theme.state.anemoiSeasonIndex : 0;
    }

    readonly property real currentHour: {
        if (Theme.state.anemoiManualTime) {
            return Theme.state.anemoiTimeHour !== undefined ? Theme.state.anemoiTimeHour : 12.0;
        }
        const d = new Date();
        return d.getHours() + d.getMinutes() / 60.0;
    }

    function formatHour(h) {
        const totalMin = Math.round(h * 60) % (24 * 60);
        const hours = Math.floor(totalMin / 60);
        const mins = totalMin % 60;
        const strH = String(hours).padStart(2, "0");
        const strM = String(mins).padStart(2, "0");

        let icon = "\u{F0599}"; // Sun
        let desc = "Daylight";
        if (hours >= 20 || hours < 5) {
            icon = "\u{F0594}"; // Moon
            desc = "Midnight";
        } else if (hours >= 5 && hours < 8) {
            icon = "\u{F0595}"; // Dawn
            desc = "Dawn";
        } else if (hours >= 17 && hours < 20) {
            icon = "\u{F0590}"; // Dusk
            desc = "Golden Sunset";
        }
        return { time: `${strH}:${strM}`, icon: icon, desc: desc };
    }

    height: col.height + 28
    radius: 16
    color: Theme.s2
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.10)
    clip: true

    SpecularGlow { glowRadius: 100; maxOpacity: 0.55 }

    Column {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
        spacing: 12

        // Header Title
        Item {
            width: parent.width
            height: 20

            Text {
                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                text: "Atmosphere Simulation"
                font.family: Theme.ui
                font.pixelSize: 11
                font.weight: Font.Bold
                color: Theme.sub
            }

            // Auto Sync Button
            Rectangle {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: 90
                height: 22
                radius: 11
                color: root.isAuto ? Theme.cyan : Qt.rgba(1, 1, 1, 0.10)

                Row {
                    anchors.centerIn: parent
                    spacing: 4
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{F0591}"
                        font.family: Theme.nf
                        font.pixelSize: 10
                        color: root.isAuto ? "#0D1017" : Theme.fg
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Auto Sync"
                        font.family: Theme.ui
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: root.isAuto ? "#0D1017" : Theme.fg
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.touched();
                        Theme.state.anemoiMode = "auto";
                        Theme.state.anemoi = true;
                    }
                }
            }
        }

        // =====================================================================
        // 1. SEASON SLIDER (Spring -> Summer -> Monsoon -> Autumn -> Winter)
        // =====================================================================
        Rectangle {
            width: parent.width
            height: 72
            radius: 14
            color: Theme.s1
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.08)

            Column {
                anchors { fill: parent; margins: 8 }
                spacing: 6

                Item {
                    width: parent.width
                    height: 14
                    Text {
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        text: "Season Slider"
                        font.family: Theme.ui
                        font.pixelSize: 10
                        color: Theme.sub
                    }
                    Text {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        readonly property var activeSeason: root.seasons[root.currentSeasonIdx]
                        text: `${activeSeason.name} (${activeSeason.wind})`
                        font.family: Theme.ui
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: root.isAuto ? Theme.sub : Theme.cyan
                    }
                }

                // Interactive Season Slider Track
                Rectangle {
                    id: seasonTrack
                    width: parent.width
                    height: 32
                    radius: 10
                    color: Qt.rgba(1, 1, 1, 0.08)

                    Row {
                        anchors.fill: parent
                        Repeater {
                            model: root.seasons

                            Rectangle {
                                width: seasonTrack.width / root.seasons.length
                                height: seasonTrack.height
                                radius: 8
                                readonly property bool isSelected: !root.isAuto && root.currentSeasonIdx === index
                                color: isSelected ? Theme.cyan : (hovS.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.glyph
                                    font.family: Theme.nf
                                    font.pixelSize: 15
                                    color: isSelected ? "#0D1017" : Theme.fg
                                }

                                MouseArea {
                                    id: hovS
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.touched();
                                        Theme.state.anemoiSeasonIndex = index;
                                        Theme.state.anemoiMode = modelData.id;
                                        Theme.state.anemoi = true;
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // =====================================================================
        // 2. TIME OF DAY SLIDER (00:00 to 24:00)
        // =====================================================================
        Rectangle {
            width: parent.width
            height: 72
            radius: 14
            color: Theme.s1
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.08)

            Column {
                anchors { fill: parent; margins: 8 }
                spacing: 6

                Item {
                    width: parent.width
                    height: 14

                    Row {
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        spacing: 4
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Time Simulation"
                            font.family: Theme.ui
                            font.pixelSize: 10
                            color: Theme.sub
                        }
                        // Manual toggle indicator
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Theme.state.anemoiManualTime ? "· Manual" : "· Real Clock"
                            font.family: Theme.ui
                            font.pixelSize: 9
                            color: Theme.state.anemoiManualTime ? Theme.cyan : Theme.mute
                        }
                    }

                    // Reset to Real Time Button
                    Rectangle {
                        visible: Theme.state.anemoiManualTime
                        anchors { right: timeLabel.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        width: 44
                        height: 16
                        radius: 8
                        color: Qt.rgba(1, 1, 1, 0.12)
                        Text {
                            anchors.centerIn: parent
                            text: "Clock"
                            font.family: Theme.ui
                            font.pixelSize: 9
                            color: Theme.fg
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.touched();
                                Theme.state.anemoiManualTime = false;
                            }
                        }
                    }

                    Row {
                        id: timeLabel
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 4
                        readonly property var fmt: root.formatHour(root.currentHour)

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: timeLabel.fmt.icon
                            font.family: Theme.nf
                            font.pixelSize: 11
                            color: Theme.cyan
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: `${timeLabel.fmt.time} (${timeLabel.fmt.desc})`
                            font.family: Theme.mono
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            color: Theme.fg
                        }
                    }
                }

                // Glowing Time Slider Track
                Rectangle {
                    id: timeTrack
                    width: parent.width
                    height: 24
                    radius: 12
                    color: Qt.rgba(1, 1, 1, 0.08)
                    clip: true

                    // Progress Fill Bar
                    Rectangle {
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                        width: Math.max(24, timeTrack.width * (root.currentHour / 24.0))
                        radius: 12
                        color: Theme.state.anemoiManualTime ? Theme.cyan : Qt.rgba(112 / 255, 192 / 255, 208 / 255, 0.45)

                        Text {
                            anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                            text: root.formatHour(root.currentHour).icon
                            font.family: Theme.nf
                            font.pixelSize: 11
                            color: "#0D1017"
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        property bool dragging: false

                        function setHour(e) {
                            root.touched();
                            const frac = Math.max(0.0, Math.min(1.0, e.x / timeTrack.width));
                            Theme.state.anemoiManualTime = true;
                            Theme.state.anemoiTimeHour = Math.round(frac * 240) / 10.0;
                            Theme.state.anemoi = true;
                        }

                        onPressed: e => { dragging = true; setHour(e); }
                        onPositionChanged: e => { if (dragging) setHour(e); }
                        onReleased: dragging = false
                    }
                }
            }
        }

        // =====================================================================
        // 3. INTERACTIVE / PLAY MODE TOGGLE
        // =====================================================================
        Rectangle {
            width: parent.width
            height: 48
            radius: 14
            color: Theme.s1
            border.width: 1
            border.color: (Theme.state.anemoiInteractive || false) ? Qt.rgba(112 / 255, 192 / 255, 208 / 255, 0.35) : Qt.rgba(1, 1, 1, 0.08)

            Row {
                anchors { left: parent.left; right: switchPill.left; verticalCenter: parent.verticalCenter; leftMargin: 12; rightMargin: 8 }
                spacing: 10

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30
                    height: 30
                    radius: 8
                    color: (Theme.state.anemoiInteractive || false) ? Qt.rgba(112 / 255, 192 / 255, 208 / 255, 0.20) : Qt.rgba(1, 1, 1, 0.06)

                    Text {
                        anchors.centerIn: parent
                        text: (Theme.state.anemoiInteractive || false) ? "\u{F0598}" : "\u{F05A9}"
                        font.family: Theme.nf
                        font.pixelSize: 14
                        color: (Theme.state.anemoiInteractive || false) ? Theme.cyan : Theme.sub
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        text: (Theme.state.anemoiInteractive || false) ? "Play Mode (Interactive)" : "Ambient Mode (Passive)"
                        font.family: Theme.ui
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: (Theme.state.anemoiInteractive || false) ? Theme.fg : Theme.sub
                    }

                    Text {
                        text: (Theme.state.anemoiInteractive || false) ? "Roll, stack & throw snowballs" : "100% click & scroll pass-through"
                        font.family: Theme.ui
                        font.pixelSize: 9
                        color: Theme.mute
                    }
                }
            }

            // Glass Switch Pill
            Rectangle {
                id: switchPill
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                width: 44
                height: 24
                radius: 12
                color: (Theme.state.anemoiInteractive || false) ? Theme.cyan : Qt.rgba(1, 1, 1, 0.12)

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    x: (Theme.state.anemoiInteractive || false) ? 22 : 2
                    width: 20
                    height: 20
                    radius: 10
                    color: (Theme.state.anemoiInteractive || false) ? "#0D1017" : Theme.fg

                    Behavior on x {
                        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.touched();
                        Theme.state.anemoiInteractive = !(Theme.state.anemoiInteractive || false);
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.touched();
                    Theme.state.anemoiInteractive = !(Theme.state.anemoiInteractive || false);
                }
            }
        }

        // =====================================================================
        // 4. DENSITY & SPEED CONTROLS
        // =====================================================================
        Row {
            width: parent.width
            spacing: 8

            // Density Stepper
            Rectangle {
                width: (parent.width - 8) / 2
                height: 36
                radius: 10
                color: Theme.s1
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.08)

                Row {
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Density:"
                        font.family: Theme.ui
                        font.pixelSize: 10
                        color: Theme.sub
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: `${Theme.state.anemoiDensity || 100}%`
                        font.family: Theme.mono
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: Theme.fg
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.touched();
                        const cur = Theme.state.anemoiDensity || 100;
                        const next = cur === 50 ? 100 : cur === 100 ? 150 : cur === 150 ? 200 : 50;
                        Theme.state.anemoiDensity = next;
                    }
                }
            }

            // Speed Stepper
            Rectangle {
                width: (parent.width - 8) / 2
                height: 36
                radius: 10
                color: Theme.s1
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.08)

                Row {
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Speed:"
                        font.family: Theme.ui
                        font.pixelSize: 10
                        color: Theme.sub
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: `${Theme.state.anemoiSpeed || 100}%`
                        font.family: Theme.mono
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: Theme.fg
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.touched();
                        const cur = Theme.state.anemoiSpeed || 100;
                        const next = cur === 50 ? 100 : cur === 100 ? 150 : 50;
                        Theme.state.anemoiSpeed = next;
                    }
                }
            }
        }
    }
}

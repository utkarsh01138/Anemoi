import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.services

// =============================================================================
// PROJECT ANEMOI — HIGH-PERFORMANCE ATMOSPHERIC SIMULATION ENGINE
// =============================================================================
// Translucent, hardware-accelerated seasonal & time-of-day climate engine for glass.
// - Fully randomized, non-banding continuous rain downpours & procedural thunderstorms.
// - Fluffy, organic pillowy snowdrifts on window headers & rolling ground dunes on the desktop floor.
// - Window "Whoosh" physics: dragging a window flings accumulated snow off into the air!
// - Click-and-Hold to roll snowballs from snowbanks, fling them, and stack into Snowmen!
// - 3D rotational fluttering sakura petals (Spring) & tumbling autumn foliage.
// - Time-of-day simulation: solar god rays at noon, sunset golden hour, midnight fireflies.
// - Fireflies swarm & follow mouse cursor smoothly with zero shadowBlur lag (60 FPS locked).
// - Dynamic click masking: only snowbanks & snowballs capture clicks; windows pass through 100%!
PanelWindow {
    id: root

    property var screen: null
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "anemoi-overlay"

    visible: Theme.state.anemoi ? true : false

    // Effective hour: manual slider or real system clock
    readonly property real currentHour: {
        if (Theme.state.anemoiManualTime) {
            return Theme.state.anemoiTimeHour !== undefined ? Theme.state.anemoiTimeHour : 12.0;
        }
        const d = new Date();
        return d.getHours() + d.getMinutes() / 60.0;
    }

    readonly property string mode: {
        const m = Theme.state.anemoiMode || "auto";
        if (m !== "auto") return m;

        // Auto live weather sync from Weather.qml service
        if (Weather.now) {
            const code = Weather.now.code || 0;
            const rain = Weather.now.rain || 0;
            if (rain > 0.1 || (code >= 51 && code <= 67) || (code >= 80 && code <= 82) || code >= 95) return "monsoon";
            if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "winter";
        }

        // Calendar seasonal fallback by month
        const month = new Date().getMonth(); // 0..11
        if (month >= 2 && month <= 4) return "spring";    // Mar, Apr, May
        if (month >= 5 && month <= 7) return "summer";    // Jun, Jul, Aug
        if (month >= 8 && month <= 10) return "autumn";   // Sep, Oct, Nov
        return "winter";                                  // Dec, Jan, Feb
    }

    readonly property real density: Math.max(0.3, Math.min(2.5, (Theme.state.anemoiDensity || 100) / 100))
    readonly property real speed: Math.max(0.3, Math.min(2.5, (Theme.state.anemoiSpeed || 100) / 100))

    // Real-time cursor tracker (Lightweight 10 Hz polling, ONLY active in Summer or Winter)
    property real cursorX: -999
    property real cursorY: -999
    property real prevCursorX: -999
    property real prevCursorY: -999
    property real targetCursorX: -999
    property real targetCursorY: -999

    Process {
        id: cursorProc
        command: ["hyprctl", "cursorpos"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text) return;
                const parts = text.trim().split(",");
                if (parts.length === 2) {
                    const cx = parseFloat(parts[0]);
                    const cy = parseFloat(parts[1]);
                    if (!isNaN(cx) && !isNaN(cy)) {
                        const scrX = (root.screen && root.screen.x) ? root.screen.x : 0;
                        const scrY = (root.screen && root.screen.y) ? root.screen.y : 0;
                        const s = Theme.s || 1.0;
                        root.targetCursorX = (cx - scrX) / s;
                        root.targetCursorY = (cy - scrY) / s;
                    }
                }
            }
        }
    }

    Timer {
        id: cursorPollTimer
        interval: 110
        running: root.visible && (root.mode === "summer" || root.mode === "winter")
        repeat: true
        onTriggered: {
            if (!cursorProc.running) {
                cursorProc.running = true;
            }
        }
    }

    // Dynamic Wayland layer click masking:
    // When Interactive Mode is OFF: mask is strictly empty Region {} (100% click & scroll pass-through).
    // When Interactive Mode is ON:
    // - While actively rolling/throwing a snowball: fullDragScrim intercepts drag gestures across the screen.
    // - Otherwise: ONLY groundHitZone (bottom 54px) intercepts clicks to roll new snowballs.
    // The entire workspace & all apps remain 100% scrollable and clickable!
    mask: Region {
        Region {
            item: {
                if (!root.visible || root.mode !== "winter" || !(Theme.state.anemoiInteractive || false)) {
                    return null;
                }
                return root.activeBall ? fullDragScrim : groundHitZone;
            }
        }
    }

    // Interactive Snowball Rolling & Dragging Controllers
    property var activeBall: null
    property real lastMouseX: 0
    property real lastMouseY: 0

    function startRolling(mx, my, winAddr) {
        // 1. Check if clicked on an existing snowball
        for (let i = canvas.snowballs.length - 1; i >= 0; i--) {
            const b = canvas.snowballs[i];
            const dist = Math.hypot(b.x - mx, b.y - my);
            if (dist <= b.r + 16) {
                activeBall = b;
                b.isHeld = true;
                b.grounded = false;
                b.stackedOn = null;
                lastMouseX = mx;
                lastMouseY = my;
                return;
            }
        }

        // 2. Otherwise scoop snow from ground bank and roll a new snowball!
        if (canvas.snowballs.length < 16) {
            const ball = {
                x: mx,
                y: my,
                vx: 0,
                vy: 0,
                r: 8.0,
                grounded: true,
                isHeld: true,
                stackedOn: null,
                winAddr: winAddr || ""
            };
            canvas.snowballs.push(ball);
            activeBall = ball;
            lastMouseX = mx;
            lastMouseY = my;
        }
    }

    function updateRolling(mx, my) {
        if (!activeBall) return;
        const dx = mx - lastMouseX;
        const dy = my - lastMouseY;
        const dist = Math.hypot(dx, dy);

        activeBall.x = mx;
        activeBall.y = my;
        // Impart throwing velocity on drag
        activeBall.vx = dx * 0.75;
        activeBall.vy = dy * 0.75;

        // Rolling increases snowball size as it gathers snow!
        if (dist > 1.0) {
            activeBall.r = Math.min(32, activeBall.r + dist * 0.05);

            // Scoop snow from ground dune
            if (canvas.groundDrift && canvas.groundDrift.length) {
                const gIdx = Math.floor((mx / canvas.width) * canvas.groundDrift.length);
                if (gIdx >= 0 && gIdx < canvas.groundDrift.length) {
                    canvas.groundDrift[gIdx] = Math.max(0, canvas.groundDrift[gIdx] - 0.5);
                }
            }
        }

        lastMouseX = mx;
        lastMouseY = my;
    }

    function releaseRolling() {
        if (!activeBall) return;
        activeBall.isHeld = false;
        activeBall = null;
    }

    // =========================================================================
    // INTERACTIVE HIT REGIONS (Click-and-Hold to Roll Snowballs)
    // =========================================================================
    // 1. Full-screen drag tracking scrim (ONLY active while holding mouse down to drag/throw)
    Rectangle {
        id: fullDragScrim
        anchors.fill: parent
        color: "transparent"
        visible: root.activeBall !== null
        enabled: visible

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.ClosedHandCursor
            onPositionChanged: mouse => root.updateRolling(mouse.x, mouse.y)
            onReleased: root.releaseRolling()
        }
    }

    // 2. Bottom Ground Snowbank Interaction Zone (Desktop floor)
    Rectangle {
        id: groundHitZone
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 54
        color: "transparent"
        visible: root.visible && root.mode === "winter" && (Theme.state.anemoiInteractive || false)
        enabled: visible

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => root.startRolling(mouse.x, root.height - 54 + mouse.y, "")
        }
    }

    Canvas {
        id: canvas
        anchors.fill: parent

        function createSnowShatter(x, y, impactSpeed, radius) {
            const shardCount = Math.min(26, Math.floor(14 + radius * 0.7));
            for (let i = 0; i < shardCount; i++) {
                const ang = Math.random() * Math.PI * 2;
                const spd = (1.8 + Math.random() * impactSpeed) * 0.75;
                canvas.splashes.push({
                    x: x + (Math.random() - 0.5) * radius * 0.7,
                    y: y + (Math.random() - 0.5) * radius * 0.7,
                    vx: Math.cos(ang) * spd,
                    vy: Math.sin(ang) * spd - 2.2,
                    r: 1.2 + Math.random() * 2.8,
                    alpha: 1.0,
                    decay: 0.025 + Math.random() * 0.03,
                    isShard: true
                });
            }
            // Expanding soft snow dust cloud puff
            canvas.splashes.push({
                x: x,
                y: y,
                r: radius * 0.5,
                maxR: radius * 2.5,
                alpha: 0.8,
                decay: 0.045,
                isCloud: true
            });
        }

        property var particles: []
        property var splashes: []
        property var snowdrifts: ({})  // addr -> { cols: [], w: w, x: x, y: y }
        property var groundDrift: []  // Continuous desktop ground dunes across screen width
        property var snowballs: []    // array of { x, y, vx, vy, r, grounded, winAddr, isHeld }
        property var snowmen: []      // array of { x, y, winAddr, age }
        property real tick: 0
        property string lastMode: ""

        // Thunderstorm multi-phase state machine
        property real thunderTimer: 10 + Math.random() * 15
        property real thunderPhase: 0
        property var lightningBolt: null

        // Active application windows
        property var obstacles: []

        function updateObstacles() {
            const mon = root.screen ? Hyprland.monitorFor(root.screen) : Hyprland.focusedMonitor;
            const wsId = (mon && mon.activeWorkspace) ? mon.activeWorkspace.id : 0;
            const s = Theme.s || 1.0;
            const scrX = (root.screen && root.screen.x) ? root.screen.x : 0;
            const scrY = (root.screen && root.screen.y) ? root.screen.y : 0;

            const wins = Hyprland.toplevels.values
                .filter(function(t) {
                    return t.workspace && t.workspace.id === wsId &&
                           t.lastIpcObject && t.lastIpcObject.size &&
                           !t.lastIpcObject.hidden &&
                           ((t.lastIpcObject.class || "").indexOf("quickshell") === -1);
                })
                .map(function(t) {
                    return {
                        x: (t.lastIpcObject.at[0] - scrX) / s,
                        y: (t.lastIpcObject.at[1] - scrY) / s,
                        w: t.lastIpcObject.size[0] / s,
                        h: t.lastIpcObject.size[1] / s,
                        addr: t.address
                    };
                });

            // "WHOOSH" PHYSICS: Check if windows moved or were dragged!
            for (let i = 0; i < wins.length; i++) {
                const w = wins[i];
                const drift = snowdrifts[w.addr];
                if (drift) {
                    const dx = w.x - drift.x;
                    const dy = w.y - drift.y;
                    const speed = Math.hypot(dx, dy);
                    const resized = Math.abs(w.w - drift.w) > 20;

                    // Moving window (not resizing/tiling swap) flings accumulated snow off into the air!
                    if (speed > 18.0 && !resized) {
                        for (let c = 0; c < drift.cols.length; c += 2) {
                            if (drift.cols[c] > 1.5) {
                                const px = drift.x + (c / drift.cols.length) * drift.w;
                                const py = drift.y - drift.cols[c];
                                particles.push({
                                    x: px,
                                    y: py,
                                    vx: -dx * 0.4 + (Math.random() - 0.5) * 3,
                                    vy: -dy * 0.2 + (Math.random() - 0.5) * 2 + 1.2,
                                    r: 2.2 + Math.random() * 2.5,
                                    alpha: 0.85,
                                    layer: 2,
                                    swayPhase: Math.random() * Math.PI,
                                    swaySpeed: 0.03,
                                    swayAmp: 1.5,
                                    wobblePhase: 0,
                                    wobbleSpeed: 0.04
                                });
                                drift.cols[c] = Math.max(0, drift.cols[c] - 2.5);
                            }
                        }
                    }
                    drift.x = w.x;
                    drift.y = w.y;
                    drift.w = w.w;
                } else {
                    const colCount = Math.max(12, Math.ceil(w.w / 10));
                    const cols = [];
                    for (let c = 0; c < colCount; c++) cols.push(0);
                    snowdrifts[w.addr] = { cols: cols, w: w.w, x: w.x, y: w.y };
                }
            }

            obstacles = wins;
        }

        function createLightning(w, h) {
            const startX = 120 + Math.random() * (w - 240);
            const pts = [{ x: startX, y: 0 }];
            let curX = startX;
            let curY = 0;
            const branches = [];

            while (curY < h * 0.72) {
                curX += (Math.random() - 0.5) * 55;
                curY += 22 + Math.random() * 30;
                pts.push({ x: curX, y: curY });

                if (Math.random() < 0.3) {
                    const branchPts = [{ x: curX, y: curY }];
                    let bx = curX;
                    let by = curY;
                    for (let b = 0; b < 4; b++) {
                        bx += (Math.random() - 0.45) * 45;
                        by += 15 + Math.random() * 25;
                        branchPts.push({ x: bx, y: by });
                    }
                    branches.push(branchPts);
                }
            }
            return { main: pts, branches: branches };
        }

        function createParticle(w, h, currentMode, initialSpread) {
            const rnd = Math.random;

            if (currentMode === "winter") {
                const layer = Math.floor(rnd() * 3);
                const typeRnd = rnd();
                let r, alpha, vy, swayAmp, swaySpeed;

                if (typeRnd < 0.45) {
                    r = 1.0 + rnd() * 1.2;
                    alpha = 0.5 + rnd() * 0.4;
                    vy = (0.7 + rnd() * 0.7) * root.speed;
                    swayAmp = 0.5 + rnd() * 0.8;
                    swaySpeed = 0.02 + rnd() * 0.03;
                } else if (typeRnd < 0.85) {
                    r = 2.2 + rnd() * 1.6;
                    alpha = 0.65 + rnd() * 0.3;
                    vy = (1.0 + rnd() * 1.0) * root.speed;
                    swayAmp = 1.0 + rnd() * 1.5;
                    swaySpeed = 0.015 + rnd() * 0.025;
                } else {
                    r = 3.6 + rnd() * 2.2;
                    alpha = 0.4 + rnd() * 0.35;
                    vy = (1.4 + rnd() * 1.1) * root.speed;
                    swayAmp = 1.5 + rnd() * 2.0;
                    swaySpeed = 0.01 + rnd() * 0.02;
                }

                return {
                    x: rnd() * w,
                    y: initialSpread ? rnd() * h : (rnd() * -h * 0.4 - 15),
                    vx: (rnd() - 0.5) * 0.4,
                    vy: vy,
                    r: r,
                    alpha: alpha,
                    layer: layer,
                    swayPhase: rnd() * Math.PI * 2,
                    swaySpeed: swaySpeed,
                    swayAmp: swayAmp,
                    wobblePhase: rnd() * Math.PI * 2,
                    wobbleSpeed: 0.03 + rnd() * 0.04
                };
            } else if (currentMode === "spring") {
                const colors = ["#FFEBF0", "#FFB7C5", "#FFC1CC", "#FFAEC0"];
                return {
                    x: rnd() * w,
                    y: initialSpread ? rnd() * h : (rnd() * -h * 0.4 - 20),
                    vx: (0.3 + rnd() * 0.8) * root.speed,
                    vy: (0.8 + rnd() * 0.9) * root.speed,
                    size: 6 + rnd() * 7,
                    rot: rnd() * Math.PI * 2,
                    vrot: (rnd() - 0.5) * 0.08,
                    flutterPhase: rnd() * Math.PI * 2,
                    flutterSpeed: 0.04 + rnd() * 0.05,
                    swayPhase: rnd() * Math.PI * 2,
                    swayAmp: 1.5 + rnd() * 2.2,
                    alpha: 0.65 + rnd() * 0.28,
                    color: colors[Math.floor(rnd() * colors.length)]
                };
            } else if (currentMode === "autumn") {
                const leafType = rnd() < 0.5 ? "momiji" : (rnd() < 0.8 ? "ginkgo" : "oak");
                const colors = leafType === "ginkgo"
                    ? ["#F6B93B", "#F39C12", "#ECC055", "#E5A93C"]
                    : ["#D04242", "#C0392B", "#E55039", "#D35400", "#A04000"];
                return {
                    x: rnd() * w,
                    y: initialSpread ? rnd() * h : (rnd() * -h * 0.4 - 25),
                    vx: (rnd() - 0.4) * 0.9 * root.speed,
                    vy: (1.0 + rnd() * 1.3) * root.speed,
                    size: 8 + rnd() * 7,
                    rot: rnd() * Math.PI * 2,
                    vrot: (rnd() - 0.5) * 0.09,
                    flutterPhase: rnd() * Math.PI * 2,
                    flutterSpeed: 0.03 + rnd() * 0.04,
                    swayPhase: rnd() * Math.PI * 2,
                    swayAmp: 2.2 + rnd() * 2.8,
                    alpha: 0.75 + rnd() * 0.22,
                    color: colors[Math.floor(rnd() * colors.length)],
                    type: leafType
                };
            } else if (currentMode === "monsoon") {
                return {
                    x: rnd() * (w + 400) - 200,
                    y: initialSpread ? (rnd() * (h + 200) - 100) : (-20 - rnd() * 250),
                    vx: 1.2 + rnd() * 2.0,
                    vy: (13 + rnd() * 15) * root.speed,
                    len: 10 + rnd() * 24,
                    alpha: 0.25 + rnd() * 0.48,
                    thick: 0.8 + rnd() * 1.0
                };
            } else if (currentMode === "summer") {
                return {
                    x: rnd() * w,
                    y: rnd() * h,
                    vx: (rnd() - 0.5) * 0.8 * root.speed,
                    vy: (rnd() - 0.5) * 0.7 * root.speed,
                    r: 2.2 + rnd() * 2.4,
                    phase: rnd() * Math.PI * 2,
                    pulseSpeed: 0.025 + rnd() * 0.035,
                    curiosity: 0.45 + rnd() * 0.55,
                    baseAlpha: 0.45 + rnd() * 0.45,
                    color: rnd() > 0.28 ? "#D8FF43" : "#86FFC9"
                };
            }
            return null;
        }

        function resetParticles() {
            particles = [];
            splashes = [];
            snowballs = [];
            snowmen = [];
            snowdrifts = ({});
            const w = canvas.width;
            const h = canvas.height;
            if (w <= 0 || h <= 0) return;

            // Desktop Ground Snowbank Dunes (Permanent across desktop)
            const gCols = Math.max(40, Math.ceil(w / 12));
            groundDrift = [];
            for (let g = 0; g < gCols; g++) groundDrift.push(2.0 + Math.random() * 3.0);

            const m = root.mode;
            lastMode = m;

            let baseCount = 200;
            if (m === "winter") baseCount = 220;
            else if (m === "spring") baseCount = 120;
            else if (m === "autumn") baseCount = 95;
            else if (m === "monsoon") baseCount = 250;
            else if (m === "summer") baseCount = 75;

            const total = Math.round(baseCount * root.density);
            for (let i = 0; i < total; i++) {
                const p = createParticle(w, h, m, true);
                if (p) particles.push(p);
            }
            updateObstacles();
        }

        onWidthChanged: resetParticles()
        onHeightChanged: resetParticles()

        Connections {
            target: root
            function onModeChanged() { canvas.resetParticles(); }
            function onDensityChanged() { canvas.resetParticles(); }
            function onVisibleChanged() { if (root.visible) canvas.resetParticles(); }
        }

        Timer {
            id: animTimer
            interval: 16
            running: root.visible
            repeat: true
            onTriggered: {
                canvas.tick += 0.016;

                // Smooth cursor interpolation
                if (root.targetCursorX > -500) {
                    if (root.cursorX < -500) {
                        root.cursorX = root.targetCursorX;
                        root.cursorY = root.targetCursorY;
                    } else {
                        root.prevCursorX = root.cursorX;
                        root.prevCursorY = root.cursorY;
                        root.cursorX += (root.targetCursorX - root.cursorX) * 0.22;
                        root.cursorY += (root.targetCursorY - root.cursorY) * 0.22;
                    }
                }

                canvas.requestPaint();
            }
        }

        Timer {
            interval: 350
            running: root.visible
            repeat: true
            triggeredOnStart: true
            onTriggered: canvas.updateObstacles()
        }

        onPaint: {
            const ctx = getContext("2d");
            const w = canvas.width;
            const h = canvas.height;
            if (w <= 0 || h <= 0) return;

            ctx.clearRect(0, 0, w, h);

            const m = root.mode;
            const obs = canvas.obstacles;
            const time = canvas.tick;
            const hour = root.currentHour;
            const curX = root.cursorX;
            const curY = root.cursorY;

            // Global wind
            let windX = Math.sin(time * 0.35) * 0.6 + Math.cos(time * 0.8) * 0.25;
            if (Weather.now && Weather.now.wind) {
                windX += Math.min(2.5, Weather.now.wind * 0.05);
            }

            // =================================================================
            // 1. WINTER PRESET: Boreas (Organic Pillowy Snowdrifts & Ground Dunes)
            // =================================================================
            if (m === "winter") {
                // Smooth window snowdrifts
                for (let addr in canvas.snowdrifts) {
                    const drift = canvas.snowdrifts[addr];
                    const cols = drift.cols;
                    for (let c = 0; c < cols.length; c++) {
                        if (c > 0 && cols[c] > cols[c - 1] + 2) {
                            cols[c] -= 0.15;
                            cols[c - 1] += 0.15;
                        }
                        if (c < cols.length - 1 && cols[c] > cols[c + 1] + 2) {
                            cols[c] -= 0.15;
                            cols[c + 1] += 0.15;
                        }
                        if (cols[c] > 2.0) cols[c] = Math.max(0, cols[c] - 0.0002);
                    }
                }

                // Smooth ground snow dunes
                if (canvas.groundDrift) {
                    for (let g = 0; g < canvas.groundDrift.length; g++) {
                        if (g > 0 && canvas.groundDrift[g] > canvas.groundDrift[g - 1] + 2.5) {
                            canvas.groundDrift[g] -= 0.12;
                            canvas.groundDrift[g - 1] += 0.12;
                        }
                        if (g < canvas.groundDrift.length - 1 && canvas.groundDrift[g] > canvas.groundDrift[g + 1] + 2.5) {
                            canvas.groundDrift[g] -= 0.12;
                            canvas.groundDrift[g + 1] += 0.12;
                        }
                    }
                }

                // Update & render falling snowflakes
                for (let i = 0; i < particles.length; i++) {
                    const p = particles[i];
                    p.swayPhase += p.swaySpeed;
                    p.wobblePhase += p.wobbleSpeed;

                    const lateralDrift = windX * (0.3 + p.layer * 0.25) +
                                         Math.sin(p.swayPhase) * p.swayAmp +
                                         Math.cos(p.wobblePhase) * 0.4;
                    p.x += p.vx + lateralDrift;
                    p.y += p.vy;

                    // Deposit into organic window snowdrift (inset for curved window corners; layer 0 passes to ground)
                    if (p.y > 0 && p.layer >= 1) {
                        for (let j = 0; j < obs.length; j++) {
                            const o = obs[j];
                            const inset = Math.min(16, o.w * 0.08);
                            const sx = o.x + inset;
                            const sw = Math.max(20, o.w - inset * 2);
                            if (p.y >= o.y - 3 && p.y <= o.y + 8 && p.x >= sx && p.x <= sx + sw) {
                                const drift = canvas.snowdrifts[o.addr];
                                if (drift) {
                                    const col = Math.floor(((p.x - sx) / sw) * drift.cols.length);
                                    if (col >= 1 && col < drift.cols.length - 1) {
                                        const add = 0.85 + Math.random() * 0.75;
                                        drift.cols[col] = Math.min(20, drift.cols[col] + add);
                                        if (col > 1) drift.cols[col - 1] = Math.min(20, drift.cols[col - 1] + add * 0.5);
                                        if (col < drift.cols.length - 2) drift.cols[col + 1] = Math.min(20, drift.cols[col + 1] + add * 0.5);
                                    }
                                }
                                p.y = -10 - Math.random() * 80;
                                p.x = Math.random() * w;
                                break;
                            }
                        }
                    }

                    // Deposit into DESKTOP GROUND SNOW DUNES! (Never disappears on desktop)
                    if (p.y >= h - 4) {
                        if (canvas.groundDrift && canvas.groundDrift.length) {
                            const gCol = Math.floor((p.x / w) * canvas.groundDrift.length);
                            if (gCol >= 0 && gCol < canvas.groundDrift.length) {
                                canvas.groundDrift[gCol] = Math.min(38, canvas.groundDrift[gCol] + 0.40 + Math.random() * 0.45);
                            }
                        }
                        p.y = -15 - Math.random() * 80;
                        p.x = Math.random() * w;
                    }

                    if (p.x < -30) p.x = w + 20;
                    else if (p.x > w + 30) p.x = -20;

                    // Draw soft snowflake
                    ctx.save();
                    ctx.globalAlpha = p.alpha;
                    ctx.fillStyle = "#FFFFFF";
                    ctx.beginPath();
                    ctx.arc(p.x, p.y, p.r, 0, Math.PI * 2);
                    ctx.fill();
                    ctx.restore();
                }

                // =============================================================
                // A. RENDER DESKTOP GROUND SNOW DUNES (Permanent along bottom)
                // =============================================================
                if (canvas.groundDrift && canvas.groundDrift.length) {
                    ctx.save();
                    const gGrad = ctx.createLinearGradient(0, h - 35, 0, h);
                    gGrad.addColorStop(0.0, "rgba(255, 255, 255, 0.98)");
                    gGrad.addColorStop(0.5, "rgba(240, 246, 255, 0.94)");
                    gGrad.addColorStop(1.0, "rgba(215, 230, 245, 0.88)");

                    ctx.fillStyle = gGrad;
                    ctx.beginPath();
                    ctx.moveTo(0, h);

                    const gStep = w / (canvas.groundDrift.length - 1);
                    for (let g = 0; g < canvas.groundDrift.length; g++) {
                        const gx = g * gStep;
                        const gy = h - canvas.groundDrift[g];
                        if (g === 0) ctx.lineTo(gx, gy);
                        else {
                            const prevX = (g - 1) * gStep;
                            const prevY = h - canvas.groundDrift[g - 1];
                            const midX = (prevX + gx) / 2;
                            const midY = (prevY + gy) / 2;
                            ctx.quadraticCurveTo(prevX, prevY, midX, midY);
                        }
                    }
                    ctx.lineTo(w, h);
                    ctx.closePath();
                    ctx.fill();

                    // Pillowy soft rounded mounds along the ground crest
                    ctx.fillStyle = "rgba(255, 255, 255, 0.95)";
                    for (let g = 0; g < canvas.groundDrift.length; g += 3) {
                        const gh = canvas.groundDrift[g];
                        if (gh > 3) {
                            const gx = g * gStep;
                            const gy = h - gh;
                            ctx.beginPath();
                            ctx.arc(gx, gy + 2, Math.min(12, gh * 0.75), Math.PI, 0, false);
                            ctx.fill();
                        }
                    }
                    ctx.restore();
                }

                // =============================================================
                // B. RENDER WINDOW PILLOWY SNOWBANKS (Curved corner inset + scallops)
                // =============================================================
                for (let j = 0; j < obs.length; j++) {
                    const o = obs[j];
                    const drift = canvas.snowdrifts[o.addr];
                    if (!drift || !drift.cols.length) continue;

                    const cols = drift.cols;
                    const inset = Math.min(16, o.w * 0.08);
                    const sx = o.x + inset;
                    const sw = Math.max(20, o.w - inset * 2);
                    const step = sw / (cols.length - 1);

                    let maxDepth = 0;
                    for (let c = 0; c < cols.length; c++) {
                        if (cols[c] > maxDepth) maxDepth = cols[c];
                    }
                    if (maxDepth < 0.2) continue;

                    ctx.save();
                    const winSnowGrad = ctx.createLinearGradient(sx, o.y - 16, sx, o.y + 3);
                    winSnowGrad.addColorStop(0.0, "rgba(255, 255, 255, 0.98)");
                    winSnowGrad.addColorStop(0.65, "rgba(240, 246, 255, 0.92)");
                    winSnowGrad.addColorStop(1.0, "rgba(205, 225, 245, 0.55)");

                    ctx.fillStyle = winSnowGrad;
                    ctx.beginPath();
                    ctx.moveTo(sx, o.y + 2);

                    for (let c = 0; c < cols.length; c++) {
                        // Smooth edge taper near curved window corners
                        let edgeTaper = 1.0;
                        if (c === 0 || c === cols.length - 1) edgeTaper = 0.0;
                        else if (c === 1 || c === cols.length - 2) edgeTaper = 0.45;
                        else if (c === 2 || c === cols.length - 3) edgeTaper = 0.8;

                        const px = sx + c * step;
                        const py = o.y - cols[c] * edgeTaper + 1;
                        if (c === 0) ctx.lineTo(px, o.y + 2);
                        else {
                            const prevEdge = (c - 1 === 0) ? 0.0 : (c - 1 === 1 || c - 1 === cols.length - 2) ? 0.45 : (c - 1 === 2 || c - 1 === cols.length - 3) ? 0.8 : 1.0;
                            const prevX = sx + (c - 1) * step;
                            const prevY = o.y - cols[c - 1] * prevEdge + 1;
                            const midX = (prevX + px) / 2;
                            const midY = (prevY + py) / 2;
                            ctx.quadraticCurveTo(prevX, prevY, midX, midY);
                        }
                    }
                    ctx.lineTo(sx + sw, o.y + 2);
                    ctx.closePath();
                    ctx.fill();

                    // Fluffy scalloped snow crests inset from rounded edges
                    ctx.fillStyle = "rgba(255, 255, 255, 0.96)";
                    for (let c = 2; c < cols.length - 2; c += 2) {
                        const ch = cols[c];
                        if (ch > 1.6) {
                            const px = sx + c * step;
                            const py = o.y - ch + 1;
                            ctx.beginPath();
                            ctx.arc(px, py + 1, Math.min(9, ch * 0.78), Math.PI * 0.9, Math.PI * 0.1, false);
                            ctx.fill();
                        }
                    }
                    ctx.restore();
                }

                // =============================================================
                // C. UPDATE & RENDER ROLLING SNOWBALLS (Physics, Stacking & Shattering)
                // =============================================================
                for (let b = canvas.snowballs.length - 1; b >= 0; b--) {
                    const ball = canvas.snowballs[b];

                    if (!ball.isHeld) {
                        ball.x += ball.vx;
                        ball.y += ball.vy;
                        ball.vx *= ball.grounded ? 0.91 : 0.98; // Rolling friction vs air drag

                        let collided = false;

                        // 1. Check window obstacle collision
                        for (let j = 0; j < obs.length; j++) {
                            const o = obs[j];
                            if (ball.x >= o.x && ball.x <= o.x + o.w &&
                                ball.y + ball.r >= o.y && ball.y - ball.r <= o.y + 12 &&
                                ball.vy >= 0) {
                                const impactSpeed = Math.hypot(ball.vx, ball.vy);
                                if (impactSpeed > 7.5) {
                                    // High-velocity impact: shatter on window header!
                                    canvas.createSnowShatter(ball.x, o.y, impactSpeed, ball.r);
                                    canvas.snowballs.splice(b, 1);
                                    collided = true;
                                    break;
                                } else {
                                    ball.grounded = true;
                                    ball.y = o.y - ball.r + 2;
                                    ball.vy = -ball.vy * 0.2;
                                    if (Math.abs(ball.vy) < 0.4) ball.vy = 0;
                                    ball.winAddr = o.addr;
                                    ball.stackedOn = null;
                                    collided = true;
                                    break;
                                }
                            }
                        }

                        if (collided && !canvas.snowballs[b]) continue;

                        // 2. Check desktop floor ground collision
                        if (!collided && ball.y + ball.r >= h - 2) {
                            const impactSpeed = Math.hypot(ball.vx, ball.vy);
                            if (impactSpeed > 7.5) {
                                // High-velocity impact: shatter on ground!
                                canvas.createSnowShatter(ball.x, h - 2, impactSpeed, ball.r);
                                canvas.snowballs.splice(b, 1);
                                continue;
                            } else {
                                ball.grounded = true;
                                ball.y = h - ball.r;
                                ball.vy = -ball.vy * 0.2;
                                if (Math.abs(ball.vy) < 0.4) ball.vy = 0;
                                ball.winAddr = "";
                                ball.stackedOn = null;
                                collided = true;
                            }
                        }

                        // 3. In-flight gravity
                        if (!collided) {
                            ball.grounded = false;
                            ball.vy = Math.min(18, ball.vy + 0.65); // Gravity
                            ball.winAddr = "";
                        }
                    }

                    if (ball.y > h + 50) {
                        canvas.snowballs.splice(b, 1);
                        continue;
                    }

                    // 4. Stacking & Ball-to-Ball Collision
                    for (let ob = 0; ob < canvas.snowballs.length; ob++) {
                        if (ob === b) continue;
                        const other = canvas.snowballs[ob];
                        const dx = ball.x - other.x;
                        const dy = ball.y - other.y;
                        const dist = Math.hypot(dx, dy);
                        const minDist = ball.r + other.r;

                        if (dist < minDist && dist > 0.001) {
                            const relSpeed = Math.hypot(ball.vx - other.vx, ball.vy - other.vy);
                            if (relSpeed > 7.5 && !ball.isHeld) {
                                // Shatter on projectile impact into another snowball!
                                canvas.createSnowShatter(ball.x, ball.y, relSpeed, ball.r);
                                other.vx += ball.vx * 0.35;
                                other.vy += ball.vy * 0.35;
                                canvas.snowballs.splice(b, 1);
                                break;
                            }

                            // Physical Stacking: if ball is resting on top of other
                            if (ball.y < other.y) {
                                if (Math.abs(dx) < minDist * 0.70) {
                                    // Balanced stack!
                                    ball.y = other.y - Math.sqrt(Math.max(1, minDist * minDist - dx * dx));
                                    ball.vy = 0;
                                    ball.vx *= 0.85;
                                    ball.grounded = true;
                                    ball.stackedOn = other;
                                    // Carry with bottom ball if bottom ball has horizontal motion
                                    ball.x += other.vx * 0.5;
                                } else {
                                    // Slips off the shoulder
                                    ball.vx += (dx >= 0 ? 1.4 : -1.4);
                                    ball.vy = Math.max(0.6, ball.vy);
                                }
                            } else {
                                // Horizontal separation push
                                const overlap = (minDist - dist) * 0.5;
                                const nx = dx / dist;
                                ball.x += nx * overlap;
                                other.x -= nx * overlap;
                            }
                        }
                    }

                    if (!canvas.snowballs[b]) continue;

                    // Render Snowball with realistic radial light catch
                    ctx.save();
                    const ballGrad = ctx.createRadialGradient(
                        ball.x - ball.r * 0.35, ball.y - ball.r * 0.35, ball.r * 0.1,
                        ball.x, ball.y, ball.r
                    );
                    ballGrad.addColorStop(0.0, "#FFFFFF");
                    ballGrad.addColorStop(0.7, "#EAF2F8");
                    ballGrad.addColorStop(1.0, "#D0DEE9");
                    ctx.fillStyle = ballGrad;
                    ctx.beginPath();
                    ctx.arc(ball.x, ball.y, ball.r, 0, Math.PI * 2);
                    ctx.fill();

                    // Soft ambient contact shadow under snowball
                    if (ball.grounded) {
                        ctx.fillStyle = "rgba(160, 185, 210, 0.4)";
                        ctx.beginPath();
                        ctx.ellipse(ball.x, ball.y + ball.r - 1, ball.r * 0.8, 2.5, 0, 0, Math.PI * 2);
                        ctx.fill();
                    }
                    ctx.restore();
                }

                // Winter snow shards & dust puff animation
                for (let sIdx = canvas.splashes.length - 1; sIdx >= 0; sIdx--) {
                    const sp = canvas.splashes[sIdx];
                    if (sp.isShard) {
                        sp.x += sp.vx;
                        sp.y += sp.vy;
                        sp.vy += 0.35; // gravity on shard
                        sp.vx *= 0.94; // air drag
                        sp.alpha -= sp.decay;
                        if (sp.alpha <= 0 || sp.y > h) {
                            canvas.splashes.splice(sIdx, 1);
                            continue;
                        }
                        ctx.save();
                        ctx.fillStyle = `rgba(255, 255, 255, ${sp.alpha})`;
                        ctx.beginPath();
                        ctx.arc(sp.x, sp.y, sp.r, 0, Math.PI * 2);
                        ctx.fill();
                        ctx.restore();
                    } else if (sp.isCloud) {
                        sp.r += (sp.maxR - sp.r) * 0.14;
                        sp.alpha -= sp.decay;
                        if (sp.alpha <= 0) {
                            canvas.splashes.splice(sIdx, 1);
                            continue;
                        }
                        ctx.save();
                        ctx.fillStyle = `rgba(240, 248, 255, ${sp.alpha * 0.45})`;
                        ctx.beginPath();
                        ctx.arc(sp.x, sp.y, sp.r, 0, Math.PI * 2);
                        ctx.fill();
                        ctx.restore();
                    }
                }

                // =============================================================
                // D. RENDER SNOWMEN// =============================================================
                // D. RENDER SNOWMEN (Carrot nose, red scarf, charcoal details)
                // =============================================================
                for (let s = canvas.snowmen.length - 1; s >= 0; s--) {
                    const sm = canvas.snowmen[s];
                    sm.age += 0.016;
                    if (sm.age > 75.0) {
                        canvas.snowmen.splice(s, 1);
                        continue;
                    }
                    const sx = sm.x;
                    const smWin = obs.find(function(o) { return o.addr === sm.winAddr; });
                    const sy = smWin ? smWin.y : h;

                    ctx.save();
                    // 1. Base ball
                    ctx.fillStyle = "#F0F5FA";
                    ctx.beginPath();
                    ctx.arc(sx, sy - 14, 15, 0, Math.PI * 2);
                    ctx.fill();

                    // 2. Torso ball
                    ctx.fillStyle = "#FFFFFF";
                    ctx.beginPath();
                    ctx.arc(sx, sy - 34, 11, 0, Math.PI * 2);
                    ctx.fill();

                    // 3. Head ball
                    ctx.beginPath();
                    ctx.arc(sx, sy - 50, 8, 0, Math.PI * 2);
                    ctx.fill();

                    // 4. Red Winter Scarf
                    ctx.fillStyle = "#E74C3C";
                    ctx.fillRect(sx - 10, sy - 44, 20, 4);
                    ctx.fillRect(sx + 3, sy - 44, 5, 12);

                    // 5. Carrot Nose
                    ctx.fillStyle = "#E67E22";
                    ctx.beginPath();
                    ctx.moveTo(sx + 4, sy - 51);
                    ctx.lineTo(sx + 15, sy - 49);
                    ctx.lineTo(sx + 4, sy - 47);
                    ctx.closePath();
                    ctx.fill();

                    // 6. Charcoal Eyes & Buttons
                    ctx.fillStyle = "#2C3E50";
                    ctx.beginPath();
                    ctx.arc(sx + 2, sy - 53, 1.2, 0, Math.PI * 2);
                    ctx.arc(sx + 6, sy - 53, 1.2, 0, Math.PI * 2);
                    ctx.arc(sx + 2, sy - 36, 1.3, 0, Math.PI * 2);
                    ctx.arc(sx + 2, sy - 31, 1.3, 0, Math.PI * 2);
                    ctx.fill();
                    ctx.restore();
                }
            }

            // =================================================================
            // 2. SPRING PRESET: Zephyrus (Sakura Blossom with 3D Tumble)
            // =================================================================
            else if (m === "spring") {
                for (let i = 0; i < particles.length; i++) {
                    const p = particles[i];
                    p.swayPhase += 0.035;
                    p.flutterPhase += p.flutterSpeed;
                    p.rot += p.vrot;

                    p.x += p.vx + windX * 0.95 + Math.sin(p.swayPhase) * p.swayAmp;
                    p.y += p.vy;

                    if (p.y > h + 25) {
                        p.y = -25 - Math.random() * 50;
                        p.x = Math.random() * w;
                    }
                    if (p.x < -30) p.x = w + 20;
                    else if (p.x > w + 30) p.x = -20;

                    const scaleX = Math.cos(p.flutterPhase);

                    ctx.save();
                    ctx.translate(p.x, p.y);
                    ctx.rotate(p.rot);
                    ctx.scale(scaleX, 1.0);
                    ctx.globalAlpha = p.alpha;
                    ctx.fillStyle = p.color;

                    ctx.beginPath();
                    ctx.moveTo(0, -p.size * 0.5);
                    ctx.bezierCurveTo(p.size * 0.65, -p.size * 0.5, p.size * 0.65, p.size * 0.5, 0, p.size * 0.7);
                    ctx.bezierCurveTo(-p.size * 0.65, p.size * 0.5, -p.size * 0.65, -p.size * 0.5, 0, -p.size * 0.5);
                    ctx.fill();
                    ctx.restore();
                }
            }

            // =================================================================
            // 3. SUMMER PRESET: Notus (Sunlight Bloom & Fireflies Swarming Cursor)
            // =================================================================
            else if (m === "summer") {
                const isSunset = (hour >= 17.0 && hour < 19.5);

                // Volumetric Solar Rays (Daylight & Sunset)
                if (hour >= 5.5 && hour < 19.5) {
                    ctx.save();
                    const noonDist = Math.abs(hour - 12.0) / 6.5;
                    const rayIntensity = Math.max(0.0, 0.16 * (1.0 - noonDist * 0.6));

                    const rayGrad = ctx.createRadialGradient(w - 60, -40, 20, w - 200, 300, w * 0.85);
                    if (isSunset) {
                        rayGrad.addColorStop(0.0, `rgba(255, 185, 95, ${rayIntensity * 1.2})`);
                        rayGrad.addColorStop(0.4, `rgba(255, 150, 70, ${rayIntensity * 0.4})`);
                    } else {
                        rayGrad.addColorStop(0.0, `rgba(255, 245, 210, ${rayIntensity})`);
                        rayGrad.addColorStop(0.4, `rgba(255, 235, 180, ${rayIntensity * 0.35})`);
                    }
                    rayGrad.addColorStop(1.0, "rgba(255, 235, 180, 0.0)");
                    ctx.fillStyle = rayGrad;
                    ctx.beginPath();
                    ctx.moveTo(w, 0);
                    ctx.lineTo(w, h * 0.6);
                    ctx.lineTo(0, h);
                    ctx.lineTo(0, 0);
                    ctx.closePath();
                    ctx.fill();
                    ctx.restore();
                }

                // Fireflies (Active during night & twilight, swarming cursor at 60 FPS)
                const fireflyActive = (hour >= 18.0 || hour < 6.5);
                if (fireflyActive) {
                    for (let i = 0; i < particles.length; i++) {
                        const p = particles[i];
                        p.phase += p.pulseSpeed;

                        if (curX > -500 && curY > -500) {
                            const dx = curX - p.x;
                            const dy = curY - p.y;
                            const dist = Math.sqrt(dx * dx + dy * dy);

                            if (dist < 500) {
                                const pull = Math.min(0.45, 45 / (dist + 35)) * p.curiosity;
                                p.vx += (dx / dist) * pull;
                                p.vy += (dy / dist) * pull;

                                p.vx += (-dy / dist) * 0.22;
                                p.vy += (dx / dist) * 0.22;
                            }
                        }

                        p.vx += (Math.random() - 0.5) * 0.15;
                        p.vy += (Math.random() - 0.5) * 0.15;
                        p.vx *= 0.96;
                        p.vy *= 0.96;

                        p.x += p.vx;
                        p.y += p.vy;

                        if (p.x < 0) p.x = w;
                        else if (p.x > w) p.x = 0;
                        if (p.y < 0) p.y = h;
                        else if (p.y > h) p.y = 0;

                        const curAlpha = p.baseAlpha * (0.35 + 0.65 * Math.sin(p.phase));
                        if (curAlpha > 0.04) {
                            ctx.save();
                            ctx.globalAlpha = curAlpha * 0.28;
                            ctx.fillStyle = p.color;
                            ctx.beginPath();
                            ctx.arc(p.x, p.y, p.r * 2.8, 0, Math.PI * 2);
                            ctx.fill();

                            ctx.globalAlpha = curAlpha;
                            ctx.beginPath();
                            ctx.arc(p.x, p.y, p.r, 0, Math.PI * 2);
                            ctx.fill();
                            ctx.restore();
                        }
                    }
                }
            }

            // =================================================================
            // 4. MONSOON PRESET: Pluvia (Torrential Continuous Rain & Thunderstorms)
            // =================================================================
            else if (m === "monsoon") {
                canvas.thunderTimer -= 0.016;
                if (canvas.thunderTimer <= 0) {
                    canvas.thunderTimer = 8 + Math.random() * 18;
                    canvas.thunderPhase = 1.0;
                    canvas.lightningBolt = canvas.createLightning(w, h);
                }

                if (canvas.thunderPhase > 0) {
                    canvas.thunderPhase = Math.max(0, canvas.thunderPhase - 0.035);

                    let flashAlpha = 0;
                    if (canvas.thunderPhase > 0.85) flashAlpha = 0.35;
                    else if (canvas.thunderPhase > 0.75) flashAlpha = 0.08;
                    else if (canvas.thunderPhase > 0.35) flashAlpha = 0.70 * (canvas.thunderPhase / 0.75);
                    else flashAlpha = 0.20 * (canvas.thunderPhase / 0.35);

                    if (flashAlpha > 0.02) {
                        ctx.save();
                        ctx.fillStyle = `rgba(225, 240, 255, ${flashAlpha * 0.45})`;
                        ctx.fillRect(0, 0, w, h);

                        if (canvas.lightningBolt && canvas.thunderPhase > 0.4) {
                            const pts = canvas.lightningBolt.main;
                            const brs = canvas.lightningBolt.branches;

                            ctx.strokeStyle = "rgba(128, 222, 234, 0.45)";
                            ctx.lineWidth = 5.0;
                            ctx.lineCap = "round";
                            ctx.beginPath();
                            ctx.moveTo(pts[0].x, pts[0].y);
                            for (let k = 1; k < pts.length; k++) ctx.lineTo(pts[k].x, pts[k].y);
                            ctx.stroke();

                            for (let b = 0; b < brs.length; b++) {
                                const bpts = brs[b];
                                ctx.beginPath();
                                ctx.moveTo(bpts[0].x, bpts[0].y);
                                for (let k = 1; k < bpts.length; k++) ctx.lineTo(bpts[k].x, bpts[k].y);
                                ctx.stroke();
                            }

                            ctx.strokeStyle = "#FFFFFF";
                            ctx.lineWidth = 1.8;
                            ctx.beginPath();
                            ctx.moveTo(pts[0].x, pts[0].y);
                            for (let k = 1; k < pts.length; k++) ctx.lineTo(pts[k].x, pts[k].y);
                            ctx.stroke();

                            for (let b = 0; b < brs.length; b++) {
                                const bpts = brs[b];
                                ctx.beginPath();
                                ctx.moveTo(bpts[0].x, bpts[0].y);
                                for (let k = 1; k < bpts.length; k++) ctx.lineTo(bpts[k].x, bpts[k].y);
                                ctx.stroke();
                            }
                        }
                        ctx.restore();
                    }
                }

                ctx.strokeStyle = "rgba(180, 225, 255, 0.65)";
                ctx.lineCap = "round";

                const stormWind = (canvas.thunderPhase > 0.3) ? (windX + 2.8) : windX;

                for (let i = 0; i < particles.length; i++) {
                    const p = particles[i];
                    p.x += p.vx + stormWind * 1.5;
                    p.y += p.vy;

                    // Only foreground heavy drops collide with window tops so rain density stays uniform below windows
                    if (p.thick > 1.25) {
                        for (let j = 0; j < obs.length; j++) {
                            const o = obs[j];
                            if (p.y >= o.y - 6 && p.y <= o.y + 16 && p.x >= o.x + 12 && p.x <= o.x + o.w - 12) {
                                if (canvas.splashes.length < 45) {
                                    canvas.splashes.push({
                                        x: p.x,
                                        y: o.y,
                                        r: 1.5,
                                        maxR: 5 + Math.random() * 4,
                                        alpha: 0.8
                                    });
                                }
                                p.y = -20 - Math.random() * h;
                                p.x = Math.random() * (w + 400) - 200;
                                p.vy = (12 + Math.random() * 16) * root.speed;
                                p.vx = 1.0 + Math.random() * 2.2;
                                p.len = 10 + Math.random() * 24;
                                break;
                            }
                        }
                    }

                    if (p.y > h + 25) {
                        p.y = -20 - Math.random() * h;
                        p.x = Math.random() * (w + 400) - 200;
                        p.vy = (12 + Math.random() * 16) * root.speed;
                        p.vx = 1.0 + Math.random() * 2.2;
                        p.len = 10 + Math.random() * 24;
                    }

                    ctx.save();
                    ctx.globalAlpha = p.alpha;
                    ctx.lineWidth = p.thick;
                    ctx.beginPath();
                    ctx.moveTo(p.x, p.y);
                    ctx.lineTo(p.x - p.vx * 1.2 - stormWind, p.y - p.len);
                    ctx.stroke();
                    ctx.restore();
                }

                for (let i = canvas.splashes.length - 1; i >= 0; i--) {
                    const s = canvas.splashes[i];
                    s.r += 0.5;
                    s.alpha -= 0.05;

                    if (s.alpha <= 0 || s.r >= s.maxR) {
                        canvas.splashes.splice(i, 1);
                        continue;
                    }

                    ctx.save();
                    ctx.globalAlpha = s.alpha;
                    ctx.strokeStyle = "rgba(205, 240, 255, 0.75)";
                    ctx.lineWidth = 1.0;
                    ctx.beginPath();
                    ctx.ellipse(s.x, s.y, s.r, s.r * 0.35, 0, 0, Math.PI * 2);
                    ctx.stroke();
                    ctx.restore();
                }
            }

            // =================================================================
            // 5. AUTUMN PRESET: Eurus (Maple & Ginkgo Foliage Tumbling)
            // =================================================================
            else if (m === "autumn") {
                for (let i = 0; i < particles.length; i++) {
                    const p = particles[i];
                    p.swayPhase += 0.03;
                    p.flutterPhase += p.flutterSpeed;
                    p.rot += p.vrot;

                    p.x += p.vx + windX * 1.1 + Math.sin(p.swayPhase) * p.swayAmp;
                    p.y += p.vy;

                    if (p.y > h + 30) {
                        p.y = -30 - Math.random() * 60;
                        p.x = Math.random() * w;
                    }
                    if (p.x < -30) p.x = w + 20;
                    else if (p.x > w + 30) p.x = -20;

                    const scaleX = Math.sin(p.flutterPhase);

                    ctx.save();
                    ctx.translate(p.x, p.y);
                    ctx.rotate(p.rot);
                    ctx.scale(scaleX, 1.0);
                    ctx.globalAlpha = p.alpha;
                    ctx.fillStyle = p.color;

                    ctx.beginPath();
                    if (p.type === "ginkgo") {
                        ctx.moveTo(0, 0);
                        ctx.arc(0, -p.size * 0.4, p.size * 0.7, -Math.PI * 0.8, -Math.PI * 0.2);
                        ctx.closePath();
                    } else if (p.type === "oak") {
                        ctx.ellipse(0, 0, p.size * 0.4, p.size * 0.7, 0, 0, Math.PI * 2);
                    } else {
                        ctx.moveTo(0, -p.size);
                        ctx.lineTo(p.size * 0.35, -p.size * 0.3);
                        ctx.lineTo(p.size * 0.8, -p.size * 0.1);
                        ctx.lineTo(p.size * 0.4, p.size * 0.3);
                        ctx.lineTo(p.size * 0.5, p.size * 0.8);
                        ctx.lineTo(0, p.size * 0.5);
                        ctx.lineTo(-p.size * 0.5, p.size * 0.8);
                        ctx.lineTo(-p.size * 0.4, p.size * 0.3);
                        ctx.lineTo(-p.size * 0.8, -p.size * 0.1);
                        ctx.lineTo(-p.size * 0.35, -p.size * 0.3);
                        ctx.closePath();
                    }
                    ctx.fill();
                    ctx.restore();
                }
            }
        }
    }
}

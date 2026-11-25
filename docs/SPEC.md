---
aliases:
  - Anemoi
tags:
  - project
  - status/active
  - domain/desktop-experience
  - domain/systems-infrastructure
created: 2026-11-25 18:55:00
modified: 2026-11-25 18:55:00
---

# Project Anemoi

> **Etymology & Mythology:** *Anemoi* (Ἄνεμοι) — In Greek antiquity, the Anemoi were the divine wind gods personifying the four cardinal directions and the changing seasonal tides of the natural world: **Boreas** (the biting North wind of Winter), **Zephyrus** (the gentle West wind of Spring), **Notus** (the sweltering South wind of Summer), and **Eurus** (the turbulent East wind of Autumn). As the breath of the seasons, Project Anemoi is a cross-platform, window-aware atmospheric physics engine designed to bring interactive desktop climates, natural particle drift, and seasonal illumination into modern workspaces.

---

## 1. Executive Summary & Vision

* **Project Name:** Project Anemoi (Anemoi)
* **Inspiration:** [[yike-shi/WINTER_IS_COMING]] (Single-file Swift snowfall simulation for macOS by Yike Shi).
* **Core Concept:** Evolve desktop particle toys from static, single-season novelties into an intelligent, window-aware atmospheric engine covering all four seasons and monsoonal weather.
* **Core Idea:** `Live Weather / Calendar Telemetry` $\rightarrow$ `Multi-Layer Particle & Lighting Engine` $\rightarrow$ `Window-Aware Collision & Dynamic Aerodynamics` $\rightarrow$ `Unified Desktop Integration`.
* **Signature Experience:** Atmospheric particles don't simply float over a static screen. They land and accumulate on active application titlebars and the Dock, flutter away with physical aerodynamic wakes when windows are moved, and interact organically with cursor gestures.

---

## 2. The Five Seasonal Expressions (The Anemoi Matrix)

Project Anemoi models the full spectrum of temperate and subtropical climate rhythms across five dedicated presets:

### 2.1 ❄️ Winter (Boreas — The North Wind)
* **Particle Dynamics:** Three distinct depth layers of snowflakes (near, mid, far) drifting with horizontal wind shear and soft turbulence.
* **Window Collision & Accumulation:** Flakes settle naturally across the top edges of open windows and the Dock shelf, gradually forming powdery snowdrifts.
* **Displacement Physics ("Whoosh"):** Dragging an application window imparts velocity to accumulated snow, sending it flying off the trailing edge in proportion to window speed.
* **Interactive Play:** 
  * Rolling snowballs by moving the pointer horizontally across snowdrifts.
  * Carrying and stacking three snowballs to erect a desktop snowman (complete with carrot nose and crimson scarf).
  * Optional toggleable fairy lights strung across active window headers.

### 2.2 🌸 Spring (Zephyrus — The West Wind)
* **Particle Dynamics:** Cherry blossom (*sakura*) petals drifting in gentle, oscillating 3D rotational tumbles (*harafubuki* / petal storm).
* **Weight & Aerodynamics:** High surface-area-to-mass ratio; petals flutter gracefully in slow laminar currents rather than plunging downwards.
* **Window Interaction:** Petals collect delicately along window borders. Moving a window creates a gentle updraft that lifts resting petals back into the breeze.
* **Cursor Displacement:** Brushing the mouse pointer across settling petals parts them with a smooth fluid displacement vector.

### 2.3 ☀️ Summer (Notus — The South Wind)
* **Daytime Expression (Solar Rays & Thermal Caustics):**
  * Volumetric light bloom / god rays cast dynamically from the screen corner, mapped directly to solar azimuth and elevation.
  * Subtle chromatic aberration and caustic light reflections catching the specular top-edges of frosted acrylic windows.
  * Faint heat-haze shimmer along prominent window borders during peak noon hours.
* **Twilight / Night Expression (Hotaru / Fireflies):**
  * Automatic transition at sunset to drifting bioluminescent fireflies.
  * Organic sine-wave luminescence pulsing at randomized, out-of-phase intervals.
  * Brownian motion drifting with gentle curiosity toward resting windows and cursor hover zones.

### 2.4 🍂 Autumn (Eurus — The East Wind)
* **Particle Dynamics:** Japanese maple (*momiji*), fan-shaped golden ginkgo, and russet oak leaves tumbling with dual-axis pitch and yaw rotation.
* **Aerodynamic Flutter:** Pendulum-like swaying arcs that simulate turbulent air resistance.
* **Accumulation & Wind Wakes:** Leaves stack and nest in the corners and headers of application windows. Fast window movements generate a localized vortex that sweeps leaf piles up into a swirling gust.

### 2.5 🌧️ Monsoon (Pluvia — The Torrential Rain)
* **Particle Dynamics:** High-velocity angled rain streaks with dynamic wind shear and motion blur.
* **Window Splashes:** Droplets striking window titlebars or the Dock shelf detonate into expanding micro-elliptic splash ripples.
* **Frosted Glass Synergy:** Occasional condensation droplets form and slide down the vertical borders of active windows before evaporating.
* **Atmospheric Drama:** Rare, subtle ambient lightning flashes (a brief 40ms desktop luminance bloom) during thunderstorm weather conditions.

---

## 3. Reference Implementation: Hal / Daedalus Native

The reference build of Anemoi is engineered specifically for **Hal** (ASUS Vivobook 16X) as an integrated component of **Project Daedalus** and its **Liquid Frosted Acrylic (`glass`)** macOS rice.

### 3.1 Hardware Baseline & Resource Targets

| Parameter | Specification | Constraint / Performance Target |
| :--- | :--- | :--- |
| **Target Machine** | [[Asus Vivobook 16X|ASUS Vivobook 16X]] (`Hal`) | AMD Ryzen 7 5800HS, 16 GB DDR4, Radeon Vega iGPU |
| **Display Panel** | 16.0" 16:10 WUXGA (`1920x1200 @ 60Hz`) | High-density canvas rendering |
| **Compositor & Shell** | Hyprland 0.57+ (Wayland) & QuickShell (Qt 6.12) | Hardware-accelerated Qt Quick Scene Graph |
| **Particle Budget** | 150 – 400 active entities | Render execution time < 2.0 ms / frame (< 3% CPU/iGPU) |
| **Idle Overhead** | Layer unmapped on Wayland when toggled OFF | **0.0% CPU / 0.0% GPU** draw when inactive |

### 3.2 Architectural Integration

```
daedalus/config/quickshell/glass/
├── atmosphere/
│   ├── AtmosphereOverlay.qml   # Fullscreen PanelWindow on WlrLayer.Overlay (click-through)
│   ├── ParticleEngine.qml      # Unified particle updater (gravity, drag, wind, life)
│   ├── GlareShader.qml         # Hardware-accelerated summer god rays & bloom
│   └── presets/
│       ├── Winter.qml          # Snowflakes, drifts, snowball physics
│       ├── Spring.qml          # Sakura petal geometries and oscillating drift
│       ├── Summer.qml          # Solar ray vectors and night firefly emitters
│       ├── Autumn.qml          # Maple/ginkgo leaves with rotational tumble
│       └── Monsoon.qml         # Rain streaks, splash ripples, condensation run-off
```

* **Window Geometry Tracking:** Uses `Quickshell.Hyprland` (`Hyprland.toplevels.values`) to extract real-time bounding boxes `[x, y, width, height]` of all mapped windows on the active workspace.
* **Dock Collision:** Binds directly to the live geometry of `Dock.qml`.
* **State Management:** Stored inside `glass/Theme.qml` under `JsonAdapter` and persisted to `~/.local/state/rice/glass.json`.

### 3.3 Control Center Integration (`quick/Quick.qml`)

Mirrors the tactile design of the `larp` toggle in `eva95`, but elevated into an expandable acrylic tile:

```
┌──────────────────────────────────────┐
│  [ ❄️ ]  Atmosphere                   │  <-- Click tile: Quick Toggle (ON / OFF)
│  Winter (Boreas)              [ ⌵ ]  │  <-- Click chevron: Expand Mode Picker
└──────────────────────────────────────┘
   │
   ▼ (Inline Sub-Menu Picker)
   ├── 🌐 Live Sync (Follows Weather.qml / Open-Meteo)
   ├── 📅 Calendar Auto (Follows Astronomical Season)
   ├── ❄️ Winter (Snow, Drifts & Snowmen)
   ├── 🌸 Spring (Sakura Petal Blizzard)
   ├── ☀️ Summer (Solar Rays & Twilight Fireflies)
   ├── 🌧️ Monsoon (Rain Streaks & Splashes)
   └── 🍂 Autumn (Falling Foliage & Gusts)
   ─── Density: [ ────●──── ]   Speed: [ ───●───── ]
```

* **Live Weather Sync:** Directly taps into `daedalus/config/quickshell/glass/services/Weather.qml`. If `Weather.now.rain > 0`, Anemoi automatically commands Monsoon mode with real-time wind speed (`now.wind`) and direction (`now.windDir`).

---

## 4. Cross-Platform Phased Roadmap & Strategic Evaluation

The planned multi-stage rollout follows a clear progression from fast prototyping on your custom setup to broad platform accessibility:

```
Phase 1: Hal / Daedalus Native ──▶ Phase 2: macOS Native ──▶ Phase 3: Windows 11 ──▶ Phase 4: Universal Arch/Linux
(Arch + Hyprland + QuickShell)     (Swift + AppKit/Metal)     (C# / WinUI 3 / D2D)     (Rust / wlroots layer-shell)
```

### Strategic Evaluation of the Proposed Order

#### Phase 1: Hal / Daedalus Native (Arch + Hyprland + QuickShell)
* **Rating:** ⭐⭐⭐⭐⭐ **(Ideal starting point)**
* **Why it's right:** You have zero friction. QuickShell provides the transparent overlay (`PanelWindow`), live window coordinates (`Hyprland.toplevels`), Dock coordinates, and Control Center UI out of the box. You can prototype, tune particle physics, and experience the seasonal aesthetics within days rather than months.
* **Risk:** None. Sandboxed entirely inside your existing desktop repository.

#### Phase 2: macOS Native (Swift + Cocoa/AppKit + Metal)
* **Rating:** ⭐⭐⭐⭐⭐ **(Natural second step)**
* **Why it's right:** The original project (`yike-shi/WINTER_IS_COMING`) provides working open-source code for window polling (`CGWindowListCopyWindowInfo`) and AppKit overlay architecture. You do not have to build the macOS scaffolding from scratch—you can fork or re-architect the Swift implementation into Anemoi, adding the additional four seasons, petal/leaf math, and a native macOS menu bar status item.
* **Key Challenge:** Apple Silicon efficiency, Sandboxing permissions for Accessibility APIs (required to inspect window titles/Dock bounds).

#### Phase 3: Windows 11 (C# / WinUI 3 + Direct2D / Windows App SDK)
* **Rating:** ⭐⭐⭐⭐☆ **(High value, manageable complexity)**
* **Why it's right:** Windows has clean, well-documented Win32 APIs for global window inspection (`EnumWindows`, `GetWindowRect`, `DwmGetWindowAttribute`) and transparent click-through layered windows (`WS_EX_LAYERED | WS_EX_TRANSPARENT`). Direct2D or WinUI 3 canvas allows high-framerate rendering with minimal CPU overhead.
* **Key Challenge:** Windows 11 rounded corner shadows, multi-monitor DPI scaling variance, and taskbar auto-hide quirks.

#### Phase 4: Universal Arch & Linux Ecosystem
* **Rating:** ⭐⭐⭐☆☆ **(Great vision, highest fragmentation)**
* **Why placing this last is brilliant:** Unlike macOS and Windows where a single window server manages everything, the broader Linux desktop is heavily fragmented:
  * **Wayland Security Isolation:** Standard Wayland intentionally forbids arbitrary client applications from querying the positions of other windows.
  * **Compositor Fragmentation:** Hyprland uses its own IPC (`hyprctl`), Sway uses `i3-ipc`, GNOME requires a JavaScript GNOME Shell Extension, and KDE Plasma requires a KWin Script or C++ effect.
  * **X11 vs Wayland:** Legacy X11 (`_NET_CLIENT_LIST`) is straightforward, but modern Linux is moving exclusively to Wayland.
  * **Verdict:** Packaging Anemoi as a standalone Rust/C++ daemon with plugins for different compositors is a major undertaking. Doing it last—after the physics and designs are proven—is the correct engineering strategy.

---

## 5. Technical Comparison Across Platforms

| Feature | Phase 1: Daedalus (Arch) | Phase 2: macOS | Phase 3: Windows 11 | Phase 4: Universal Linux |
| :--- | :--- | :--- | :--- | :--- |
| **Language** | QML (Qt 6) + JavaScript | Swift 6 | C# or Rust | Rust or C++ |
| **Window Query** | `Quickshell.Hyprland` | `CoreGraphics` Window Server | `EnumWindows` / DWM API | `wlr-foreign-toplevel` / DBus |
| **Overlay System** | `wlr-layer-shell` (`Overlay`) | `NSWindow` (`.floating`) | Layered Window (`WS_EX_LAYERED`) | `wlr-layer-shell` or X11 Overlay |
| **Render Engine** | Qt Quick Scene Graph / Shaders | Metal / CoreAnimation | Direct2D / WinUI 3 Canvas | Skia / Cairo / WGPU |
| **Click-Through** | `mask: Region {}` | `ignoresMouseEvents = true` | `WS_EX_TRANSPARENT` | Wayland input region (`wl_region`) |
| **Config UI** | Control Center (`Quick.qml`) | Menu Bar Extra / SwiftUI | System Tray / WinUI 3 Flyout | Rofi / Bar Tray Applet |

---

## 6. Action Items & Milestones

- [x] **M1 (Daedalus Reference):** Implement `Theme.state.anemoi` in [glass/Theme.qml](file:///home/utki/daedalus/config/quickshell/glass/Theme.qml) and build the toggle tile in [glass/quick/Quick.qml](file:///home/utki/daedalus/config/quickshell/glass/quick/Quick.qml).
- [x] **M2 (Core Particle Canvas):** Build `AtmosphereOverlay.qml` with dual-layer winter snow drifting at 60 FPS on 1920x1200 panel.
- [x] **M3 (Window Edge Stacking):** Connect `Hyprland.toplevels` coordinates to register collision atop active application windows.
- [x] **M4 (Spring & Autumn):** Implement rotational math for fluttering sakura petals and tumbling autumn leaves.
- [x] **M5 (Monsoon & Rain):** Implement rain streaks, titlebar splash ripples, and live integration with `Weather.qml`.
- [x] **M6 (Summer Shaders):** Implement top-corner solar bloom and nighttime fireflies.
- [ ] **M7 (macOS Port):** Fork `WINTER_IS_COMING` Swift baseline, refactor for multi-season presets, and build a native macOS menu bar companion.

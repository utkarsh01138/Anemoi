# Project Anemoi (Ἄνεμοι)

> **Cross-Platform, Window-Aware Atmospheric Physics & Desktop Climate Engine.**

Inspired by [yike-shi/WINTER_IS_COMING](https://github.com/yike-shi/WINTER_IS_COMING), Anemoi expands desktop particle toys into a dynamic, all-season climate simulation supporting **Winter**, **Spring**, **Summer**, **Monsoon**, and **Autumn**.

---

## The Seasonal Matrix

* ❄️ **Winter (Boreas):** Multi-layered snowfall, organic pillowy snowbanks on window headers, permanent rolling desktop ground dunes, window "whoosh" velocity displacement, interactive click-and-hold snowball rolling, gravity fall, stacking, impact-shattering, and snowmen building.
* 🌸 **Spring (Zephyrus):** Sakura cherry blossom petal blizzard with 3D fluttering perspective and tumbling aerodynamics.
* ☀️ **Summer (Notus):** Volumetric solar ray bloom at high noon, warm sunset golden hour, and twilight bioluminescent fireflies (*Hotaru*) that smoothly swarm and orbit the cursor.
* 🌧️ **Monsoon (Pluvia):** Torrential angled rain streaks, window titlebar splash ripples, and procedural multi-stage thunderstorms with branching lightning bolts.
* 🍂 **Autumn (Eurus):** Japanese maple (*momiji*) and golden ginkgo foliage tumbling with aerodynamic drag and pendulum sway.

---

## Repository Structure

```
Anemoi/
├── docs/
│   └── SPEC.md               # Architecture specification and design document
├── platforms/
│   ├── quickshell/           # Reference implementation for Arch Linux + Hyprland + QuickShell
│   │   ├── AnemoiOverlay.qml # Core 60 FPS particle simulation & physics engine
│   │   └── AnemoiPicker.qml  # Acrylic Control Center seasonal & time-of-day slider UI
│   ├── macos/                # Phase 2: Native Swift 6 + Cocoa/AppKit + Metal
│   ├── windows/              # Phase 3: C# / WinUI 3 + Direct2D / Windows App SDK
│   └── linux/                # Phase 4: Universal Wayland / X11 layer-shell daemon
└── README.md
```

---

## Modes: Ambient vs. Interactive

* **Ambient Mode (`interactive: false`):** 100% click-through, 100% scroll-through. Zero mouse interference. Enjoy scenic snowdrifts, rain, sakura, and fireflies without touching desktop input.
* **Play / Interactive Mode (`interactive: true`):** Enables click-and-hold snowball gathering, rolling, physical stacking, throwing, and impact-shattering.

---

## License

MIT License. Designed with precision for Project Daedalus.

<!-- Performance: 60 FPS locked via concentric geometry rendering -->

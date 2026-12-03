# Xius Threat Meter (`XiusThreatMeter`)

**Xius Threat Meter** is a lightweight, real-time group threat meter and out-of-combat **Ability Threat Estimator** for the **Xius Core** suite featuring class-colored threat bars, pull-aggro warning thresholds, tank threat lead tracking, and automatic visibility modes.

---

## ✨ Key Features

- **Real-Time Group Threat Tracking:** Displays live threat rankings, exact threat values, threat per second (TPS), and percentage-to-pull thresholds across party and raid encounters.
- **Out-of-Combat Ability Threat Estimator:** Calculates and previews projected threat generation for your class abilities and rotations outside of combat so tanks and DPS can plan openers cleanly.
- **Pull-Aggro Thresholds & Alerts:** Highlights melee (`110%`) and ranged (`130%`) aggro pull thresholds with clear visual warning indicators and customizable audio/visual high-threat alerts.
- **Class-Colored Bars & Compact Layout:** Clean, low-overhead dark-mode status bars with class-colored fills, player highlight row, and lockable/resizable positioning.
- **Smart Auto-Visibility Rules:** Automatically shows in combat or while grouped in dungeons and raids, and hides cleanly when solo out of combat.
- **Integrated Xius Core Workspace:** Opens directly inside **Xius Core** (`/xthreat` or `/xius`) with bar styling, scale/row limits, alert thresholds, and a live test mode.

---

## 💬 Slash Commands

Primary command: `/xthreat` *(aliases: *`/xtm`*, *`/xiusthreatmeter`*)*

| Command | Action |
| :--- | :--- |
| `/xthreat` | Open the **Threat Meter** settings page inside Xius Core |
| `/xthreat test` | Toggle sample threat bars for positioning and sizing |
| `/xthreat reset` | Reset meter position and restore default settings |

---

## ⚙️ Settings & Defaults

All settings are managed under **Xius Core -> Threat Meter**:

| Setting | Default | Description |
| :--- | :---: | :--- |
| **Enable Xius Threat Meter** | **On** | Enables live threat tracking and the Threat Meter window |
| **Auto-Show in Combat / Group** | **On** | Shows the meter automatically in combat or party/raid groups |
| **Ability Threat Estimator** | **On** | Displays projected ability threat calculations out of combat |
| **High-Threat Warning Alerts** | **On** | Triggers visual/audio warnings when approaching pull-aggro thresholds |
| **Class-Colored Threat Bars** | **On** | Colors player bars by class with a distinct highlight on your own row |
| **Lock Frame Position** | **Off** | Locks the Threat Meter frame against accidental dragging |

---

## 🧩 More From Xius

- **[Xius Core](https://www.curseforge.com/wow/addons/xius-core)** — Central dark-mode settings hub, Quality of Life automation, Flight Map upgrade, and Account Gold tracker
- **[Xius Debug](https://www.curseforge.com/wow/addons/xius-debug)** (`/xbug`) — Unified Lua error and taint capture viewer
- **[Xius Gear Set](https://www.curseforge.com/wow/addons/xius-gear-set)** (`/xgear`) — Equipment manager, slot flyouts, gear automation, and trinket queue
- **[Xius Instances](https://www.curseforge.com/wow/addons/xius-instances)** (`/xinst`) — Interactive dungeon maps, boss pins, loot viewer, and recommended routes
- **[Xius It's Dead](https://www.curseforge.com/wow/addons/xius-its-dead)** (`/xdead`) — DoT kill prediction overlays on unit frames and nameplates
- **[Xius Kill Streak](https://www.curseforge.com/wow/addons/xius-kill-streak)** (`/xkill`) — Ten-tier escalating PvE/PvP kill streak announcer
- **[Xius Layer Swap](https://www.curseforge.com/wow/addons/xius-layer-swap)** (`/xlayer`) — Open-world layer detection, swap requests, and automated hosting
- **[Xius Marks Bar](https://www.curseforge.com/wow/addons/xius-marks-bar)** (`/xmark`) — Compact raid marking bar, radial mark wheels, and pull timers
- **[Xius Max Graphics](https://www.curseforge.com/wow/addons/xius-max-graphics)** (`/xgfx`) — Tiered graphics presets, color tints, and gathering/quest sparkles
- **[Xius Spell Upgrade](https://www.curseforge.com/wow/addons/xius-spell-upgrade)** (`/xspell`) — Action-bar spell upgrade scanner and one-click upgrade workspace
- **[Xius Threat Meter](https://www.curseforge.com/wow/addons/xius-threat-meter)** (`/xthreat`) — Real-time group threat meter and out-of-combat Ability Threat Estimator
- **[Xius XP/Rep Tracker](https://www.curseforge.com/wow/addons/xius-xp-and-reputation-tracker)** (`/xxp`) — Movable XP, reputation, battleground record, and session telemetry HUD card

---

## 🔗 Community & Support

- **Author:** Xius ([Twitch](https://www.twitch.tv/xiustv) | [GitHub](https://github.com/XiusTV))
- **Community & PUG Hub (StaX):** [StaX Discord](https://discord.gg/staxforever)
- **Source Code & Bug Reports:** [GitHub Issues](https://github.com/XiusTV/XiusThreatMeter/issues)

---

## 🤖 Development & AI Disclosure

Developed and maintained by **Xius** using AI-assisted development tools (Cursor / Grok Build and Google Antigravity) for Lua structuring and UI iteration, with all threat calculations, pull thresholds, and client behaviors verified by the author.

# Xius Threat Meter

> Live group threat bars, an out-of-combat Ability Threat Estimator, and Avoid hazard alerts.

## Overview

**Xius Threat Meter** shows real-time party and raid threat with class-colored bars, pull-threshold warnings, and a compact lockable window. Out of combat, the Ability Threat Estimator previews how much threat your abilities generate so openers are easier to plan.

Settings live inside **Xius Core**. Open them with `/xthreat`, `/xavoid`, or from the `/xius` workspace.

## Features

- **Live group threat** — Rankings, threat values, threat per second (TPS), and percent-to-pull for party and raid
- **Pull thresholds** — Clear melee and ranged aggro thresholds with optional high-threat alerts
- **Ability Threat Estimator** — Out-of-combat breakdown of projected ability threat (`/xthreat abilities`)
- **Class-colored bars** — Compact dark-mode bars with a highlight on your own row
- **Smart visibility** — Auto-show in combat or while grouped; hide cleanly when solo out of combat
- **Target or focus tracking** — Choose which enemy unit the meter follows
- **Movable & lockable** — Drag, resize, lock, and reset the window position
- **Xius Core integration** — Styling, scale, row limits, alerts, and test mode in the shared settings window
- **Avoid hazard alerts** — Audio, screen-edge flash, and a movable badge for avoidable ground effects, cleaves, and environmental damage (`/xavoid`). Pauses automatically while GTFO is enabled.

## Slash Commands

Primary command: `/xthreat` (aliases: `/xtm`, `/threat`)

| Command | Action |
| :--- | :--- |
| `/xthreat` | Open Threat Meter settings in Xius Core |
| `/xthreat show` / `hide` / `toggle` | Show or hide the threat window |
| `/xthreat test` | Toggle sample bars for positioning |
| `/xthreat lock` | Lock or unlock the window |
| `/xthreat target` / `focus` | Track target or focus |
| `/xthreat reset` | Reset window position and size |
| `/xthreat abilities` | Open the Ability Threat Estimator |
| `/xthreat check` | Print why the window may be hidden |
| `/xthreat help` | List commands |
| `/xavoid` | Open Avoid settings on the Threat Meter page |
| `/xavoid test [high\|std\|low\|ff]` | Preview a hazard alert |
| `/xavoid mute` / `unmute` | Silence or restore Avoid alerts |
| `/xavoid log` | Print the recent hazard log |

## Dependencies

Requires **[Xius Core](https://github.com/XiusTV/XiusCore)** (`/xius`).

## Compatibility

Built for **WoW Forever**.

## More from Xius

- **[Xius Core](https://www.curseforge.com/wow/addons/xius-core):** Central configuration hub and QoL suite.
- **[Xius Tooltip](https://www.curseforge.com/wow/addons/xius-tooltip):** Classic unit and item tooltips with Gear Rating, class borders, and docked bars.
- **[Xius XP & Rep Tracker](https://www.curseforge.com/wow/addons/xius-xp-and-reputation-tracker):** Session progress monitoring.
- **[Xius Marks Bar](https://www.curseforge.com/wow/addons/xius-marks-bar):** Compact raid marking.
- **[Xius Max Graphics](https://www.curseforge.com/wow/addons/xius-max-graphics):** Engine optimization tool.
- **[Xius Kill Streak](https://www.curseforge.com/wow/addons/xius-kill-streak):** Combat performance announcements.
- **[Xius It's Dead](https://www.curseforge.com/wow/addons/xius-its-dead):** DoT lethality and TTK tracker.
- **[Xius Gear Set](https://www.curseforge.com/wow/addons/xius-gear-set):** Quick equipment set manager.
- **[Xius Spell Upgrade](https://www.curseforge.com/wow/addons/xius-spell-upgrade):** Action bar spell rank upgrade alerts.
- **[Xius Debug](https://www.curseforge.com/wow/addons/xius-debug):** Developer diagnostic utility.

## Author

**Xius** ([Twitch](https://www.twitch.tv/xiustv) | [GitHub](https://github.com/XiusTV))

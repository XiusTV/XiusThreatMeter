# Xius Threat Meter

> Live group threat bars plus an out-of-combat Ability Threat Estimator.

## Overview

**Xius Threat Meter** shows real-time party and raid threat with class-colored bars, pull-threshold warnings, and a compact lockable window. Out of combat, the Ability Threat Estimator previews how much threat your abilities generate so openers are easier to plan.

Settings live inside **Xius Core**. Open them with `/xthreat` or from the `/xius` workspace.

## Features

- **Live group threat** — Rankings, threat values, threat per second (TPS), and percent-to-pull for party and raid
- **Pull thresholds** — Clear melee and ranged aggro thresholds with optional high-threat alerts
- **Ability Threat Estimator** — Out-of-combat breakdown of projected ability threat (`/xthreat abilities`)
- **Class-colored bars** — Compact dark-mode bars with a highlight on your own row
- **Smart visibility** — Auto-show in combat or while grouped; hide cleanly when solo out of combat
- **Target or focus tracking** — Choose which enemy unit the meter follows
- **Movable & lockable** — Drag, resize, lock, and reset the window position
- **Xius Core integration** — Styling, scale, row limits, alerts, and test mode in the shared settings window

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

## Dependencies

Requires **[Xius Core](https://github.com/XiusTV/XiusCore)** (`/xius`).

## Compatibility

Built for **WoW Forever**.

## Author

**Xius** ([Twitch](https://www.twitch.tv/xiustv) | [GitHub](https://github.com/XiusTV))

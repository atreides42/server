# MafiaRP Character Creation (Helix plugin)

## Install
Copy the `mafiacharcreate` folder to `garrysmod/gamemodes/<your schema>/plugins/` and restart the server.
Helix's bundled **stamina** and **strength** plugins should stay enabled (they power Endurance and Strength).

## What players see
1. **Faction** (Helix default, skipped if only one faction)
2. **Description page:** name (must be first + last), description, age slider, a two-column grid of
   dropdowns (gender, race, nationality, build, eye color, hair color, height), then the model picker.
   Every dropdown must be picked before they can continue.
3. **Stats page:** sliders for Speed, Stamina, Endurance and Strength, sharing one point pool
   (20 points, max 10 per stat by default). A "Points left" counter shows what's unspent.

Players get 3 character slots.

## What the stats do
| Stat | Effect | Source |
|---|---|---|
| Speed | +1.5% walk and run speed per point | this plugin |
| Stamina | stamina refills 4% faster per point | this plugin (replaces Helix's "Stamina adds run speed") |
| Endurance | stamina drains slower while sprinting | Helix stamina plugin |
| Strength | more punch damage | Helix strength plugin |

## Settings
All in the in-game Helix config menu under **MafiaRP Characters**: slot count, point pool, per-slider max,
speed and stamina percentages, age range, and the full-name rule.
Dropdown choices live in `sv_options.lua` (server only). Options marked `-- guess` are placeholders.
To add a new dropdown, add its key and label to `ix.mafiaChar.choiceFields` in `sh_vars.lua` and its choices in `sv_options.lua`.

## Server vs client
| File | Runs on | Job |
|---|---|---|
| `sv_options.lua` | server | dropdown choices, sent to players as data when they join |
| `sv_validation.lua` | server | every check (name, age, dropdowns, stat points) and saving |
| `sh_vars.lua` | both | registers the character vars; Helix needs them on both sides |
| `sh_plugin.lua` | both | config, plus slot/point limits and the Speed/Stamina effects |
| `cl_menu.lua` | client | draws the fields and sliders, and flags blank fields on the page so players aren't sent back to the start (the server still does the real checks) |

The Speed and Stamina effects stay shared on purpose: GMod predicts movement and Helix predicts the
stamina bar on the client, so server-only versions would make fast characters rubber-band and the bar jump.
The server's result is always the one that counts.

## Using the data in other code
```lua
local char = client:GetCharacter()
char:GetGender()  char:GetRace()  char:GetNationality()  char:GetBuild()
char:GetEyes()    char:GetHair()  char:GetHeight()       char:GetAge()
char:GetAttribute("spd", 0)  -- also "stm", "end", "str"
```
Background fields are visible to every client (good for an /examine command). Stats are only sent to the owner.

## Not tested in-game yet
The Lua parses cleanly and was checked line by line against the current Helix source, but it hasn't been run on a live server.
Things to check first: dropdown text colors against Helix's skin, and whether the description page fits at low resolutions.

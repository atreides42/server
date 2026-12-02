# MafiaRP Character Creation (Helix plugin)

## Install
Copy the `mafiacharcreate` folder to `garrysmod/gamemodes/<your schema>/plugins/` and restart the server.
Helix's bundled **stamina** and **strength** plugins should stay enabled (they power Endurance and Strength).

## What players see
A custom, minimal menu replaces Helix's default one (`derma/cl_charmenu.lua`).

1. **Characters screen:** one card per slot (3 by default). A filled card shows the model, name,
   age, nationality and faction, with **Play** and **Delete** (delete asks to confirm). An empty card
   says **New character**.
2. **New character screen:** one page. Model preview with arrows on the left (with the
   `mafiaoutfit` plugin's heads registered, the arrows pick a face instead of a whole model); on the right a faction
   picker (only if there's more than one), name (first + last), description, age, the background
   dropdowns in two columns, and the stat sliders with a "points left" counter. **Create** at the bottom.
   If the server rejects something, the form stays filled in and the reason shows at the bottom.

Colors follow the shared `mafiaui` plugin (`ix.mafiaUI.colors`) when it's installed, with a matching
fallback built in. Camera framing for the model previews is set by the constants at the top of
`derma/cl_charmenu.lua`.

Note: because the menu is custom, character fields added by other plugins through Helix's
`OnDisplay` won't show on the form. Add them to `cl_charmenu.lua` instead.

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
| `derma/cl_charmenu.lua` | client | the custom menu: draws everything and sends Helix's normal create/choose/delete messages |
| `cl_menu.lua` | client | flags blank fields before sending (the server still does the real checks) |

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

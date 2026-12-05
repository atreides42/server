# Server-side test harness

`tests/run.sh` checks every Lua file's syntax (and for accidental globals), then loads the whole
schema and every plugin into a small mock of Garry's Mod and Helix and plays out each system:
cuffs, jail, bail, rope, wounds, contracts, safes, fronts and laundering, rackets, the numbers
game, the drug trade, families, the bank, phones, news, lockpicks, properties, suppliers, cooking, faction doors, door codes and every timer.

It needs `python3` and `luajit` (`apt install luajit`). It is not the real engine: the mock only
covers what the gamemode uses, so a pass means "no nil errors, wrong names or broken logic in these
flows", not "works in game". Test it in game too.

- `mock.lua`: GMod globals, vectors, timers (`RunTimer`, `Advance`), net messages (`SimNet`), entities, players.
- `ix.lua`: Helix config, admin commands (`Cmd`), the C menu (`Menu`, `Act`, `Answer`), factions, items, inventories, characters, plugin loading.
- `scenarios.lua`, `edge.lua`, `food.lua`, `menus.lua`, `doors.lua`, `whitelist.lua`, `keypad.lua`, `extras.lua`: the flows. Player actions go through the C menu
  with `Act(player, "lineId", field values...)` (it returns "NOTLISTED" when the line wasn't offered) and
  cards are answered with `Answer(player, true|false)`. Add a `T("name", function() ... end)` block for new systems.
VERBOSE=1 tests/run.sh also prints every notification and log line the flows produced.

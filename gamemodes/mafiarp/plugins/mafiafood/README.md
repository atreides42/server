# MafiaRP Food

Suppliers who sell ingredients, stoves to cook on, and a cooking skill that grows with practice.
Courts, shop prices, menus and who sells to whom are roleplay; none of that is scripted. Admin
setup and every tunable number are in the main README.

- **Kitchens.** Properties are the mafiadoors plugin's: groups of doors a faction owns. A stove
  belongs to the property with the nearest door, and members of the faction that owns it cook there.
  Factions a property is shared with get its doors, not its kitchen. Selling the property hands the
  kitchen over with it; deleting the property removes its stoves.
- **Suppliers.** Supplier NPCs sell raw ingredients (flour, canned tomatoes, cheese, pasta, ground
  beef, cold cuts, pork roll, rolls, eggs, potatoes, coffee) at each item's `ITEM.price` times
  `mafiaSupplierPricePercent`%, only to members of a faction that owns a property while `mafiaSupplierOwnersOnly` is on.
- **Cooking.** At a stove (E), pick a recipe whose ingredients you carry and stay at the stove for its
  time. Ingredients are used up even if you burn it. Meals carry a quality (Poor, Plain, Good,
  Excellent) and the cook's name; better meals heal more, and any meal keeps you **well fed** for
  `mafiaFedMinutes` (`mafiaFedRegen` health every 10 seconds).
- **Hunger.** Everyone's stomach empties over `mafiaHungerMinutes` of play (not while downed or
  jailed). Each portion of a meal fills `ITEM.hunger` (25 by default) times its quality; store food
  has its own (`ITEM.hunger` on the deli sandwich and coffee). The HUD says "Hungry" at a quarter and
  "Starving" when empty; starving costs `mafiaStarveDamage` health a minute down to `mafiaStarveFloor`,
  never further, so it can't kill. Set `mafiaHungerMinutes` to 0 to turn it off.
- **Cooking skill.** Every dish gives experience (a quarter for dishes two levels below you, half if
  burnt). Levels: Novice 0, Line Cook 40, Cook 120, Chef 300, Head Chef 700. Recipes need a level, and
  each level burns less (`mafiaCookBurnChance` minus `mafiaCookBurnPerLevel` a level), cooks better
  food and has a `mafiaCookExtraPerLevel`% chance per level of an extra portion. "Your cooking" in the C menu shows your
  skill and what you can make.

## Files
- `sh_recipes.lua`: ingredient order, recipes, skill levels, quality grades (data only).
- `sv_stoves.lua`, `sv_supply.lua`, `sv_cooking.lua`, `sv_hunger.lua`: all the rules, server side.
- `cl_food.lua`: the supplier and stove windows; it only draws what the server sends.
- `items/ingredients`, `items/meals`: one file per item; `ITEM.price` on ingredients is the supplier price.

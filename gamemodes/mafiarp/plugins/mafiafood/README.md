# MafiaRP Food

Properties people own, suppliers who sell them ingredients, stoves to cook on, and a cooking skill
that grows with practice. Courts, shop prices, menus and who sells to whom are roleplay; none of
that is scripted. Admin setup and every tunable number are in the main README. There are no keys
or door locks in this plugin; a separate lock system can check `ix.food.IsOwner`.

- **Properties.** Admins set up properties (see Admin setup). Anyone buys one at its deed sign (E)
  with cash on hand, up to `mafiaPropertyLimit` per character, and sells it back for
  `mafiaPropertySellPercent`%. Only the owner cooks at its stoves. An owner who doesn't play that
  character for `mafiaPropertyInactiveDays` loses it back to the city. "Your properties" in the C menu lists yours.
- **Suppliers.** Supplier NPCs sell raw ingredients (flour, canned tomatoes, cheese, pasta, ground
  beef, cold cuts, pork roll, rolls, eggs, potatoes, coffee) at each item's `ITEM.price` times
  `mafiaSupplierPricePercent`%, only to property owners while `mafiaSupplierOwnersOnly` is on.
- **Cooking.** At a stove (E), pick a recipe whose ingredients you carry and stay at the stove for its
  time. Ingredients are used up even if you burn it. Meals carry a quality (Poor, Plain, Good,
  Excellent) and the cook's name; better meals heal more, and any meal keeps you **well fed** for
  `mafiaFedMinutes` (`mafiaFedRegen` health every 10 seconds).
- **Cooking skill.** Every dish gives experience (a quarter for dishes two levels below you, half if
  burnt). Levels: Novice 0, Line Cook 40, Cook 120, Chef 300, Head Chef 700. Recipes need a level, and
  each level burns less (`mafiaCookBurnChance` minus `mafiaCookBurnPerLevel` a level), cooks better
  food and has a `mafiaCookExtraPerLevel`% chance per level of an extra portion. "Your cooking" in the C menu shows your
  skill and what you can make.

## Files
- `sh_recipes.lua`: ingredient order, recipes, skill levels, quality grades (data only).
- `sv_properties.lua`, `sv_supply.lua`, `sv_cooking.lua`: all the rules, server side.
- `cl_food.lua`: the deed, supplier and stove windows; it only draws what the server sends.
- `items/ingredients`, `items/meals`: one file per item; `ITEM.price` on ingredients is the supplier price.

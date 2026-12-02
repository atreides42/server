# MafiaRP Outfits

Modular heads and clothing. A character picks a head when they're made, then buys clothes at
clothing stores and wears any mix of them: a head from one model, a shirt from a second, pants from
a third, a jacket from a fourth. Parts are cut out of complete player models by `tools/outfit`
(see its README for adding a model).

## For players
- **Character creation:** the arrows under the preview pick a face (filtered by the Gender
  dropdown and faction). The face's own hands come with it.
- **Clothing stores:** E on a clerk. The rack shows only what fits you; hover a line to see it on you,
  Buy puts it in your inventory.
- **Wearing:** Wear / Take off on the item in your inventory, or **C > Clothes**. One item per slot:
  shirt, pants, shoes, jacket, and accessories (hat, glasses, tie or scarf, gloves, watch, other).
  Wearing a second jacket takes the first off. Head and hands never change.
- Worn clothes can't be moved to another inventory; dropping one takes it off first. Empty slots
  show the body type's default (an undershirt, plain trousers) if one is set up.

## For admins
- `/ClothierCreate <name> [line]` puts a clerk where you look; with a line (`tailor`, `budget`...)
  it only sells items tagged with that line. `/ClothierRemove` removes the one you look at. They save themselves.
- Helix's vendor entity can also sell clothing; the items are ordinary Helix items (`outfit_<model>_<part>`).
- `/OutfitList` lists rigs, heads and how many clothing items there are.
- `/OutfitSetHead <character> <head>` turns an existing character (made with a complete model)
  into a dressed one.
- A faction with `FACTION.outfitHeads = false` keeps Helix's complete-model list (for example a
  uniformed faction); heads can be limited to factions with `factions = {...}` in the head's
  `.outfit.json` part.
- Settings (Helix config, **MafiaRP Outfits**): `mafiaOutfitCorpseTime`, `mafiaClothierPricePercent`.

## How it works
- The character's model is an invisible **rig** (skeleton, animations, hitboxes, physics). Each part
  is an `ix_outfit_part` entity the server parents to the player with bonemerge, so the engine
  networks it to everyone and it follows the rig's animation bone for bone. No client decides what
  anyone looks like.
- What someone wears is worked out on the server from their head and the clothing items with
  `equip` set in their inventory (`ix.outfit.Resolve`), and redrawn when that changes. Only the
  parts that changed are swapped.
- Falling over puts the parts on Helix's ragdoll. Dying leaves a dressed server ragdoll (removed
  after `mafiaOutfitCorpseTime`, at most 24 at once) instead of the engine's undressed one.
- First-person arms come from the c_arms the original playermodel addon registered: gloves, then
  jacket, then shirt, then the head's model, else the citizen arms.
- The character menu and the store window draw previews from the look the server saved on the
  character (`outfitLook`); that's the only client code.
- Characters without a head (made before this, or in an opted-out faction) aren't touched.

## Files
| File | Runs on | Job |
|---|---|---|
| `sh_registry.lua` | both | rigs, heads, defaults, slots, clothing items (`ix.outfit.Register*`, documented at the top) |
| `sh_vars.lua` | both | the `head` character var and the creation checks |
| `sv_outfit.lua` | server | resolving looks, dressing players, ragdolls and bodies, hands, admin helpers |
| `sv_store.lua` | server | clothing stores |
| `sv_actions.lua` | server | C menu lines |
| `cl_outfit.lua` | client | dressed previews, the store window |
| `items/base/sh_mafiaclothing.lua` | both | the clothing item base (Wear / Take off) |
| `parts/` | both | generated registrations, one file per source model |

## Not tested in-game yet
Checked in the mock server (`tests/outfit.lua`) and the tool against a made-up model
(`tests/outfit_tool.py`), not with real models in GMod. First things to check: parts line up on the
rig while walking and crouching, the invisible rig really is invisible, previews in the character
menu, and parts hiding in first person.

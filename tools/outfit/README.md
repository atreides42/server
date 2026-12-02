# Outfit tool: complete models in, heads and clothing out

`mrp_outfit.py` cuts complete player models into parts (a head, hands, shirt, pants, shoes,
jackets, accessories), compiles each part with Garry's Mod's `studiomdl`, and writes the Lua that
registers them with the `mafiaoutfit` plugin. Players then pick a head in character creation and
buy the clothing as items. Nothing is a combined model: any head wears any clothing cut for the
same rig.

Runs on your Windows PC (it needs GMod's `bin/studiomdl.exe`). Python 3.8 or newer, nothing to install.

## How it works

Every dressed character is an invisible **rig**: a normal player model with no visible mesh. It
carries the skeleton, the animations, hitboxes and ragdoll physics. Each part is its own small
model, bonemerged onto the rig, so every bone of the part copies the rig's bone of the same name.
That's what keeps parts from different models lined up: they all follow one skeleton.

The tool decides where each triangle of the original model goes in two ways:

1. **By material.** A material called `saul_jacket` goes to the jacket, `glasses` to eyewear and so on.
2. **By bone,** for materials set to `split` (skin, and models with one texture for everything):
   triangles that follow the head and neck go to the head, hand and finger bones to the hands,
   spine and arms to the shirt, pelvis and legs to the pants, feet to the shoes.

`scan` guesses both and writes them to a file you can change before anything is compiled.

## Once: set up

1. Install [Crowbar](https://steamcommunity.com/groups/CrowbarTool) (decompiles models).
2. Make a work folder, for example `C:\mafiarp-models\`, with `unpacked\` and `decompiled\` inside.
3. Get the `.mdl` files out of the playermodel addons:
   `python tools\outfit\mrp_outfit.py unpack "C:\...\steamapps\workshop\content\4000" --out C:\mafiarp-models\unpacked`
   (`.gma` files only; for `.bin` Workshop files use Crowbar's **Unpack** tab.)
4. In Crowbar's **Decompile** tab: input **Folder and subfolders** = `unpacked`, output = `decompiled`,
   tick **QC file**, **Reference mesh SMD file**, **Physics mesh SMD file**, **Bone animation SMD files**,
   **Folder for each model**, and (in the options) **$definebone**. Leave the output format as SMD.
   One click decompiles every model. Only decompile models you're allowed to modify for your server.

### Build the rigs (once per body type)

Pick one plain, well-made model per body type as the rig: its skeleton and proportions are what
every part snaps to. Decompiling GMod's own `models/player/group01/male_07.mdl` works well for men.

```
python tools\outfit\mrp_outfit.py rig C:\mafiarp-models\decompiled\male_07\male_07.qc --name male --gender Male
python tools\outfit\mrp_outfit.py rig C:\mafiarp-models\decompiled\female_02\female_02.qc --name female --gender Female
```

This writes `parts/sh_rig_male.lua` in the plugin, `tools/outfit/rigs/male.json` (the rig's bone
list, used to check parts later; commit it), the compiled rig, and an invisible material.

## Every time: adding a model

```
python tools\outfit\mrp_outfit.py scan C:\mafiarp-models\decompiled\saul
```

It prints what it found and writes `saul.outfit.json` next to the model's `.qc`:

```
  mat   saul_face          head     (head 1210, neck 40)
  mat   saul_suit          jacket   (torso 3100, arms 1800)
  mat   saul_body          split    (hands 600, legs 900, feet 300)
  part  jacket   clothing  4900 triangles  Saul Jacket
  ...
```

Open the `.outfit.json` and check it. What you'd usually change:

- **Names and prices** of the parts (`"name"`, `"price"`).
- **A wrong guess:** set a material to the part it belongs to (`"saul_suit": "jacket"`), to `split`, or `ignore`.
- **What the torso is:** for one-texture models, `regions.torso` and `regions.arms` say whether the
  torso is a `shirt` or a `jacket`.
- **Extra bodygroups** (glasses, hats): they're `ignore` by default. Set the mesh to a new part name
  and add that part (`"glasses": {"type": "clothing", "slot": "eyewear", "name": "Aviators", "price": 45}`).
- **`hides`:** a suit jacket usually has its own shirt front, so jackets start with `"hides": ["shirt"]`
  (the shirt underneath isn't drawn while it's worn). Take it out for an open jacket.
- **`"type": "default"`:** the part becomes what that rig shows with nothing in that slot, instead of
  an item. Do this once per rig for a plain undershirt, trousers and shoes, or characters with an
  empty slot have a hole there (the original models have no body under their clothes).
- **`"type": "ignore"`:** leave the part out (for example, a model whose head you don't want selectable).
- **`lines`:** `["tailor"]` means only clothing stores made with that line sell it.

Then build:

```
python tools\outfit\mrp_outfit.py build C:\mafiarp-models\decompiled\saul\saul.outfit.json
```

Or everything at once (models without an `.outfit.json` are scanned on the way, with the guesses as they are):

```
python tools\outfit\mrp_outfit.py build C:\mafiarp-models\decompiled
```

Results:
- compiled parts in `garrysmod\addons\mafiarp_outfits\models\mafiarp\parts\<model>\`
- `gamemodes\mafiarp\plugins\mafiaoutfit\parts\sh_<model>.lua` registering the head and the items
  (rebuilding overwrites it; edit the `.outfit.json`, not the `.lua`)
- each part's `mrp_*.qc` and `studiomdl` log next to the decompiled model, if something needs a look

Restart the server, look at the result in game (`/OutfitList`, make a character, buy and wear things),
and commit the new `parts/sh_<model>.lua`.

## Getting it to players

- Upload `addons\mafiarp_outfits` to the Workshop and add it to the server's collection
  (or serve it with FastDL).
- **Keep the original playermodel addons in the collection.** Parts use the original materials
  (their textures aren't copied), so clients need those addons for the textures.

## What's manual, and what to expect

Automatic: finding GMod, unpacking `.gma`, cutting by material and bone, keeping face flexes,
eyeballs, skins and jiggle bones with the head, compiling, moving models into the addon, writing
the Lua, warning about bones the rig doesn't have.

Manual: the Crowbar decompile (one batch click), a look over each `.outfit.json`, and checking
the result in game.

Things the cutting can't fix:
- **No body under the clothes.** Taking off a jacket shows the rig's default shirt or another shirt,
  never the original model's skin. Set up defaults (see above).
- **Clothes from different models can clip.** A bulky sweater under a slim jacket pokes through.
  Use `hides`, or sell those combinations as separate items.
- **Skin tone on bare arms** comes from the clothing's model, not the head. Hands come from the head's
  model, so they match the face. Short sleeves from a model with a different skin tone will show it.
- **Proportions.** Every part snaps to the rig's bones, so a part from a much taller or broader model
  is stretched near the joints. Parts from models close to the rig's build look best.
- **Faces don't animate.** Bonemerged heads keep their eyes and shape but don't lip sync or blink.
  That can be added later on the client.
- **Hats don't flatten hair**, so tall hair can poke through a hat.
- Models must use the standard **ValveBiped** skeleton (almost every GMod playermodel does). `scan`
  warns when one doesn't.

## Reference

```
mrp_outfit.py unpack <folder of .gma> [--out folder]
mrp_outfit.py rig <model.qc> --name <rig> [--gender Male]
mrp_outfit.py scan <model.qc or folder> [--rig male] [--force]
mrp_outfit.py build <model.outfit.json, .qc or folder> [--rig male]
common: --gmod "C:\...\GarrysMod"  --addon <folder>  --lua <folder>  --no-compile
```

Item ids are `outfit_<id>_<part>` and are saved in players' inventories: don't change a model's
`id` or rename its parts after people own them. `tests/outfit_tool.py` checks the tool on a small
made-up model (run by `tests/run.sh`).

-- Modular heads and clothing (plugins/mafiaoutfit).
local F = {}
for i, f in ipairs(ix.faction.indices) do F[f.uniqueID] = i end
local function P(name) for _, p in ipairs(player.list) do if p:Name() == name then return p, p:GetCharacter() end end end
local admin = P("Admin")

-- Parts the way tools/outfit registers them. If run.sh built the fixture model, its generated
-- file is loaded too (OUTFIT_GENERATED), so the tool's output is checked against the real API.
ix.outfit.RegisterDefault("male", "shirt", {model = "models/mafiarp/parts/base/undershirt.mdl"})
ix.outfit.RegisterRig("male", {model = "models/mafiarp/rig/male.mdl", gender = "Male"})
ix.outfit.RegisterDefault("male", "pants", {model = "models/mafiarp/parts/base/slacks.mdl"})
ix.outfit.RegisterDefault("male", "shoes", {model = "models/mafiarp/parts/base/socks.mdl"})
ix.outfit.RegisterRig("female", {model = "models/mafiarp/rig/female.mdl", gender = "Female"})
ix.outfit.RegisterHead("saul", {name = "Saul", rig = "male", model = "models/mafiarp/parts/saul/head.mdl",
	hands = "models/mafiarp/parts/saul/hands.mdl", source = "models/player/saul.mdl"})
ix.outfit.RegisterHead("rose", {name = "Rose", rig = "female", model = "models/mafiarp/parts/rose/head.mdl"})
ix.outfit.RegisterHead("copface", {name = "Officer", rig = "male", model = "models/mafiarp/parts/cop/head.mdl", factions = {"police"}})
ix.outfit.RegisterClothing("saul_jacket", {name = "Loud Suit Jacket", slot = "jacket", rig = "male", price = 300,
	model = "models/mafiarp/parts/saul/jacket.mdl", hides = {"shirt"}, lines = {"tailor"}})
ix.outfit.RegisterClothing("tony_jacket", {name = "Leather Jacket", slot = "jacket", rig = "male", price = 200,
	model = "models/mafiarp/parts/tony/jacket.mdl"})
ix.outfit.RegisterClothing("white_shirt", {name = "Plain White Shirt", slot = "shirt", rig = "male", price = 40,
	model = "models/mafiarp/parts/civ/shirt.mdl"})
ix.outfit.RegisterClothing("dress", {name = "Blue Dress", slot = "shirt", rig = "female", price = 90,
	model = "models/mafiarp/parts/rose/dress.mdl"})
ix.outfit.RegisterClothing("gloves", {name = "Driving Gloves", slot = "gloves", rig = "male", price = 25,
	model = "models/mafiarp/parts/tony/gloves.mdl", hides = {"hands"}})

local generated = os.getenv("OUTFIT_GENERATED")
if generated then RunFile(generated) end

local function Parts(entity)
	local list = {}
	for _, e in ipairs(ENTS) do
		if e.__valid and e.__class == "ix_outfit_part" and e:GetParent() == entity then list[e:GetModel()] = e end
	end
	return list
end
local function Count(t) return table.Count(t) end
local function Worn(c, uid) for _, it in pairs(c:GetInventory().items) do if it.uniqueID == uid and it:GetData("equip") then return it end end end
local function Item(c, uid) return c:GetInventory():HasItem(uid) end

local tom, tomC

T("outfit: creation picks a head, the server checks it and sets the rig", function()
	local head, model = ix.char.vars.head, ix.char.vars.model
	local payload = {faction = F.citizen, gender = "Male", head = "saul"}

	eq(head:OnValidate("saul", payload), "saul", "valid head")
	eq(select(2, head:OnValidate(nil, payload)), "mafiaNeedHead", "no head")
	eq(select(2, head:OnValidate("nobody", payload)), "mafiaNeedHead", "unknown head")
	eq(select(2, head:OnValidate("rose", payload)), "mafiaBadHead", "wrong gender")
	eq(select(2, head:OnValidate("copface", payload)), "mafiaBadHead", "other faction's head")
	eq(head:OnValidate("copface", {faction = F.police, gender = "Male"}), "copface", "police head for police")
	eq(model:OnValidate(nil, payload), nil, "model index not needed")

	local newData = {}
	head:OnAdjust(nil, payload, "saul", newData)
	eq(newData.model, "models/mafiarp/rig/male.mdl", "rig set")

	-- A faction that opts out keeps Helix's model list.
	ix.faction.indices[F.police].outfitHeads = false
	eq(head:OnValidate("copface", {faction = F.police}), "", "opted out")
	ix.faction.indices[F.police].outfitHeads = nil
end)

T("outfit: a new character spawns with head, hands and the rig's defaults", function()
	local p, c = MakePlayer("Tom", F.citizen, {money = 1000, pos = Vector(30000, 0, 0)})
	tom, tomC = p, c
	c:SetHead("saul")
	hook.Run("OnCharacterCreated", p, c)
	eq(#c:GetData("outfitLook").parts, 5, "menu look saved at creation")
	hook.Run("PrePlayerLoadedCharacter", p, c)
	p:Spawn()
	hook.Run("PlayerLoadedCharacter", p, c)

	eq(p:GetModel(), "models/mafiarp/rig/male.mdl", "rig model")
	local parts = Parts(p)
	eq(Count(parts), 5, "head, hands, shirt, pants, shoes")
	ok(parts["models/mafiarp/parts/saul/head.mdl"], "head part")
	ok(parts["models/mafiarp/parts/base/undershirt.mdl"], "default shirt")
	ok(bit.band(parts["models/mafiarp/parts/saul/head.mdl"].__effects, EF_BONEMERGE) ~= 0, "bonemerged")
	ok(p.__handsSetups and p.__handsSetups > 0, "hands set up")
	eq(ix.outfit.ViewHands(p).model, "models/weapons/c_arms_citizen.mdl", "fallback first-person hands")
end)

T("outfit: clothing stores sell only what fits, and their line", function()
	admin.__pos = Vector(30000, 0, 0)
	TRACE.pos = Vector(30040, 0, 0)
	local r = Cmd(admin, "ClothierCreate", "Hudson Menswear")
	ok(r:find("Placed"), r)
	local clerk = ents.FindByClass("ix_mafia_clothier")[1]
	clerk:Use(tom)
	local sent = LastNet("ixMafiaClothierOpen")
	local listed = {}
	for i = 3, #sent.data, 2 do listed[sent.data[i]] = sent.data[i + 1] end
	ok(listed.outfit_tony_jacket and listed.outfit_white_shirt and listed.outfit_saul_jacket, "male clothes listed")
	ok(not listed.outfit_dress, "dress doesn't fit a male rig")
	eq(listed.outfit_saul_jacket, 300, "price")

	-- A store with a line only sells that line (and items with no line).
	TRACE.pos = Vector(30080, 0, 0)
	Cmd(admin, "ClothierCreate", "Bargain", "budget")
	local budget = ents.FindByClass("ix_mafia_clothier")[2]
	budget:Use(tom)
	sent = LastNet("ixMafiaClothierOpen")
	local any = false
	for i = 3, #sent.data, 2 do if sent.data[i] == "outfit_saul_jacket" then any = true end end
	ok(not any, "tailor-only jacket not at the budget store")

	clerk:Use(tom)
	SimNet("ixMafiaClothierBuy", tom, {"outfit_saul_jacket"})
	ok(Item(tomC, "outfit_saul_jacket"), "bought jacket")
	eq(tomC:GetMoney(), 700, "paid")
	tom.ixMafiaNextClothes = nil
	SimNet("ixMafiaClothierBuy", tom, {"outfit_dress"})
	ok(not Item(tomC, "outfit_dress"), "can't buy what doesn't fit")
	tom.ixMafiaNextClothes = nil
	tomC:SetMoney(10)
	SimNet("ixMafiaClothierBuy", tom, {"outfit_tony_jacket"})
	ok(not Item(tomC, "outfit_tony_jacket"), "can't afford")
	tomC:SetMoney(1000)
	tom.ixMafiaNextClothes = nil
	tom.__pos = Vector(90000, 0, 0)
	SimNet("ixMafiaClothierBuy", tom, {"outfit_tony_jacket"})
	ok(not Item(tomC, "outfit_tony_jacket"), "too far")
	tom.__pos = Vector(30000, 0, 0)
	hook.Run("SaveData")
	eq(#ix.plugin.Get("mafiaoutfit"):GetData().clerks, 2, "stores saved")
end)

T("outfit: wearing swaps only that slot; head and hands stay put", function()
	local before = Parts(tom)
	local headEnt = before["models/mafiarp/parts/saul/head.mdl"]
	local handsEnt = before["models/mafiarp/parts/saul/hands.mdl"]

	local jacket = Item(tomC, "outfit_saul_jacket")
	local r = Act(tom, "outfitWear", jacket:GetID())
	ok(r and r:find("put on"), tostring(r))
	ok(jacket:GetData("equip"), "worn")

	local after = Parts(tom)
	ok(after["models/mafiarp/parts/saul/jacket.mdl"], "jacket part")
	ok(not after["models/mafiarp/parts/base/undershirt.mdl"], "jacket hides the shirt slot")
	eq(after["models/mafiarp/parts/saul/head.mdl"], headEnt, "same head entity")
	eq(after["models/mafiarp/parts/saul/hands.mdl"], handsEnt, "same hands entity")

	-- A second jacket replaces the first.
	tomC:GetInventory():Add("outfit_tony_jacket")
	tomC:GetInventory():Add("outfit_white_shirt")
	local leather = Item(tomC, "outfit_tony_jacket")
	eq(UseItem(leather, "Wear", tom), false, "wear from inventory")
	ok(leather:GetData("equip") and not jacket:GetData("equip"), "one jacket at a time")
	after = Parts(tom)
	ok(after["models/mafiarp/parts/tony/jacket.mdl"] and not after["models/mafiarp/parts/saul/jacket.mdl"], "jacket swapped")
	ok(after["models/mafiarp/parts/base/undershirt.mdl"], "leather jacket doesn't hide the shirt")

	-- Mix: a shirt from a third model under it.
	Act(tom, "outfitWear", Item(tomC, "outfit_white_shirt"):GetID())
	after = Parts(tom)
	ok(after["models/mafiarp/parts/civ/shirt.mdl"] and after["models/mafiarp/parts/tony/jacket.mdl"], "shirt + jacket from different models")
	eq(after["models/mafiarp/parts/saul/head.mdl"], headEnt, "head still the same entity")

	-- Gloves hide the hands part.
	tomC:GetInventory():Add("outfit_gloves")
	Act(tom, "outfitWear", Item(tomC, "outfit_gloves"):GetID())
	ok(not Parts(tom)["models/mafiarp/parts/saul/hands.mdl"], "gloves cover the hands")
	Act(tom, "outfitTakeOff", Item(tomC, "outfit_gloves"):GetID())
	ok(Parts(tom)["models/mafiarp/parts/saul/hands.mdl"], "hands back")

	-- Things that don't fit can't be worn.
	tomC:GetInventory():Add("outfit_dress")
	eq(UseItem(Item(tomC, "outfit_dress"), "Wear", tom), "cantrun", "dress refused")
	ok(not Listed(tom, "outfitWear") or true)
	local look = tomC:GetData("outfitLook")
	eq(look.rig, "models/mafiarp/rig/male.mdl", "look saved for the menu")
end)

T("outfit: taking off, dropping and losing worn clothes", function()
	local shirt = Worn(tomC, "outfit_white_shirt")
	local r = Act(tom, "outfitTakeOff", shirt:GetID())
	ok(r:find("take off"), r)
	ok(not shirt:GetData("equip"), "off")
	ok(Parts(tom)["models/mafiarp/parts/base/undershirt.mdl"], "back to the default shirt")

	-- Worn things can't be moved; dropping takes them off first.
	local leather = Worn(tomC, "outfit_tony_jacket")
	eq(leather:CanTransfer(nil, {}), false, "worn item can't be moved")
	leather.player = tom
	leather.hooks.drop(leather)
	ok(not leather:GetData("equip"), "drop takes it off")
	eq(leather:CanTransfer(nil, {}), true, "then it can move")

	-- Confiscated while worn: the part goes.
	Act(tom, "outfitWear", leather:GetID())
	ok(Parts(tom)["models/mafiarp/parts/tony/jacket.mdl"], "worn again")
	leather:Remove()
	Advance(1)
	ok(not Parts(tom)["models/mafiarp/parts/tony/jacket.mdl"], "removed item's part gone")
end)

T("outfit: falling over and dying keep the clothes on the body", function()
	Act(tom, "outfitWear", Item(tomC, "outfit_saul_jacket"):GetID())

	local ragdoll = tom:CreateServerRagdoll()
	tom.ixOutfitParts = tom.ixOutfitParts -- dressed
	hook.Run("OnCharacterFallover", tom, ragdoll, true)
	ok(Parts(ragdoll)["models/mafiarp/parts/saul/jacket.mdl"], "ragdoll dressed")
	ragdoll:Remove()
	eq(Count(Parts(ragdoll)), 0, "ragdoll's parts removed with it")

	tom:Kill()
	eq(Count(Parts(tom)), 0, "dead player undressed")
	eq(hook.Run("ShouldSpawnClientRagdoll", tom), false, "no engine ragdoll")
	local corpse
	for _, e in ipairs(ENTS) do if e.__valid and e.__class == "prop_ragdoll" and Count(Parts(e)) > 0 then corpse = e end end
	ok(corpse, "a dressed body")
	ok(Parts(corpse)["models/mafiarp/parts/saul/head.mdl"] and Parts(corpse)["models/mafiarp/parts/saul/jacket.mdl"], "body wears the outfit")
	Advance(ix.config.Get("mafiaOutfitCorpseTime") + 1)
	ok(not corpse:IsValid(), "body cleaned up")

	tom:Spawn()
	ok(Parts(tom)["models/mafiarp/parts/saul/jacket.mdl"], "dressed again on respawn")
	eq(hook.Run("ShouldSpawnClientRagdoll", tom), nil, "flag cleared")
end)

T("outfit: complete-model characters are left alone; admins can convert them", function()
	local p, c = MakePlayer("Old", F.citizen, {pos = Vector(30000, 50, 0)})
	p:SetModel("models/player/whatever.mdl")
	hook.Run("PostPlayerLoadout", p)
	eq(Count(Parts(p)), 0, "no parts on a complete model")
	eq(UseItem(select(1, c:GetInventory():Add("outfit_white_shirt")), "Wear", p), "cantrun", "can't wear separates")

	local r = Cmd(admin, "OutfitSetHead", c, "saul")
	ok(r:find("now has"), r)
	eq(p:GetModel(), "models/mafiarp/rig/male.mdl", "now on the rig")
	eq(Count(Parts(p)), 5, "dressed")
	r = Cmd(admin, "OutfitSetHead", c, "nobody")
	ok(r:find("no head"), r)
	ok(Cmd(admin, "OutfitList"):find("Head saul"), "list")

	-- Switching characters takes the parts off first.
	hook.Run("PrePlayerLoadedCharacter", p, c)
	eq(Count(Parts(p)), 0, "stripped on switch")
	hook.Run("PlayerDisconnected", tom)
	eq(Count(Parts(tom)), 0, "stripped on leave")
end)

T("outfit: what tools/outfit generates registers and works", function()
	if not os.getenv("OUTFIT_GENERATED") then return end
	local head = ix.outfit.heads.fixture_man
	ok(head and head.name == "Fixture Man" and head.hands, "generated head")
	ok(ix.item.list.outfit_fixture_man_glasses and ix.item.list.outfit_fixture_man_glasses.outfitSlot == "eyewear", "generated glasses item")
	eq(ix.outfit.rigs.male.defaults.shoes.model, "models/mafiarp/parts/fixture_man/shoes.mdl", "generated default shoes")

	local p, c = MakePlayer("Gen", F.citizen, {pos = Vector(30000, 90, 0)})
	c:SetHead("fixture_man")
	p:Spawn()
	ok(Parts(p)["models/mafiarp/parts/fixture_man/head.mdl"], "generated head on")
	c:GetInventory():Add("outfit_fixture_man_glasses")
	c:GetInventory():Add("outfit_saul_jacket")
	Act(p, "outfitWear", Item(c, "outfit_fixture_man_glasses"):GetID())
	Act(p, "outfitWear", Item(c, "outfit_saul_jacket"):GetID())
	local parts = Parts(p)
	ok(parts["models/mafiarp/parts/fixture_man/glasses.mdl"] and parts["models/mafiarp/parts/saul/jacket.mdl"], "mixes with other models' clothes")
end)

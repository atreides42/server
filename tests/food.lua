-- Properties, suppliers, stoves and the cooking skill (plugins/mafiafood).
local F = {}
for i, f in ipairs(ix.faction.indices) do F[f.uniqueID] = i end
local function P(name) for _, p in ipairs(player.list) do if p:Name() == name then return p, p:GetCharacter() end end end
local don, donC = P("Don")
local civ, civC = P("Civ")
local goon, goonC = P("Goon")
local admin = P("Admin")
local function reset() for _, p in ipairs(player.list) do p.__notes = {} if not p:Alive() then p:Spawn() end p.ixMafiaBusy = nil p.__lookAway = nil end Advance(2) end
local function Count(c, uid) return c:GetInventory():GetItemCount(uid) end
local function Clear(c) for id in pairs(c:GetInventory().items) do c:GetInventory().items[id] = nil end end

local stove, supplier, kitchen
local base = Vector(20000, 0, 0)

T("food: admin places a stove in a faction's property and a supplier", function()
	reset()
	admin.__pos = base
	-- no property yet: the stove has nothing to link to
	TRACE.pos = base + Vector(60, 30, 0)
	local r = Cmd(admin, "StoveCreate")
	ok(r:find("No property"), r)
	local door = NewEntityPublic("prop_door_rotating")
	door.__door, door.__mapID, door.__pos = true, 7001, base + Vector(40, 0, 0)
	kitchen = ix.mafiaDoors.Set(nil, "Vito's Pizzeria", "citizen", {[7001] = true})
	r = Cmd(admin, "StoveCreate")
	ok(r:find("Vito's Pizzeria"), r)
	stove = ents.FindByClass("ix_mafia_stove")[1]
	ok(stove and stove:GetPropertyID() == kitchen.id, "stove linked")
	TRACE.pos = base + Vector(-60, 0, 0)
	r = Cmd(admin, "SupplierCreate", "Jersey Produce Co.")
	supplier = ents.FindByClass("ix_mafia_supplier")[1]
	ok(supplier and supplier:GetSupplierName() == "Jersey Produce Co.", r)
	-- far from any property door: no link
	TRACE.pos = Vector(-90000, 0, 0) admin.__pos = Vector(-90000, 0, 0)
	r = Cmd(admin, "StoveCreate")
	ok(r:find("No property"), r)
	TRACE.pos = nil
end)

T("food: suppliers only deal with factions that own a property", function()
	reset()
	civ.__pos = base civC:SetMoney(5000) Clear(civC)
	goon.__pos = base
	supplier:Use(goon)
	ok(Has(goon, "wholesale"), Notes(goon))
	ok(not ix.food.CanUse(goonC, kitchen))
	ok(ix.food.CanUse(civC, kitchen), "member of the owning faction")
	supplier:Use(civ)
	local open = LastNet("ixMafiaSupplierOpen")
	ok(open and open.to == civ, "supplier window")
	SimNet("ixMafiaSupplierBuy", civ, {"flour", 2})
	eq(Count(civC, "flour"), 2, "bought flour")
	eq(civC:GetMoney(), 5000 - 8, "flour price")
	Advance(1)
	SimNet("ixMafiaSupplierBuy", civ, {"plutonium", 1}) Advance(1)
	SimNet("ixMafiaSupplierBuy", civ, {"canned_tomatoes", 200}) -- clamped to 10
	eq(Count(civC, "canned_tomatoes"), 10)
	Advance(1)
	civ.__pos = Vector(-99999, 0, 0)
	SimNet("ixMafiaSupplierBuy", civ, {"cheese", 1})
	eq(Count(civC, "cheese"), 0, "too far")
	-- sharing the doors doesn't share the kitchen
	ix.mafiaDoors.SetShared(kitchen, ix.faction.teams.rivals, true)
	ok(not ix.food.CanUse(goonC, kitchen), "guests don't cook")
	ok(not ix.food.HasAnyProperty(goonC), "or buy wholesale")
	ix.mafiaDoors.SetShared(kitchen, ix.faction.teams.rivals, false)
end)

T("food: cooking, quality, burning and skill", function()
	reset()
	civ.__pos = base Clear(civC)
	civC:SetData("mafiaCookXP", nil)
	-- strangers can't use the stove
	stove:Use(goon)
	ok(Has(goon, "isn't your kitchen"), Notes(goon))
	stove:Use(civ)
	ok(LastNet("ixMafiaStoveOpen").to == civ, "stove window")
	-- missing ingredients
	SimNet("ixMafiaStoveAction", civ, {"cook", "pizza"})
	ok(Has(civ, "don't have everything"), Notes(civ))
	-- level-locked
	Advance(1)
	SimNet("ixMafiaStoveAction", civ, {"cook", "ziti"})
	ok(Has(civ, "need to be a Cook"), Notes(civ))
	-- cook a pizza, never burning
	local inv = civC:GetInventory()
	inv:Add("flour", 1) inv:Add("canned_tomatoes", 1) inv:Add("cheese", 1)
	CONFIG.mafiaCookBurnChance = 0
	Advance(1)
	SimNet("ixMafiaStoveAction", civ, {"cook", "pizza"})
	CONFIG.mafiaCookBurnChance = nil
	ok(Count(civC, "pizza") >= 1, "made pizza: " .. Notes(civC.player))
	eq(Count(civC, "flour") + Count(civC, "cheese"), 0, "used up")
	eq(ix.food.GetXP(civC), 5, "xp")
	local pizza = inv:HasItem("pizza")
	eq(pizza:GetData("cook"), "Civ")
	ok(pizza:GetName():find("Pizza Pie"), pizza:GetName())
	-- always burns
	inv:Add("coffee_grounds", 1)
	CONFIG.mafiaCookBurnChance = 1000
	Advance(1)
	SimNet("ixMafiaStoveAction", civ, {"cook", "coffee"})
	CONFIG.mafiaCookBurnChance = nil
	ok(Has(civ, "burnt"), Notes(civ))
	eq(Count(civC, "coffee_grounds"), 0, "burnt ingredients are gone")
	eq(Count(civC, "coffee_cup"), 0)
	-- walking away keeps the ingredients
	inv:Add("coffee_grounds", 1)
	civ.__lookAway = true Advance(1)
	SimNet("ixMafiaStoveAction", civ, {"cook", "coffee"})
	civ.__lookAway = nil
	eq(Count(civC, "coffee_grounds"), 1, "cancel keeps ingredients")
	ok(not civ.ixMafiaBusy and not stove.ixCook, "not stuck busy")
	-- a Chef dish
	Cmd(admin, "CookSetXP", civC, 300)
	inv:Add("canned_tomatoes", 2) inv:Add("ground_beef", 1) inv:Add("cold_cuts", 1) inv:Add("dry_pasta", 1)
	CONFIG.mafiaCookBurnChance = 0
	Advance(1)
	SimNet("ixMafiaStoveAction", civ, {"cook", "gravy"})
	CONFIG.mafiaCookBurnChance = nil
	ok(Count(civC, "sunday_gravy") >= 4, "gravy: " .. Notes(civ))
	Act(civ, "foodSkill")
	ok(Has(civ, "Chef") and Has(civ, "Sunday Gravy"), Notes(civ))
	-- grades cover every score
	eq(ix.food.GradeFor(-500), 1) eq(ix.food.GradeFor(500), #ix.food.grades)
end)

T("food: eating a meal heals and keeps you fed", function()
	reset()
	local inv = civC:GetInventory()
	local meal = inv:Add("spaghetti", 1, {quality = 4, cook = "Civ"})
	civ:SetHealth(40)
	UseItem(meal, "Eat", civ)
	eq(civ:Health(), 40 + math.Round(25 * 1.6), "excellent heals more")
	ok(civ:GetLocalVar("mafiaFed"), "fed")
	RunTimer("ixMafiaFed")
	eq(civ:Health(), 81, "regen")
	-- multi-use pizza
	local pie = inv:Add("pizza", 1, {quality = 2})
	ok(UseItem(pie, "Eat", civ) == false and inv:HasItem("pizza"), "slices left")
	Advance(100000) RunTimer("ixMafiaFed")
	eq(civ:GetLocalVar("mafiaFed"), nil, "wears off")
end)

T("food: saving, loading, a sold kitchen, deleting the property", function()
	reset()
	local plugin = ix.plugin.Get("mafiafood")
	plugin:SaveData()
	for _, class in ipairs({"ix_mafia_stove", "ix_mafia_supplier"}) do for _, e in ipairs(ents.FindByClass(class)) do e:Remove() end end
	plugin:LoadData()
	stove = ents.FindByClass("ix_mafia_stove")[1]
	eq(#ents.FindByClass("ix_mafia_stove"), 1, "stove back")
	eq(#ents.FindByClass("ix_mafia_supplier"), 1, "supplier back")
	eq(stove:GetPropertyID(), kitchen.id, "still linked")
	-- the property changes hands: the new owners cook, the old ones don't
	ix.mafiaDoors.SetFaction(kitchen, ix.faction.teams.rivals)
	civ.__pos = base goon.__pos = base
	stove:Use(civ)
	ok(Has(civ, "isn't your kitchen"), Notes(civ))
	stove:Use(goon)
	eq(LastNet("ixMafiaStoveOpen").to, goon, "new owners cook")
	-- removing a stove, then deleting the property takes the rest
	TRACE.pos = base + Vector(70, 0, 0) admin.__pos = base
	Cmd(admin, "StoveCreate") TRACE.pos = nil
	eq(#ents.FindByClass("ix_mafia_stove"), 2)
	Look(stove) eq(Cmd(admin, "FoodRemove"), "Removed the stove.") Look(nil)
	eq(#ents.FindByClass("ix_mafia_stove"), 1)
	ix.mafiaDoors.Remove(kitchen)
	eq(#ents.FindByClass("ix_mafia_stove"), 0, "stoves go with the property")
	eq(#plugin.stoves, 0)
	-- old saves (stoves on deed signs) load without their stoves
	DATA.mafiafood = {properties = {{id = 1, name = "Old", stoves = {{pos = base, ang = Angle()}}}}, suppliers = {}}
	for _, e in ipairs(ents.FindByClass("ix_mafia_supplier")) do e:Remove() end
	plugin:LoadData()
	eq(#ents.FindByClass("ix_mafia_stove"), 0, "old stoves dropped")
end)

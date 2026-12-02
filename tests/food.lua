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

local deed, stove, supplier, door
local base = Vector(20000, 0, 0)

T("food: admin sets up a property, a door, a stove and a supplier", function()
	reset()
	admin.__pos = base
	TRACE.pos = base + Vector(50, 0, 0)
	local r = Cmd(admin, "PropertyCreate", 2000, "Vito's Pizzeria")
	ok(r:find("Placed the deed"), r)
	deed = ents.FindByClass("ix_mafia_deed")[1]
	ok(deed and deed:GetPropertyName() == "Vito's Pizzeria", "deed")
	door = ents.Create("prop_door_rotating") door.__door = true door.__mapid = 4242 door:SetPos(base + Vector(100, 0, 0))
	Look(door)
	r = Cmd(admin, "PropertyAddDoor")
	ok(r:find("Linked"), r)
	r = Cmd(admin, "PropertyAddDoor")
	ok(r:find("already"), r)
	Look(nil) TRACE.pos = base + Vector(60, 30, 0)
	r = Cmd(admin, "StoveCreate")
	ok(r:find("stove"), r)
	stove = ents.FindByClass("ix_mafia_stove")[1]
	ok(stove, "stove")
	TRACE.pos = base + Vector(-60, 0, 0)
	r = Cmd(admin, "SupplierCreate", "Jersey Produce Co.")
	supplier = ents.FindByClass("ix_mafia_supplier")[1]
	ok(supplier and supplier:GetSupplierName() == "Jersey Produce Co.", r)
	-- far from any deed: no link
	TRACE.pos = Vector(-90000, 0, 0) admin.__pos = Vector(-90000, 0, 0)
	r = Cmd(admin, "StoveCreate")
	ok(r:find("No deed"), r)
	TRACE.pos = nil
	Cmd(admin, "PropertyList")
	ok(Has(admin, "Vito's Pizzeria"), Notes(admin))
end)

T("food: suppliers only deal with property owners; buying a property", function()
	reset()
	civ.__pos = base civC:SetMoney(5000) Clear(civC)
	supplier:Use(civ)
	ok(Has(civ, "wholesale"), Notes(civ))
	ok(not ix.food.CanUse(civC, ix.food.GetProperty(deed:GetPropertyID())))
	-- not her door yet
	eq(hook.Run("CanPlayerAccessDoor", civ, door, 1), nil, "no access before buying")
	deed:Use(civ)
	SimNet("ixMafiaDeedAction", civ, {"buy"})
	eq(civC:GetMoney(), 3000, "paid")
	eq(deed:GetOwnerName(), "Civ")
	ok(hook.Run("CanPlayerAccessDoor", civ, door, 1), "owner can lock")
	eq(hook.Run("CanPlayerAccessDoor", civ, door, 2), nil, "higher levels stay with Helix")
	-- limit 1
	admin.__pos = base + Vector(500, 0, 0) TRACE.pos = base + Vector(500, 0, 0)
	Cmd(admin, "PropertyCreate", 100, "Second Place")
	TRACE.pos = nil
	local second
	for _, d in ipairs(ents.FindByClass("ix_mafia_deed")) do if d:GetPropertyName() == "Second Place" then second = d end end
	civ.__pos = second:GetPos()
	second:Use(civ) Advance(1)
	SimNet("ixMafiaDeedAction", civ, {"buy"})
	ok(Has(civ, "can't own any more"), Notes(civ))
	Look(second) Cmd(admin, "FoodRemove") Look(nil)
	-- now the supplier deals
	civ.__pos = base
	supplier:Use(civ)
	local open = LastNet("ixMafiaSupplierOpen")
	ok(open and open.to == civ, "supplier window")
	SimNet("ixMafiaSupplierBuy", civ, {"flour", 2})
	eq(Count(civC, "flour"), 2, "bought flour")
	eq(civC:GetMoney(), 3000 - 8, "flour price")
	Advance(1)
	SimNet("ixMafiaSupplierBuy", civ, {"plutonium", 1}) Advance(1)
	SimNet("ixMafiaSupplierBuy", civ, {"canned_tomatoes", 200}) -- clamped to 10
	eq(Count(civC, "canned_tomatoes"), 10)
	Advance(1)
	civ.__pos = Vector(-99999, 0, 0)
	SimNet("ixMafiaSupplierBuy", civ, {"cheese", 1})
	eq(Count(civC, "cheese"), 0, "too far")
end)

T("food: keys for others, taking them back", function()
	reset()
	civ.__pos = base goon.__pos = base + Vector(30, 0, 0)
	local property = ix.food.GetProperty(deed:GetPropertyID())
	deed:Use(civ)
	SimNet("ixMafiaDeedAction", civ, {"givekey", goon})
	ok(property.keys[goonC:GetID()], "goon has a key " .. Notes(civ))
	ok(Has(goon, "gave you a key"))
	ok(hook.Run("CanPlayerAccessDoor", goon, door, 1), "key holder can lock")
	-- only the owner gives keys
	goon.ixMafiaDeed = deed Advance(1)
	SimNet("ixMafiaDeedAction", goon, {"givekey", don})
	ok(not property.keys[donC:GetID()], "not the key holder's to give")
	Advance(1)
	SimNet("ixMafiaDeedAction", civ, {"takekey", goonC:GetID()})
	ok(not property.keys[goonC:GetID()], "key taken")
	eq(hook.Run("CanPlayerAccessDoor", goon, door, 1), nil)
	Cmd(civ, "Properties")
	ok(Has(civ, "yours"), Notes(civ))
end)

T("food: cooking, quality, burning, skill and specialties", function()
	reset()
	civ.__pos = base Clear(civC)
	civC:SetData("mafiaCookXP", nil) civC:SetData("mafiaCookSpecialty", nil)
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
	-- signature without the specialty
	Advance(1)
	SimNet("ixMafiaStoveAction", civ, {"cook", "gravy"})
	ok(Has(civ, "Only a Italian") or Has(civ, "Italian cook"), Notes(civ))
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
	-- specialty: too early, then pick, then change costs xp
	local r = Cmd(civ, "CookSpecialty", "italian")
	ok(r:find("need to be a Cook"), r)
	ix.food.SetXP(civC, 200, admin)
	r = Cmd(civ, "CookSpecialty", "sushi")
	ok(r:find("Pick one"), r)
	r = Cmd(civ, "CookSpecialty", "italian")
	ok(r:find("Italian"), r)
	eq(ix.food.GetXP(civC), 200, "first pick free")
	r = Cmd(civ, "CookSpecialty", "deli")
	eq(ix.food.GetXP(civC), 120, "change costs xp but not below Cook: " .. r)
	Cmd(civ, "CookSpecialty", "italian")
	eq(ix.food.GetXP(civC), 120)
	-- signature dish at Chef with the specialty
	Cmd(admin, "CookSetXP", civC, 300)
	inv:Add("canned_tomatoes", 2) inv:Add("ground_beef", 1) inv:Add("cold_cuts", 1) inv:Add("dry_pasta", 1)
	CONFIG.mafiaCookBurnChance = 0
	Advance(1)
	SimNet("ixMafiaStoveAction", civ, {"cook", "gravy"})
	CONFIG.mafiaCookBurnChance = nil
	ok(Count(civC, "sunday_gravy") >= 4, "gravy: " .. Notes(civ))
	Cmd(civ, "Cooking")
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

T("food: saving, loading, repossession, selling", function()
	reset()
	local plugin = ix.plugin.Get("mafiafood")
	plugin:SaveData()
	local id = deed:GetPropertyID()
	for _, class in ipairs({"ix_mafia_deed", "ix_mafia_stove", "ix_mafia_supplier"}) do for _, e in ipairs(ents.FindByClass(class)) do e:Remove() end end
	plugin:LoadData()
	deed = ents.FindByClass("ix_mafia_deed")[1]
	eq(#ents.FindByClass("ix_mafia_stove"), 1, "stove back")
	eq(#ents.FindByClass("ix_mafia_supplier"), 1, "supplier back")
	eq(deed:GetOwnerName(), "Civ", "owner kept")
	ok(hook.Run("CanPlayerAccessDoor", civ, door, 1), "door still hers")
	-- offline for a long time: the city takes it back
	local property = ix.food.GetProperty(id)
	local idx for i, p in ipairs(player.list) do if p == civ then idx = i end end
	table.remove(player.list, idx)
	property.lastSeen = os.time() - 30 * 86400
	ix.food.Repossess()
	ok(not property.owner, "repossessed")
	eq(deed:GetOwnerName(), "")
	table.insert(player.list, idx, civ)
	-- admin hands it back, she sells
	Look(deed) Cmd(admin, "PropertySetOwner", "Civ") Look(nil)
	eq(property.owner, civC:GetID())
	hook.Run("PlayerLoadedCharacter", civ, civC)
	civ.__pos = deed:GetPos() civC:SetMoney(0)
	deed:Use(civ) Advance(1)
	SimNet("ixMafiaDeedAction", civ, {"sell"})
	eq(civC:GetMoney(), 1200, "sell refund")
	ok(not property.owner)
	-- removing the deed takes the stove too
	Look(deed) Cmd(admin, "FoodRemove") Look(nil)
	eq(#ents.FindByClass("ix_mafia_stove"), 0)
	eq(ix.food.GetProperty(id), nil)
end)

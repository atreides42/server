--[[
	SERVER ONLY. Orders, deliveries, crates and buyers. See sh_plugin.lua for the loop.
	Pending orders are kept by character ID with an os.time() due date, so they survive
	restarts; so do dealers, buyers, drop-off spots and crates on the ground.
]]

local PLUGIN = PLUGIN
local USE_RANGE = 160 * 160
local THINK_INTERVAL = 5

ix.drugs.drops = ix.drugs.drops or {}   -- {name, pos}
ix.drugs.orders = ix.drugs.orders or {} -- [characterID] = {drug, amount, due, name, fallback}

local function Minutes(seconds)
	return Schema.Count(math.max(1, math.ceil(seconds / 60)), "minute")
end

local function FindCrate(characterID)
	for _, crate in ipairs(ents.FindByClass("ix_mafia_drugcrate")) do
		if (!crate.bGone and crate:GetOwnerID() == characterID) then
			return crate
		end
	end
end

-- Tells a character's player what their order is doing, for the HUD line and marker.
-- Times go out as CurTime() so the client clock doesn't matter.
function ix.drugs.Publish(characterID)
	local character = ix.char.loaded[characterID]
	local client = character and character:GetPlayer()

	if (!IsValid(client) or client:GetCharacter() != character) then
		return
	end

	local order = ix.drugs.orders[characterID]
	local crate = FindCrate(characterID)
	local state

	if (crate) then
		state = {name = crate.dropName or "the drop", pos = crate:GetPos()}
	elseif (order) then
		state = {at = CurTime() + math.max(order.due - os.time(), 0)}
	end

	client:SetLocalVar("mafiaDrugOrder", state)
end

local function NotifyCharacter(characterID, text)
	local character = ix.char.loaded[characterID]
	local client = character and character:GetPlayer()

	if (IsValid(client) and client:GetCharacter() == character) then
		client:Notify(text)
	end
end

--[[ Dealers ]]

-- What stops this character ordering right now, or nil.
local function OrderBlocker(character)
	local order = ix.drugs.orders[character:GetID()]

	if (order) then
		return "\"Your last order's still on its way. Give it " .. Minutes(order.due - os.time()) .. ".\""
	end

	if (FindCrate(character:GetID())) then
		return "\"You haven't picked up the last one yet.\""
	end

	local wait = character:GetData("mafiaNextDrugOrder", 0) - os.time()

	if (wait > 0) then
		return "\"I'm dry. Come back in " .. Minutes(wait) .. ".\""
	end

	if (#ix.drugs.drops == 0) then
		return "\"Nothing's moving right now.\"" -- no drop-off spots on this map yet
	end
end

local function DealerRefusal(client, character)
	if (client:IsRestricted()) then
		return ""
	end

	if (ix.org.IsPolice(character:GetFaction())) then
		return "He looks straight through you."
	end

	if (!ix.org.IsFamily(character:GetFaction())) then
		return "\"I don't know you. Keep walking.\""
	end
end

function ix.drugs.OpenDealer(client, dealer)
	local character = client:GetCharacter()

	if (!character) then
		return
	end

	local refusal = DealerRefusal(client, character)

	if (refusal) then
		if (refusal != "") then
			client:Notify(refusal)
		end

		return
	end

	local drugs = ix.drugs.List()

	net.Start("ixMafiaDealerOpen")
		net.WriteEntity(dealer)
		net.WriteString(OrderBlocker(character) or "")
		net.WriteUInt(ix.config.Get("mafiaDrugOrderMax", 20), 8)
		net.WriteUInt(math.ceil(ix.config.Get("mafiaDrugDeliveryTime", 600) / 60), 16)
		net.WriteUInt(#drugs, 8)

		for _, item in ipairs(drugs) do
			net.WriteString(item.uniqueID)
			net.WriteString(item.name)
			net.WriteUInt(item.dealerPrice, 32)
		end
	net.Send(client)
end

-- Pays `cost` with marked bills first and cash for the rest. Returns false if they can't cover it.
local function Pay(character, cost)
	local dirty = (ix.crime and ix.crime.CountDirtyMoney) and math.min(ix.crime.CountDirtyMoney(character), cost) or 0

	if (!character:HasMoney(cost - dirty)) then
		return false
	end

	if (dirty > 0) then
		dirty = ix.crime.TakeDirtyMoney(character, dirty)
	end

	if (cost - dirty > 0) then
		character:TakeMoney(cost - dirty)
	end

	return true, dirty
end

function ix.drugs.PlaceOrder(client, dealer, drugID, amount)
	local character = client:GetCharacter()

	if (!character or !IsValid(dealer) or dealer:GetClass() != "ix_mafia_dealer"
		or client:GetPos():DistToSqr(dealer:GetPos()) > USE_RANGE) then
		return
	end

	local refusal = DealerRefusal(client, character)

	if (refusal) then
		return refusal != "" and refusal or nil
	end

	local blocker = OrderBlocker(character)

	if (blocker) then
		return blocker
	end

	local item = ix.drugs.Get(drugID)
	amount = math.floor(tonumber(amount) or 0)

	if (!item or amount < 1 or amount > ix.config.Get("mafiaDrugOrderMax", 20)) then
		return
	end

	local cost = item.dealerPrice * amount
	local paid, dirty = Pay(character, cost)

	if (!paid) then
		return "\"That's " .. ix.currency.Get(cost) .. ". Come back when you have it.\""
	end

	local delay = ix.config.Get("mafiaDrugDeliveryTime", 600)

	ix.drugs.orders[character:GetID()] = {
		drug = item.uniqueID,
		amount = amount,
		due = os.time() + delay,
		name = character:GetName(),
		fallback = dealer:GetPos()
	}

	character:SetData("mafiaNextDrugOrder", os.time() + ix.config.Get("mafiaDrugOrderCooldown", 900))
	ix.drugs.Publish(character:GetID())
	Schema.SaveSoon(PLUGIN)

	ix.log.Add(client, "mafiaDrugs", "ordered " .. amount .. "x " .. item.name .. " for " .. ix.currency.Get(cost) ..
		(dirty > 0 and (" (" .. ix.currency.Get(dirty) .. " in marked bills)") or "") .. ".")

	return "\"" .. Minutes(delay) .. ". I'll tell you where.\""
end

net.Receive("ixMafiaDealerOrder", function(_, client)
	if ((client.ixMafiaNextDealer or 0) > CurTime()) then
		return
	end

	client.ixMafiaNextDealer = CurTime() + 1

	local dealer = net.ReadEntity()
	local drugID = net.ReadString()
	local amount = net.ReadUInt(8)
	local result = ix.drugs.PlaceOrder(client, dealer, drugID, amount)

	if (isstring(result)) then
		client:Notify(result)
	end
end)

--[[ Deliveries and crates ]]

local function SpawnCrate(info)
	local crate = ents.Create("ix_mafia_drugcrate")
	crate:SetPos(info.pos)
	crate:SetAngles(info.ang or Angle(0, math.random(0, 359), 0))
	crate:Spawn()
	crate:SetDrug(info.drug)
	crate:SetUnits(info.units)
	crate:SetOwnerID(info.owner or 0)
	crate.dropName = info.dropName
	crate.expires = info.expires
	crate:DropToFloor()

	return crate
end

function ix.drugs.Deliver(characterID, order)
	local drop = #ix.drugs.drops > 0 and ix.drugs.drops[math.random(#ix.drugs.drops)]
	-- Every drop-off spot was removed after ordering: it's left by the dealer instead.
	local pos = drop and drop.pos or (order.fallback or vector_origin) + Vector(0, 0, 8)
	local dropName = drop and drop.name or "the dealer's corner"

	ix.drugs.orders[characterID] = nil

	local crate = SpawnCrate({
		pos = pos,
		drug = order.drug,
		units = order.amount,
		owner = characterID,
		dropName = dropName,
		expires = os.time() + ix.config.Get("mafiaDrugCrateLifetime", 1200)
	})

	ix.log.AddRaw(order.name .. "'s drug order (" .. order.amount .. "x " .. order.drug .. ") was dropped at " .. dropName .. ".")
	NotifyCharacter(characterID, "Your package is at " .. dropName .. ". Don't take your time.")
	ix.drugs.Publish(characterID)

	if (math.random(100) <= ix.config.Get("mafiaDrugDropTipChance", 25) and ix.crime and ix.crime.RaiseAlarm) then
		ix.crime.RaiseAlarm("Tip: a package being dropped off", crate:GetPos())
	end

	return crate
end

local function RemoveCrate(crate, reason)
	local owner = crate:GetOwnerID()

	crate.bGone = true
	crate:Remove()

	if (reason) then
		NotifyCharacter(owner, reason)
	end

	ix.drugs.Publish(owner) -- bGone hides it from FindCrate, so this clears the marker

	Schema.SaveSoon(PLUGIN)
end

function ix.drugs.UseCrate(client, crate)
	local character = client:GetCharacter()

	if (!character or crate.bGone or client:IsRestricted()
		or client:GetPos():DistToSqr(crate:GetPos()) > USE_RANGE) then
		return
	end

	local item = ix.drugs.Get(crate:GetDrug())
	local units = crate:GetUnits()

	if (!item or units <= 0) then
		RemoveCrate(crate)
		return
	end

	-- Police seize the lot.
	if (ix.org.IsPolice(character:GetFaction())) then
		if (!ix.org.HasPerm(character, "raid")) then
			return "Your rank can't seize that. Call it in."
		end

		local value = units * item.streetPrice
		local reward = math.floor(value * ix.config.Get("mafiaSeizureReward", 25) / 100)

		if (reward > 0) then
			character:GiveMoney(reward)
		end

		ix.log.Add(client, "mafiaDrugs", "seized a crate of " .. units .. "x " .. item.name .. ".")
		RemoveCrate(crate, "Word is the police got to your package first.")

		return "Seized " .. units .. "x " .. item.name .. "." ..
			(reward > 0 and (" The city pays " .. ix.currency.Get(reward) .. ".") or "")
	end

	local inventory = character:GetInventory()
	local taken = 0

	for _ = 1, units do
		if (!inventory:Add(item.uniqueID)) then
			break
		end

		taken = taken + 1
	end

	if (taken == 0) then
		return "You have no room."
	end

	if (character:GetID() != crate:GetOwnerID()) then
		ix.log.Add(client, "mafiaDrugs", "took " .. taken .. "x " .. item.name .. " from someone else's crate.")
	end

	if (taken >= units) then
		RemoveCrate(crate)
		return "You took the last " .. taken .. "x " .. item.name .. ". The crate's empty."
	end

	crate:SetUnits(units - taken)
	Schema.SaveSoon(PLUGIN)

	return "You took " .. taken .. "x " .. item.name .. ". " .. (units - taken) .. " didn't fit."
end

timer.Create("ixMafiaDrugs", THINK_INTERVAL, 0, function()
	local now = os.time()

	for characterID, order in pairs(ix.drugs.orders) do
		if (order.due <= now) then
			ix.drugs.Deliver(characterID, order)
			Schema.SaveSoon(PLUGIN)
		end
	end

	for _, crate in ipairs(ents.FindByClass("ix_mafia_drugcrate")) do
		if (!crate.bGone and (crate.expires or 0) <= now) then
			RemoveCrate(crate, "Nobody came for your package. Somebody else did.")
		end
	end
end)

--[[ Buyers ]]

function ix.drugs.Sell(client, buyer)
	local character = client:GetCharacter()

	if (!character or client:IsRestricted() or client:GetPos():DistToSqr(buyer:GetPos()) > USE_RANGE) then
		return
	end

	local item = ix.drugs.Get(buyer:GetDrug())

	if (!item) then
		return "\"Not today.\"" -- buyer set up for a drug that was since removed
	end

	if (ix.org.IsPolice(character:GetFaction())) then
		return "\"I don't know what you're talking about, officer.\""
	end

	if (ix.org.IsFamily(character:GetFaction()) and ix.config.Get("mafiaDrugBuyersRefuseFamilies", true)) then
		return "\"I don't buy from your people. Too much heat.\""
	end

	local items = character:GetInventory():GetItemsByUniqueID(item.uniqueID)

	if (#items == 0) then
		return "\"Got any " .. item.drugName .. "? No? Then keep walking.\""
	end

	local total = #items * item.streetPrice

	for _, unit in ipairs(items) do
		unit:Remove()
	end

	character:GiveMoney(total)
	ix.log.Add(client, "mafiaDrugs", "sold " .. #items .. "x " .. item.name .. " for " .. ix.currency.Get(total) .. ".")

	if (ix.law and ix.law.AddWanted and math.random(100) <= ix.config.Get("mafiaDrugSaleTipChance", 10)) then
		ix.law.AddWanted(character:GetID(), character:GetName(), "dealing " .. item.drugName, "an anonymous tip")
	end

	return "Sold " .. #items .. "x " .. item.name .. " for " .. ix.currency.Get(total) .. "."
end

--[[ Admin setup ]]

local NPC_CLASSES = {ix_mafia_dealer = true, ix_mafia_drugbuyer = true}

local function SpawnNPC(class, pos, ang, drug)
	local npc = ents.Create(class)
	npc:SetPos(pos)
	npc:SetAngles(ang)
	npc:Spawn()

	if (drug and npc.SetDrug) then
		npc:SetDrug(drug)
	end

	return npc
end

function ix.drugs.CreateNPC(client, class, drugText)
	local item

	if (class == "ix_mafia_drugbuyer") then
		item = ix.drugs.Find(drugText)

		if (!item) then
			local names = {}

			for _, v in ipairs(ix.drugs.List()) do
				names[#names + 1] = v.uniqueID
			end

			return "No drug called that. Try: " .. table.concat(names, ", ") .. "."
		end
	end

	local trace = client:GetEyeTraceNoCursor()

	if (!trace.Hit or trace.HitPos:DistToSqr(client:GetShootPos()) > 300 * 300) then
		return "Look at the floor nearby."
	end

	local angles = (client:GetPos() - trace.HitPos):Angle()
	SpawnNPC(class, trace.HitPos, Angle(0, angles.y, 0), item and item.uniqueID)
	PLUGIN:SaveData()

	return item and ("Buyer for " .. item.name .. " placed.") or "Dealer placed."
end

function ix.drugs.RemoveNPC(client)
	local entity = client:GetEyeTraceNoCursor().Entity

	if (!IsValid(entity) or !NPC_CLASSES[entity:GetClass()]) then
		return "Look at a dealer or a buyer."
	end

	entity:Remove()
	PLUGIN:SaveData()

	return "Removed."
end

function ix.drugs.AddDrop(client, name)
	name = string.sub(string.Trim(name or ""), 1, 40)

	if (name == "") then
		return "Give it a name."
	end

	table.insert(ix.drugs.drops, {name = name, pos = client:GetPos()})
	PLUGIN:SaveData()

	return "Drop-off spot \"" .. name .. "\" added (" .. #ix.drugs.drops .. " on this map)."
end

function ix.drugs.ClearDrops()
	ix.drugs.drops = {}
	PLUGIN:SaveData()

	return "All drop-off spots removed. Orders already placed will be left by the dealer."
end

--[[ Saving ]]

function PLUGIN:SaveData()
	local npcs, crates, orders = {}, {}, {}

	for class in pairs(NPC_CLASSES) do
		for _, npc in ipairs(ents.FindByClass(class)) do
			npcs[#npcs + 1] = {class = class, pos = npc:GetPos(), ang = npc:GetAngles(), drug = npc.GetDrug and npc:GetDrug() or nil}
		end
	end

	for _, crate in ipairs(ents.FindByClass("ix_mafia_drugcrate")) do
		if (!crate.bGone) then
			crates[#crates + 1] = {
				pos = crate:GetPos(), ang = crate:GetAngles(), drug = crate:GetDrug(), units = crate:GetUnits(),
				owner = crate:GetOwnerID(), dropName = crate.dropName, expires = crate.expires
			}
		end
	end

	-- A list, not keyed by ID: saved data goes through JSON.
	for characterID, order in pairs(ix.drugs.orders) do
		orders[#orders + 1] = {
			character = characterID, drug = order.drug, amount = order.amount, due = order.due,
			name = order.name, fallback = order.fallback
		}
	end

	self:SetData({drops = ix.drugs.drops, npcs = npcs, crates = crates, orders = orders})
end

function PLUGIN:LoadData()
	local data = self:GetData() or {}

	ix.drugs.drops = istable(data.drops) and data.drops or {}
	ix.drugs.orders = {}

	for _, order in ipairs(data.orders or {}) do
		if (order.character and ix.drugs.Get(order.drug)) then
			ix.drugs.orders[order.character] = order
		end
	end

	for _, info in ipairs(data.npcs or {}) do
		if (NPC_CLASSES[info.class]) then
			SpawnNPC(info.class, info.pos, info.ang, info.drug)
		end
	end

	for _, info in ipairs(data.crates or {}) do
		if (ix.drugs.Get(info.drug) and (info.units or 0) > 0) then
			SpawnCrate(info)
		end
	end
end

function PLUGIN:PlayerLoadedCharacter(client, character)
	local id = character:GetID()

	ix.drugs.Publish(id)

	local crate = FindCrate(id)

	if (crate) then
		client:Notify("Your package is waiting at " .. (crate.dropName or "the drop") .. ".")
	end
end

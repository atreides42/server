--[[
	SERVER ONLY. Liquor runs.
	Admins mark warehouses (/RunAddPickup <name>) and speakeasies (/RunAddDrop <name>).
	A family member at a warehouse pays mafiaRunCost for a Crate of Liquor addressed to a random
	speakeasy. Using "Deliver" on the crate at that speakeasy pays mafiaRunPayout: part to the
	family treasury of whoever delivers it (if they're in a family), the rest to them.
	The crate is contraband and worth its payout to police who seize it.
]]

local PLUGIN = PLUGIN
local POINT_RADIUS = 160 * 160

ix.bootleg.runPoints = ix.bootleg.runPoints or {pickups = {}, drops = {}}

-- Everyone gets the speakeasy names and positions, for the delivery marker on the crate's holder.
local function Publish()
	SetNetVar("mafiaRunDrops", ix.bootleg.runPoints.drops)
end

function ix.bootleg.LoadRunPoints(data)
	data = istable(data) and data or {}

	ix.bootleg.runPoints = {
		pickups = istable(data.pickups) and data.pickups or {},
		drops = istable(data.drops) and data.drops or {}
	}

	Publish()
end

function ix.bootleg.AddRunPoint(client, kind, name)
	name = string.sub(string.Trim(name or ""), 1, 40)

	if (name == "") then
		return "Give it a name."
	end

	table.insert(ix.bootleg.runPoints[kind], {name = name, pos = client:GetPos()})
	PLUGIN:SaveData()
	Publish()

	return (kind == "pickups" and "Warehouse" or "Speakeasy") .. " \"" .. name .. "\" added."
end

function ix.bootleg.ClearRunPoints()
	ix.bootleg.runPoints = {pickups = {}, drops = {}}
	PLUGIN:SaveData()
	Publish()

	return "All warehouses and speakeasies removed."
end

local function NearPoint(client, list)
	local position = client:GetPos()

	for index, point in ipairs(list) do
		if (point.pos:DistToSqr(position) <= POINT_RADIUS) then
			return index, point
		end
	end
end

function ix.bootleg.StartRun(client)
	local character = client:GetCharacter()

	if (!character or client:IsRestricted()) then
		return
	end

	local faction = ix.faction.indices[character:GetFaction()]

	if (!faction or !faction.isFamily) then
		return "The warehouse only deals with the families."
	end

	local _, pickup = NearPoint(client, ix.bootleg.runPoints.pickups)

	if (!pickup) then
		return "You need to be at a warehouse."
	end

	if (#ix.bootleg.runPoints.drops == 0) then
		return "There are no speakeasies taking deliveries on this map."
	end

	if (character:GetData("mafiaNextRun", 0) > os.time()) then
		return "The warehouse has nothing for you yet. Come back later."
	end

	local cost = ix.config.Get("mafiaRunCost", 300)

	if (cost > 0 and !character:HasMoney(cost)) then
		return "A crate costs " .. ix.currency.Get(cost) .. "."
	end

	local dropIndex = math.random(#ix.bootleg.runPoints.drops)
	local drop = ix.bootleg.runPoints.drops[dropIndex]

	if (!character:GetInventory():Add("liquorcrate", 1, {drop = dropIndex, dropName = drop.name})) then
		return "You need room for a 2x2 crate."
	end

	if (cost > 0) then
		character:TakeMoney(cost)
	end

	character:SetData("mafiaNextRun", os.time() + ix.config.Get("mafiaRunCooldown", 900))
	ix.log.Add(client, "mafiaStill", "picked up a crate at " .. pickup.name .. " for " .. drop.name .. ".")

	if (math.random(100) <= ix.config.Get("mafiaRunTipChance", 35) and ix.crime and ix.crime.RaiseAlarm) then
		ix.crime.RaiseAlarm("Liquor being loaded at " .. pickup.name, pickup.pos)
	end

	return "Take it to " .. drop.name .. ". Don't get stopped."
end

-- Called from the crate item's Deliver function.
function ix.bootleg.Deliver(client, item)
	local character = client:GetCharacter()

	if (!character or client:IsRestricted()) then
		return false
	end

	local dropIndex = item:GetData("drop")
	local drop = ix.bootleg.runPoints.drops[dropIndex or 0]

	if (!drop) then
		-- The speakeasy was removed since: any speakeasy will take it.
		dropIndex, drop = NearPoint(client, ix.bootleg.runPoints.drops)
	end

	if (!drop or drop.pos:DistToSqr(client:GetPos()) > POINT_RADIUS) then
		client:Notify("This crate goes to " .. item:GetData("dropName", "a speakeasy") .. ".")
		return false
	end

	local payout = ix.config.Get("mafiaRunPayout", 1000)
	local faction = ix.faction.indices[character:GetFaction()]
	local toFamily = 0

	if (faction and faction.isFamily and ix.org) then
		toFamily = ix.org.AddFunds(faction.uniqueID,
			math.floor(payout * ix.config.Get("mafiaRunTreasuryShare", 50) / 100), "Delivery to " .. drop.name, client)
	end

	character:GiveMoney(payout - toFamily)

	if (ix.respect) then
		ix.respect.Add(character:GetFaction(), 3, "ran liquor to " .. drop.name)
	end

	ix.log.Add(client, "mafiaStill", "delivered a crate to " .. drop.name .. ".")
	client:Notify("Delivered. " .. ix.currency.Get(payout - toFamily) .. " for you" ..
		(toFamily > 0 and (", " .. ix.currency.Get(toFamily) .. " to the family.") or "."))

	return true -- removes the crate
end

--[[
	SERVER ONLY. Stashes. Each one is a normal Helix inventory (owner 0, so it isn't loaded with
	anyone's character) opened through ix.storage, like the bank's deposit boxes. The inventory ID
	is saved with the stash in the plugin's data.
]]

local PLUGIN = PLUGIN
local USE_DISTANCE = 128 * 128

local function FindFamily(text)
	text = string.lower(string.Trim(text or ""))

	for _, faction in ipairs(ix.faction.indices) do
		if (faction.isFamily and (faction.uniqueID == text or string.lower(faction.name):find(text, 1, true))) then
			return faction
		end
	end
end

local function Spawn(info)
	local faction = ix.faction.teams[info.family or ""]

	if (!faction) then
		return
	end

	local entity = ents.Create("ix_mafia_stash")
	entity:SetPos(info.pos)
	entity:SetAngles(info.ang)
	entity:Spawn()
	entity:SetFamily(faction.index)
	entity.invID = tonumber(info.inv)

	return entity
end

function PLUGIN:SaveData()
	local data = {}

	for _, entity in ipairs(ents.FindByClass("ix_mafia_stash")) do
		local faction = ix.faction.indices[entity:GetFamily()]

		if (faction and entity.invID) then
			data[#data + 1] = {pos = entity:GetPos(), ang = entity:GetAngles(), family = faction.uniqueID, inv = entity.invID}
		end
	end

	self:SetData(data)
end

function PLUGIN:LoadData()
	for _, info in ipairs(self:GetData() or {}) do
		Spawn(info)
	end
end

function ix.stash.Create(client, family)
	local faction = FindFamily(family)

	if (!faction) then
		return "No family called \"" .. tostring(family) .. "\"."
	end

	local trace = client:GetEyeTraceNoCursor()

	if (!trace.Hit or trace.HitPos:DistToSqr(client:GetShootPos()) > 300 * 300) then
		return "Look at the floor close by."
	end

	local entity = Spawn({pos = trace.HitPos, ang = Angle(0, client:EyeAngles().y + 180, 0), family = faction.uniqueID})
	entity:DropToFloor()

	ix.inventory.New(0, "mafia:stash", function(inventory)
		inventory.vars.isBag = true -- keeps bags out, like Helix containers

		if (IsValid(entity)) then
			entity.invID = inventory:GetID()
			PLUGIN:SaveData()
		end
	end)

	return "Placed a stash for the " .. faction.name .. "."
end

function ix.stash.Remove(client)
	local entity = client:GetEyeTraceNoCursor().Entity

	if (!IsValid(entity) or entity:GetClass() != "ix_mafia_stash") then
		return "Look at a stash."
	end

	entity:Remove()
	PLUGIN:SaveData()

	return "Removed."
end

--[[ Opening ]]

-- Calls back with the stash's inventory, loading it from the database the first time.
local function WithInventory(entity, callback)
	local inventory = entity.invID and ix.item.inventories[entity.invID]

	if (inventory) then
		return callback(inventory)
	end

	if (!entity.invID) then
		return
	end

	ix.inventory.Restore(entity.invID, ix.stash.width, ix.stash.height, function(restored)
		restored.vars.isBag = true

		if (IsValid(entity)) then
			callback(restored)
		end
	end)
end

local function Open(client, entity, title)
	WithInventory(entity, function(inventory)
		if (!IsValid(client) or client:GetPos():DistToSqr(entity:GetPos()) > USE_DISTANCE) then
			return
		end

		if (inventory.storageInfo and !ix.storage.InUse(inventory)) then
			ix.storage.RemoveContext(inventory)
		end

		ix.storage.Open(client, inventory, {
			name = title,
			entity = entity,
			bMultipleUsers = true,
			searchTime = 1,
			searchText = "Opening the stash..."
		})
	end)
end

--[[ Raids ]]

local function Raid(client, character, entity, faction)
	WithInventory(entity, function(inventory)
		local seized, value = 0, 0

		for _, item in pairs(inventory:GetItems()) do
			if (item.contraband) then
				seized = seized + 1
				value = value + (item.GetSeizureValue and item:GetSeizureValue() or item.price or 0)
				item:Remove()
			end
		end

		entity.nextRaid = CurTime() + ix.config.Get("mafiaStashRaidCooldown", 1800)

		local reward = math.floor(value * ix.config.Get("mafiaSeizureReward", 25) / 100)

		if (reward > 0 and IsValid(client) and client:GetCharacter() == character) then
			character:GiveMoney(reward)
		end

		ix.org.NotifyOrg(faction.index, "The police raided our stash" .. (seized > 0 and " and took everything hot." or ". They found nothing."))
		ix.log.Add(client, "mafiaStash", "raided the " .. faction.name .. " stash and seized " .. Schema.Count(seized, "item") .. ".")

		if (IsValid(client)) then
			client:Notify(seized > 0 and ("Seized " .. Schema.Count(seized, "item") .. "." ..
				(reward > 0 and (" The city pays you " .. ix.currency.Get(reward) .. ".") or "")) or "Nothing illegal in there. Today.")
		end

		if (seized > 0) then
			if (ix.respect) then
				ix.respect.Add(faction.index, -10, "stash raided by the police")
			end

			if (ix.news) then
				ix.news.Publish("POLICE RAID " .. faction.name:utf8upper() .. " HIDEOUT",
					"Officers carried out " .. Schema.Count(seized, "box", "boxes") .. " of evidence.")
			end
		end
	end)
end

local function TryRaid(client, character, entity, faction)
	if (!ix.org.HasPerm(character, "raid")) then
		return "@mafiaNoPerm"
	end

	if (!ix.law.HasWarrant or !ix.law.HasWarrant(faction.index)) then
		return "You need a warrant on the " .. faction.name .. ". An informant or a solved case gets you one."
	end

	if ((entity.nextRaid or 0) > CurTime()) then
		return "This place was turned over recently."
	end

	if (client.ixMafiaBusy) then
		return
	end

	local seconds = ix.config.Get("mafiaStashRaidTime", 8)

	client.ixMafiaBusy = true
	client:SetAction("Searching the stash...", seconds)
	ix.org.NotifyOrg(faction.index, "The police are at our stash!")

	client:DoStaredAction(entity, function()
		client.ixMafiaBusy = nil

		if (IsValid(entity) and client:Alive() and !client:IsRestricted() and client:GetCharacter() == character) then
			Raid(client, character, entity, faction)
		end
	end, seconds, function()
		if (IsValid(client)) then
			client.ixMafiaBusy = nil
			client:SetAction()
		end
	end, 128)
end

--[[ Break-ins (the lockpick calls these) ]]

-- An error message, or nil if this person may try.
function ix.stash.CanBreakIn(client, entity)
	local character = client:GetCharacter()

	if (!character) then
		return "?"
	end

	if (ix.org.IsPolice(character:GetFaction())) then
		return "Get a warrant."
	end

	if (character:GetFaction() == entity:GetFamily()) then
		return "It's yours. Just open it."
	end

	if (ix.respect and ix.respect.AtTruce(character:GetFaction(), entity:GetFamily())) then
		return "Not while there's a truce."
	end
end

function ix.stash.WarnOwners(entity)
	ix.org.NotifyOrg(entity:GetFamily(), "Someone's working the padlock on our stash!")
end

function ix.stash.BrokenInto(client, entity)
	if (!IsValid(entity)) then
		return
	end

	local faction = ix.faction.indices[entity:GetFamily()]

	client.ixMafiaStashAccess = {entity = entity, expires = CurTime() + ix.config.Get("mafiaStashLootTime", 60)}
	client:Notify("The padlock gives. Take what you can carry, fast.")
	ix.org.NotifyOrg(entity:GetFamily(), "Our stash was broken into.")
	ix.log.Add(client, "mafiaStash", "broke into the " .. (faction and faction.name or "?") .. " stash.")

	Open(client, entity, "Someone else's stash")
end

-- Members see their stash in the Family tab, and an informant gives it up with the rest.
function PLUGIN:GetMafiaHoldings(factionIndex, holdings)
	for _, entity in ipairs(ents.FindByClass("ix_mafia_stash")) do
		if (entity:GetFamily() == factionIndex) then
			local place = ix.crime and ix.crime.PlaceName and ix.crime.PlaceName(entity:GetPos())
			holdings[#holdings + 1] = {"Stash", place or "somewhere quiet"}
		end
	end
end

--[[ E on a stash ]]

function ix.stash.Use(client, entity)
	local character = client:GetCharacter()

	if (!character or client:IsRestricted() or client:GetPos():DistToSqr(entity:GetPos()) > USE_DISTANCE) then
		return
	end

	local faction = ix.faction.indices[entity:GetFamily()]

	if (!faction) then
		return
	end

	if (character:GetFaction() == faction.index) then
		return Open(client, entity, "The " .. faction.name .. " stash")
	end

	if (ix.org.IsPolice(character:GetFaction())) then
		return ix.org.Reply(client, TryRaid(client, character, entity, faction))
	end

	local access = client.ixMafiaStashAccess

	if (access and access.entity == entity and access.expires > CurTime()) then
		return Open(client, entity, "Someone else's stash")
	end

	client:Notify("It's padlocked. A lockpick might do it.")
end

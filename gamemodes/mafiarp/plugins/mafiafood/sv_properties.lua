--[[
	SERVER ONLY. Properties: a deed sign, the doors behind it and the stoves inside.
	  Setup:   an admin places a deed sign (/PropertyCreate <price> <name>), then looks at each door
	           and stove spot and links them (/PropertyAddDoor, /StoveCreate): each links to the
	           nearest deed sign.
	  Buying:  E on the deed sign. One character owns it, paid from cash on hand. Up to
	           mafiaPropertyLimit per character. Selling gives back mafiaPropertySellPercent.
	  Keys:    the owner gives keys to people standing nearby, and takes them back from the window.
	           Owner and key holders lock and unlock the doors with Helix's keys, cook at the stoves
	           and buy from suppliers.
	  Upkeep:  none. An owner who doesn't play that character for mafiaPropertyInactiveDays loses
	           the property back to the city (no refund), so nobody sits on one forever.
	Properties save in this plugin's data by character ID, so they survive restarts and the owner
	being offline.
]]

local PLUGIN = PLUGIN
local DAY = 86400
local USE_DISTANCE = 128 * 128
local KEY_DISTANCE = 200 * 200

PLUGIN.properties = PLUGIN.properties or {} -- [id] = {name, price, doors = {[mapID] = true}, deed = {pos, ang}, stoves = {{pos, ang}}, owner, ownerName, keys = {[charID] = name}, lastSeen}
PLUGIN.nextPropertyID = PLUGIN.nextPropertyID or 1

local function Save()
	PLUGIN:SaveData()
end

function ix.food.GetProperty(id)
	return PLUGIN.properties[id]
end

function ix.food.IsOwner(character, property)
	return character != nil and property != nil and property.owner == character:GetID()
end

-- Owner or key holder.
function ix.food.CanUse(character, property)
	if (!character or !property or !property.owner) then
		return false
	end

	return property.owner == character:GetID() or property.keys[character:GetID()] != nil
end

-- Does this character own or hold keys to any property? Suppliers ask this.
function ix.food.HasAnyProperty(character)
	for _, property in pairs(PLUGIN.properties) do
		if (ix.food.CanUse(character, property)) then
			return true
		end
	end

	return false
end

local function CountOwned(character)
	local count = 0

	for _, property in pairs(PLUGIN.properties) do
		if (property.owner == character:GetID()) then
			count = count + 1
		end
	end

	return count
end

local function FindDeed(id)
	for _, deed in ipairs(ents.FindByClass("ix_mafia_deed")) do
		if (deed:GetPropertyID() == id) then
			return deed
		end
	end
end

-- Pushes a property's owner and price onto its sign.
local function RefreshDeed(id)
	local property = PLUGIN.properties[id]
	local deed = FindDeed(id)

	if (property and IsValid(deed)) then
		deed:SetPropertyName(property.name)
		deed:SetPrice(property.price)
		deed:SetOwnerName(property.owner and (property.ownerName or "Someone") or "")
	end
end

local function SetOwner(id, character)
	local property = PLUGIN.properties[id]

	property.owner = character and character:GetID() or nil
	property.ownerName = character and character:GetName() or nil
	property.keys = {}
	property.lastSeen = os.time()

	RefreshDeed(id)
	Save()
end

--[[ Doors ]]

local function DoorProperty(door)
	if (!IsValid(door) or !door.MapCreationID) then
		return
	end

	local mapID = door:MapCreationID()

	for id, property in pairs(PLUGIN.properties) do
		if (property.doors[mapID]) then
			return id, property
		end
	end
end

-- Helix's doors plugin asks this before its own checks. Owners and key holders get guest-level
-- access, which is what its keys need to lock and unlock. Higher levels (Helix's own door menu)
-- stay with Helix, which doesn't know about these doors.
function PLUGIN:CanPlayerAccessDoor(client, door, access)
	if ((access or 1) > (DOOR_GUEST or 1)) then
		return
	end

	local character = client:GetCharacter()
	local _, property = DoorProperty(door)

	if (!property and door.GetDoorPartner) then
		_, property = DoorProperty(door:GetDoorPartner())
	end

	if (property and ix.food.CanUse(character, property)) then
		return true
	end
end

--[[ Placement (admins) ]]

local function AimPlacement(client)
	local trace = client:GetEyeTraceNoCursor()

	if (!trace.Hit or trace.HitPos:DistToSqr(client:GetShootPos()) > 300 * 300) then
		return nil
	end

	return trace.HitPos, Angle(0, client:EyeAngles().y + 180, 0)
end

ix.food.AimPlacement = AimPlacement

function ix.food.NearestProperty(position)
	local best, bestDistance
	local range = ix.config.Get("mafiaPropertyLinkRange", 1500)

	for id, property in pairs(PLUGIN.properties) do
		local distance = property.deed.pos:DistToSqr(position)

		if (distance <= range * range and (!bestDistance or distance < bestDistance)) then
			best, bestDistance = id, distance
		end
	end

	return best
end

local function SpawnDeed(id)
	local property = PLUGIN.properties[id]
	local entity = ents.Create("ix_mafia_deed")
	entity:SetPos(property.deed.pos)
	entity:SetAngles(property.deed.ang)
	entity:Spawn()
	entity:SetPropertyID(id)
	RefreshDeed(id)

	return entity
end

function ix.food.SpawnStove(id, info)
	local entity = ents.Create("ix_mafia_stove")
	entity:SetPos(info.pos)
	entity:SetAngles(info.ang)
	entity:Spawn()
	entity:SetPropertyID(id)

	return entity
end

function ix.food.CreateProperty(client, price, name)
	local position, angles = AimPlacement(client)

	if (!position) then
		return "Look at a spot closer to you."
	end

	price = math.max(math.floor(price), 0)
	name = string.Trim(name)

	if (name == "") then
		return "Give the property a name."
	end

	local id = PLUGIN.nextPropertyID
	PLUGIN.nextPropertyID = id + 1

	PLUGIN.properties[id] = {
		name = name,
		price = price,
		doors = {},
		deed = {pos = position, ang = angles},
		stoves = {},
		keys = {},
		lastSeen = os.time()
	}

	SpawnDeed(id)
	Save()

	return "Placed the deed for " .. name .. ". Now look at its doors and use /PropertyAddDoor, and /StoveCreate for its kitchen."
end

function ix.food.AddDoor(client)
	local door = client:GetEyeTraceNoCursor().Entity

	if (!IsValid(door) or !door:IsDoor()) then
		return "Look at a door."
	end

	local existing, existingProperty = DoorProperty(door)

	if (existing) then
		return "That door already belongs to " .. existingProperty.name .. "."
	end

	local id = ix.food.NearestProperty(door:GetPos())

	if (!id) then
		return "No deed sign close enough. Place one with /PropertyCreate first."
	end

	local property = PLUGIN.properties[id]
	property.doors[door:MapCreationID()] = true
	Save()

	return "Linked the door to " .. property.name .. " (" .. Schema.Count(table.Count(property.doors), "door") .. ")."
end

function ix.food.RemoveDoor(client)
	local id, property = DoorProperty(client:GetEyeTraceNoCursor().Entity)

	if (!id) then
		return "That door isn't part of a property."
	end

	property.doors[client:GetEyeTraceNoCursor().Entity:MapCreationID()] = nil
	Save()

	return "Took the door off " .. property.name .. "."
end

function ix.food.CreateStove(client)
	local position, angles = AimPlacement(client)

	if (!position) then
		return "Look at a spot closer to you."
	end

	local id = ix.food.NearestProperty(position)

	if (!id) then
		return "No deed sign close enough. Place one with /PropertyCreate first."
	end

	local property = PLUGIN.properties[id]
	local info = {pos = position, ang = angles}

	property.stoves[#property.stoves + 1] = info
	ix.food.SpawnStove(id, info)
	Save()

	return "Placed a stove in " .. property.name .. "."
end

-- Looking at a deed (the whole property goes), a stove or a supplier.
function ix.food.RemoveThing(client)
	local entity = client:GetEyeTraceNoCursor().Entity

	if (!IsValid(entity)) then
		return "Look at a deed sign, stove or supplier."
	end

	local class = entity:GetClass()

	if (class == "ix_mafia_deed") then
		local id = entity:GetPropertyID()
		local property = PLUGIN.properties[id]

		for _, stove in ipairs(ents.FindByClass("ix_mafia_stove")) do
			if (stove:GetPropertyID() == id) then
				stove:Remove()
			end
		end

		PLUGIN.properties[id] = nil
		entity:Remove()
		Save()

		return "Removed " .. (property and property.name or "the property") .. ", its doors and stoves."
	elseif (class == "ix_mafia_stove") then
		local property = PLUGIN.properties[entity:GetPropertyID()]

		if (property) then
			for i = #property.stoves, 1, -1 do
				if (property.stoves[i].pos:DistToSqr(entity:GetPos()) < 4) then
					table.remove(property.stoves, i)
				end
			end
		end

		entity:Remove()
		Save()

		return "Removed the stove."
	elseif (class == "ix_mafia_supplier") then
		entity:Remove()
		Save()

		return "Removed the supplier."
	end

	return "Look at a deed sign, stove or supplier."
end

local function FindCharacterByName(name)
	for _, client in ipairs(player.GetAll()) do
		local character = client:GetCharacter()

		if (character and ix.util.StringMatches(character:GetName(), name)) then
			return character
		end
	end
end

function ix.food.AdminSetOwner(client, name)
	local deed = client:GetEyeTraceNoCursor().Entity

	if (!IsValid(deed) or deed:GetClass() != "ix_mafia_deed") then
		return "Look at a deed sign."
	end

	local id = deed:GetPropertyID()
	local property = PLUGIN.properties[id]

	if (!property) then
		return "That sign has no property."
	end

	if (name:lower() == "none") then
		SetOwner(id, nil)
		ix.log.Add(client, "mafiaFood", "took " .. property.name .. " back for the city.")
		return property.name .. " is for sale again."
	end

	local character = FindCharacterByName(name)

	if (!character) then
		return "Nobody online by that name."
	end

	SetOwner(id, character)
	ix.log.Add(client, "mafiaFood", "gave " .. property.name .. " to " .. character:GetName() .. ".")

	return property.name .. " now belongs to " .. character:GetName() .. "."
end

function ix.food.ListProperties()
	local lines = {}

	for id, property in SortedPairs(PLUGIN.properties) do
		lines[#lines + 1] = string.format("#%d %s, %s: %s, %s, %s, %s", id, property.name, ix.currency.Get(property.price),
			property.owner and (property.ownerName or "?") or "for sale",
			Schema.Count(table.Count(property.doors), "door"), Schema.Count(#property.stoves, "stove"),
			Schema.Count(table.Count(property.keys), "key holder"))
	end

	return #lines > 0 and table.concat(lines, "\n") or "There are no properties. /PropertyCreate <price> <name> makes one."
end

function ix.food.MyProperties(client)
	local character = client:GetCharacter()
	local lines = {}

	if (!character) then
		return
	end

	for _, property in SortedPairs(PLUGIN.properties) do
		if (ix.food.IsOwner(character, property)) then
			lines[#lines + 1] = property.name .. ": yours, " .. Schema.Count(table.Count(property.keys), "key holder") .. "."
		elseif (ix.food.CanUse(character, property)) then
			lines[#lines + 1] = property.name .. ": you have a key (" .. (property.ownerName or "?") .. "'s place)."
		end
	end

	return #lines > 0 and table.concat(lines, "\n") or "You don't own or have keys to anywhere."
end

--[[ The deed window ]]

local function NearbyPeople(client, deed)
	local people = {}

	for _, other in ipairs(player.GetAll()) do
		if (other != client and other:GetCharacter() and other:Alive()
			and other:GetPos():DistToSqr(deed:GetPos()) <= KEY_DISTANCE) then
			people[#people + 1] = other
		end
	end

	return people
end

function ix.food.OpenDeed(client, deed)
	local character = client:GetCharacter()
	local id = deed:GetPropertyID()
	local property = PLUGIN.properties[id]

	if (!character or !property or client:IsRestricted()) then
		return
	end

	client.ixMafiaDeed = deed

	local isOwner = ix.food.IsOwner(character, property)

	net.Start("ixMafiaDeedOpen")
		net.WriteEntity(deed)
		net.WriteBool(isOwner)
		net.WriteBool(property.owner != nil and property.keys[character:GetID()] != nil)
		net.WriteUInt(math.floor(property.price * ix.config.Get("mafiaPropertySellPercent", 60) / 100), 32)
		net.WriteUInt(table.Count(property.doors), 8)
		net.WriteUInt(#property.stoves, 8)

		-- The owner sees who has keys and who's close enough to be given one.
		if (isOwner) then
			local holders = {}

			for charID, name in SortedPairs(property.keys) do
				holders[#holders + 1] = {charID, name}
			end

			net.WriteUInt(#holders, 8)

			for _, holder in ipairs(holders) do
				net.WriteUInt(holder[1], 32)
				net.WriteString(holder[2])
			end

			local people = {}

			for _, other in ipairs(NearbyPeople(client, deed)) do
				if (!property.keys[other:GetCharacter():GetID()]) then
					people[#people + 1] = other
				end
			end

			net.WriteUInt(#people, 8)

			for _, other in ipairs(people) do
				net.WriteEntity(other)
				net.WriteString(other:GetCharacter():GetName())
			end
		end
	net.Send(client)
end

local actions = {}

function actions.buy(client, character, id, property)
	if (property.owner) then
		return "It isn't for sale."
	end

	if (CountOwned(character) >= ix.config.Get("mafiaPropertyLimit", 1)) then
		return "You can't own any more property."
	end

	if (!character:HasMoney(property.price)) then
		return "You need " .. ix.currency.Get(property.price) .. " on you."
	end

	character:TakeMoney(property.price)
	SetOwner(id, character)
	ix.log.Add(client, "mafiaFood", "bought " .. property.name .. " for " .. property.price .. ".")

	return "The keys to " .. property.name .. " are yours."
end

function actions.sell(client, character, id, property)
	if (!ix.food.IsOwner(character, property)) then
		return "It isn't yours to sell."
	end

	local value = math.floor(property.price * ix.config.Get("mafiaPropertySellPercent", 60) / 100)

	SetOwner(id, nil)

	if (value > 0) then
		character:GiveMoney(value)
	end

	ix.log.Add(client, "mafiaFood", "sold " .. property.name .. " back for " .. value .. ".")

	return "You sold " .. property.name .. " for " .. ix.currency.Get(value) .. ". The locks get changed tonight."
end

function actions.givekey(client, character, id, property)
	local target = net.ReadEntity()

	if (!ix.food.IsOwner(character, property)) then
		return "It isn't yours."
	end

	local deed = client.ixMafiaDeed

	if (!IsValid(target) or !target:IsPlayer() or !target:GetCharacter() or target == client
		or target:GetPos():DistToSqr(deed:GetPos()) > KEY_DISTANCE) then
		return "They need to be standing here."
	end

	if (table.Count(property.keys) >= ix.config.Get("mafiaPropertyKeyLimit", 6)) then
		return "That's as many keys as you can cut."
	end

	local targetCharacter = target:GetCharacter()

	property.keys[targetCharacter:GetID()] = targetCharacter:GetName()
	Save()

	target:Notify(character:GetName() .. " gave you a key to " .. property.name .. ".")
	ix.log.Add(client, "mafiaFood", "gave " .. targetCharacter:GetName() .. " a key to " .. property.name .. ".")

	return "You gave " .. targetCharacter:GetName() .. " a key."
end

function actions.takekey(client, character, id, property)
	local charID = net.ReadUInt(32)

	if (!ix.food.IsOwner(character, property)) then
		return "It isn't yours."
	end

	local name = property.keys[charID]

	if (!name) then
		return
	end

	property.keys[charID] = nil
	Save()

	local holder = ix.char.loaded[charID]
	local holderClient = holder and holder:GetPlayer()

	if (IsValid(holderClient) and holderClient:GetCharacter() == holder) then
		holderClient:Notify(character:GetName() .. " took back your key to " .. property.name .. ".")
	end

	ix.log.Add(client, "mafiaFood", "took " .. name .. "'s key to " .. property.name .. ".")

	return "You took " .. name .. "'s key back."
end

net.Receive("ixMafiaDeedAction", function(_, client)
	local action = actions[net.ReadString()]
	local character = client:GetCharacter()
	local deed = client.ixMafiaDeed

	if (!action or !character or client:IsRestricted()) then
		return
	end

	if ((client.ixMafiaNextDeed or 0) > CurTime()) then
		return
	end

	client.ixMafiaNextDeed = CurTime() + 0.5

	if (!IsValid(deed) or !client:Alive() or client:GetPos():DistToSqr(deed:GetPos()) > USE_DISTANCE) then
		client:NotifyLocalized("mafiaTooFar")
		return
	end

	local id = deed:GetPropertyID()
	local property = PLUGIN.properties[id]

	if (!property) then
		return
	end

	ix.org.Reply(client, action(client, character, id, property))

	if (IsValid(deed)) then
		ix.food.OpenDeed(client, deed) -- refresh the window
	end
end)

--[[ Activity and repossession ]]

local function MarkSeen(character)
	local changed = false

	for _, property in pairs(PLUGIN.properties) do
		if (property.owner == character:GetID()) then
			property.lastSeen = os.time()
			changed = true
		end
	end

	return changed
end

function PLUGIN:PlayerLoadedCharacter(client, character)
	client:SetLocalVar("mafiaFed", nil)

	if (MarkSeen(character)) then
		Schema.SaveSoon(self)
	end
end

function ix.food.Repossess()
	local days = ix.config.Get("mafiaPropertyInactiveDays", 14)

	if (days <= 0) then
		return
	end

	-- Owners playing right now are active, however long ago they loaded in.
	for _, client in ipairs(player.GetAll()) do
		if (client:GetCharacter()) then
			MarkSeen(client:GetCharacter())
		end
	end

	local cutoff = os.time() - days * DAY

	for id, property in pairs(PLUGIN.properties) do
		if (property.owner and (property.lastSeen or 0) < cutoff) then
			ix.log.AddRaw("The city took back " .. property.name .. " from " .. (property.ownerName or "?") .. " (inactive).")
			SetOwner(id, nil)
		end
	end
end

timer.Create("ixMafiaPropertyCheck", 3600, 0, function()
	ix.food.Repossess()
	PLUGIN:SaveData()
end)

--[[ Saving ]]

function PLUGIN:SaveData()
	local properties = {}

	for id, property in pairs(self.properties) do
		local doors = {}

		for mapID in pairs(property.doors) do
			doors[#doors + 1] = mapID
		end

		local keys = {}

		for charID, name in pairs(property.keys) do
			keys[#keys + 1] = {charID, name}
		end

		properties[#properties + 1] = {
			id = id,
			name = property.name,
			price = property.price,
			doors = doors,
			deed = property.deed,
			stoves = property.stoves,
			owner = property.owner,
			ownerName = property.ownerName,
			keys = keys,
			lastSeen = property.lastSeen
		}
	end

	self:SetData({
		properties = properties,
		nextID = self.nextPropertyID,
		suppliers = ix.food.SupplierData and ix.food.SupplierData() or {}
	})
end

function PLUGIN:LoadData()
	local data = self:GetData() or {}

	self.properties = {}
	self.nextPropertyID = tonumber(data.nextID) or 1

	for _, info in ipairs(data.properties or {}) do
		local doors, keys = {}, {}

		for _, mapID in ipairs(info.doors or {}) do
			doors[mapID] = true
		end

		for _, entry in ipairs(info.keys or {}) do
			keys[entry[1]] = entry[2]
		end

		self.properties[info.id] = {
			name = info.name,
			price = info.price or 0,
			doors = doors,
			deed = info.deed,
			stoves = info.stoves or {},
			owner = info.owner,
			ownerName = info.ownerName,
			keys = keys,
			lastSeen = info.lastSeen or os.time()
		}

		self.nextPropertyID = math.max(self.nextPropertyID, info.id + 1)
	end

	for id, property in pairs(self.properties) do
		SpawnDeed(id)

		for _, stove in ipairs(property.stoves) do
			ix.food.SpawnStove(id, stove)
		end
	end

	if (ix.food.LoadSuppliers) then
		ix.food.LoadSuppliers(data.suppliers or {})
	end

	ix.food.Repossess()
end

--[[
	SERVER ONLY. Properties: named groups of map doors, owned by a faction, optionally shared with
	other factions. Everything is kept here, by the doors' map creation IDs, and never in a
	networked variable, so the server alone decides who learns what. Helix's double doors
	(ixParent / ixChildren) count as their parent door.

	  property = {id, name, faction = uniqueID or nil, doors = {[mapID] = true}, shared = {[uniqueID] = true}}

	Other plugins use:
	  ix.mafiaDoors.Get(id) / ix.mafiaDoors.ForDoor(door)    the property, or nil
	  ix.mafiaDoors.IsOwner(character, property)             in the owning faction
	  ix.mafiaDoors.CanEnter(character, property)            owning or shared faction
	  ix.mafiaDoors.FactionOwnsAny(factionIndex)
	  ix.mafiaDoors.Nearest(position, range)                 property with a door closest to a spot
	  hook "MafiaPropertyRemoved" (id)                        a property was deleted
	  hook "MafiaPropertyChanged" ()                          doors, owners or properties changed
]]

local PLUGIN = PLUGIN

util.AddNetworkString("ixMafiaDoorOwners")

ix.mafiaDoors = ix.mafiaDoors or {}
PLUGIN.properties = PLUGIN.properties or {} -- [id] = property
PLUGIN.byDoor = PLUGIN.byDoor or {} -- [map creation ID] = property id
PLUGIN.nextID = PLUGIN.nextID or 1
PLUGIN.keypads = PLUGIN.keypads or {} -- [map creation ID] = {side, code, faction}, see sv_keypad.lua

local function Root(door)
	return IsValid(door.ixParent) and door.ixParent or door
end

-- The map creation ID a door is saved by (its parent's for a double door), or nil.
function ix.mafiaDoors.DoorID(door)
	if (!IsValid(door) or !door:IsDoor()) then
		return nil
	end

	local id = Root(door):MapCreationID()

	return (id and id >= 0) and id or nil
end

local DoorID = ix.mafiaDoors.DoorID

function ix.mafiaDoors.Save()
	local list = {}

	for id, property in pairs(PLUGIN.properties) do
		list[#list + 1] = {
			id = id,
			name = property.name,
			faction = property.faction,
			doors = table.GetKeys(property.doors),
			shared = table.GetKeys(property.shared)
		}
	end

	-- Doors an admin lets take a code, and their codes (sv_keypad.lua).
	local keypads = {}

	for mapID, entry in SortedPairs(PLUGIN.keypads) do
		keypads[#keypads + 1] = {door = mapID, side = entry.side, code = entry.code, faction = entry.faction}
	end

	PLUGIN:SetData({version = 2, nextID = PLUGIN.nextID, properties = list, keypads = keypads})
end

local Save = ix.mafiaDoors.Save

function ix.mafiaDoors.Get(id)
	return PLUGIN.properties[tonumber(id) or -1]
end

function ix.mafiaDoors.ForDoor(door)
	local id = DoorID(door)

	return id and PLUGIN.properties[PLUGIN.byDoor[id]] or nil
end

function ix.mafiaDoors.All()
	return PLUGIN.properties
end

function ix.mafiaDoors.OwnerFaction(property)
	return property and property.faction and ix.faction.teams[property.faction] or nil
end

-- The faction table that owns this door, or nil.
function ix.mafiaDoors.GetOwner(door)
	return ix.mafiaDoors.OwnerFaction(ix.mafiaDoors.ForDoor(door))
end

local function FactionOf(character)
	return character and ix.faction.indices[character:GetFaction()]
end

function ix.mafiaDoors.IsOwner(character, property)
	local faction = FactionOf(character)

	return faction != nil and property != nil and property.faction == faction.uniqueID
end

function ix.mafiaDoors.IsGuest(character, property)
	local faction = FactionOf(character)

	return faction != nil and property != nil and property.faction != nil and property.shared[faction.uniqueID] == true
end

function ix.mafiaDoors.CanEnter(character, property)
	return ix.mafiaDoors.IsOwner(character, property) or ix.mafiaDoors.IsGuest(character, property)
end

function ix.mafiaDoors.OwnedBy(factionIndex)
	local faction = ix.faction.indices[factionIndex]
	local list = {}

	for id, property in SortedPairs(PLUGIN.properties) do
		if (faction and property.faction == faction.uniqueID) then
			list[#list + 1] = property
		end
	end

	return list
end

function ix.mafiaDoors.FactionOwnsAny(factionIndex)
	return #ix.mafiaDoors.OwnedBy(factionIndex) > 0
end

-- Each valid door entity of a property, both halves of double doors included.
function ix.mafiaDoors.Entities(property)
	local list = {}

	for mapID in pairs(property.doors) do
		local door = ents.GetMapCreatedEntity(mapID)

		if (IsValid(door)) then
			list[#list + 1] = door

			for childID in pairs(door.ixChildren or {}) do
				local child = ents.GetMapCreatedEntity(childID)

				if (IsValid(child)) then
					list[#list + 1] = child
				end
			end
		end
	end

	return list
end

-- The property with a door nearest to position, within range.
function ix.mafiaDoors.Nearest(position, range)
	local best, bestDistance

	for id, property in pairs(PLUGIN.properties) do
		for _, door in ipairs(ix.mafiaDoors.Entities(property)) do
			local distance = door:GetPos():DistToSqr(position)

			if (distance <= range * range and (!bestDistance or distance < bestDistance)) then
				best, bestDistance = property, distance
			end
		end
	end

	return best
end

--[[ What each player is told ]]

-- Why this player may know who owns a property: "member", "guest", "public" or nil.
local function Relation(character, property)
	local owner = ix.mafiaDoors.OwnerFaction(property)

	if (!owner or !character) then
		return nil
	end

	if (character:GetFaction() == owner.index) then
		return "member"
	elseif (ix.mafiaDoors.IsGuest(character, property)) then
		return "guest"
	elseif (owner.publicDoors == true) then
		return "public"
	end
end

function ix.mafiaDoors.CanSee(client, property)
	local character = IsValid(client) and client:GetCharacter()

	return Relation(character, property) != nil
end

-- Each player gets only the properties they may know about: owner, name, and the door entities.
function ix.mafiaDoors.SendTo(client)
	local character = IsValid(client) and client:GetCharacter()

	if (!character) then
		return
	end

	local list = {}

	for _, property in SortedPairs(PLUGIN.properties) do
		local relation = Relation(character, property)

		if (relation) then
			local doors = ix.mafiaDoors.Entities(property)

			if (#doors > 0) then
				list[#list + 1] = {property, relation == "guest", doors}
			end
		end
	end

	net.Start("ixMafiaDoorOwners")
		net.WriteUInt(#list, 10)

		for _, entry in ipairs(list) do
			net.WriteUInt(ix.mafiaDoors.OwnerFaction(entry[1]).index, 8)
			net.WriteString(entry[1].name)
			net.WriteBool(entry[2])
			net.WriteUInt(#entry[3], 8)

			for _, door in ipairs(entry[3]) do
				net.WriteUInt(door:EntIndex(), 16)
			end
		end
	net.Send(client)
end

function ix.mafiaDoors.SendAll()
	for _, client in player.Iterator() do
		ix.mafiaDoors.SendTo(client)
	end
end

--[[ Changing properties. Each of these saves and tells everyone what they may now see. ]]

local function Detach(mapID)
	local id = PLUGIN.byDoor[mapID]
	local property = PLUGIN.properties[id]

	PLUGIN.byDoor[mapID] = nil

	if (property) then
		property.doors[mapID] = nil
	end

	return property
end

local function Attach(property, mapID)
	local old = PLUGIN.byDoor[mapID]

	if (old != property.id) then
		Detach(mapID)
	end

	property.doors[mapID] = true
	PLUGIN.byDoor[mapID] = property.id

	-- Helix's F2 door menu writes this table; it was never set on faction doors.
	local door = ents.GetMapCreatedEntity(mapID)

	if (IsValid(door)) then
		door.ixAccess = door.ixAccess or {}
	end
end

local function RemoveRaw(property)
	for mapID in pairs(property.doors) do
		if (PLUGIN.byDoor[mapID] == property.id) then
			PLUGIN.byDoor[mapID] = nil
		end
	end

	PLUGIN.properties[property.id] = nil
	hook.Run("MafiaPropertyRemoved", property.id)
	hook.Run("MafiaPropertyChanged")
end

-- Creates a property (or rewrites an existing one) from a set of door map IDs.
-- Doors taken from other properties leave them; one left with no doors is deleted.
function ix.mafiaDoors.Set(id, name, factionID, mapIDs)
	local property = id and PLUGIN.properties[id]

	if (!property) then
		id = PLUGIN.nextID
		PLUGIN.nextID = id + 1
		property = {id = id, doors = {}, shared = {}}
		PLUGIN.properties[id] = property
	end

	property.name = name

	if (property.faction != factionID) then
		property.shared = {}
	end

	property.faction = factionID

	for mapID in pairs(table.Copy(property.doors)) do
		if (!mapIDs[mapID]) then
			Detach(mapID)
		end
	end

	local emptied = {}

	for mapID in pairs(mapIDs) do
		local other = PLUGIN.properties[PLUGIN.byDoor[mapID]]

		Attach(property, mapID)

		if (other and other != property and table.IsEmpty(other.doors)) then
			emptied[other] = true
		end
	end

	for other in pairs(emptied) do
		RemoveRaw(other)
	end

	hook.Run("MafiaPropertyChanged")
	Save()
	ix.mafiaDoors.SendAll()

	return property
end

function ix.mafiaDoors.Remove(property)
	RemoveRaw(property)
	Save()
	ix.mafiaDoors.SendAll()
end

-- faction = a faction table or nil (nobody). Sharing is cleared when the owner changes.
function ix.mafiaDoors.SetFaction(property, faction)
	local uniqueID = faction and faction.uniqueID or nil

	if (property.faction != uniqueID) then
		property.shared = {}
	end

	property.faction = uniqueID
	hook.Run("MafiaPropertyChanged")
	Save()
	ix.mafiaDoors.SendAll()
end

function ix.mafiaDoors.SetShared(property, faction, bShared)
	property.shared[faction.uniqueID] = bShared or nil
	Save()
	ix.mafiaDoors.SendAll()
end

-- Old helper kept for /DoorSetFaction: gives the door's property to a faction, or makes the
-- door a property of its own. Returns false for doors that aren't part of the map.
function ix.mafiaDoors.SetOwner(door, faction)
	local mapID = DoorID(door)

	if (!mapID) then
		return false
	end

	local property = ix.mafiaDoors.ForDoor(door)

	if (property) then
		ix.mafiaDoors.SetFaction(property, faction)
	elseif (faction) then
		ix.mafiaDoors.Set(nil, faction.name .. " door", faction.uniqueID, {[mapID] = true})
	end

	return true
end

--[[ Loading, and doors set up before properties existed ]]

local function Load(data)
	PLUGIN.properties, PLUGIN.byDoor = {}, {}
	PLUGIN.nextID = 1

	local list = data.properties

	-- Version 1 saved one faction per door: each becomes a one-door property.
	if (!list) then
		list = {}

		for i, entry in ipairs(data) do
			local faction = ix.faction.teams[entry.faction or ""]

			if (faction and tonumber(entry.id)) then
				list[#list + 1] = {id = i, name = faction.name .. " door", faction = entry.faction, doors = {tonumber(entry.id)}}
			end
		end
	end

	for _, info in ipairs(list) do
		local id = tonumber(info.id)

		if (id and !PLUGIN.properties[id]) then
			local property = {id = id, name = info.name or ("Property " .. id), doors = {}, shared = {}}

			-- A faction file that was removed leaves the property unowned rather than broken.
			property.faction = ix.faction.teams[info.faction or ""] and info.faction or nil

			for _, uniqueID in ipairs(info.shared or {}) do
				if (ix.faction.teams[uniqueID]) then
					property.shared[uniqueID] = true
				end
			end

			PLUGIN.properties[id] = property

			for _, mapID in ipairs(info.doors or {}) do
				mapID = tonumber(mapID)

				if (mapID and !PLUGIN.byDoor[mapID]) then
					property.doors[mapID] = true
					PLUGIN.byDoor[mapID] = id
				end
			end

			PLUGIN.nextID = math.max(PLUGIN.nextID, id + 1)
		end
	end

	PLUGIN.nextID = math.max(PLUGIN.nextID, tonumber(data.nextID) or 1)

	PLUGIN.keypads = {}

	for _, info in ipairs(data.keypads or {}) do
		local mapID = tonumber(info.door)

		if (mapID) then
			PLUGIN.keypads[mapID] = {
				side = info.side == -1 and -1 or 1,
				code = isstring(info.code) and info.code or nil,
				faction = isstring(info.faction) and info.faction or nil
			}
		end
	end
end

-- Helix keeps faction doors in a networked variable every player receives. Move any such door
-- here as a one-door property (the first start after this plugin is added) and clear it.
local function TakeOverHelixDoors()
	local changed = false

	for _, door in ents.Iterator() do
		if (door:IsDoor() and door:GetNetVar("faction")) then
			local faction = ix.faction.indices[door:GetNetVar("faction")]
			local mapID = DoorID(door)

			if (faction and mapID and !PLUGIN.byDoor[mapID]) then
				local id = PLUGIN.nextID
				PLUGIN.nextID = id + 1
				PLUGIN.properties[id] = {id = id, name = faction.name .. " door", faction = faction.uniqueID, doors = {}, shared = {}}
				Attach(PLUGIN.properties[id], mapID)
				changed = true
			end

			door:SetNetVar("faction", nil)
			door.ixFactionID = nil
		end
	end

	if (changed) then
		Save()
	end
end

function PLUGIN:LoadData()
	Load(self:GetData() or {})

	-- Helix's doors plugin loads its data in the same hook; let it finish first.
	timer.Simple(0, function()
		for mapID in pairs(PLUGIN.byDoor) do
			local door = ents.GetMapCreatedEntity(mapID)

			if (IsValid(door)) then
				door.ixAccess = door.ixAccess or {}
			end
		end

		TakeOverHelixDoors()
		ix.mafiaDoors.SendAll()
		hook.Run("MafiaPropertyChanged") -- drops codes left by an owner that's gone, locks coded doors
	end)
end

function PLUGIN:PlayerLoadedCharacter(client, character)
	client.ixMafiaPropSel, client.ixMafiaPropEditing = nil, nil -- the admin tool's selection
	ix.mafiaDoors.SendTo(client)
end

function PLUGIN:CharacterVarChanged(character, key, oldValue, value)
	if (key == "faction" and oldValue != value) then
		ix.mafiaDoors.SendTo(character:GetPlayer())
	end
end

-- Members of the owning faction and of factions it shares with have access, for whatever lock
-- or key system asks Helix's CanPlayerAccessDoor.
function PLUGIN:CanPlayerAccessDoor(client, door, access)
	if (ix.mafiaDoors.CanEnter(client:GetCharacter(), ix.mafiaDoors.ForDoor(door))) then
		return true
	end
end

-- Property doors can't be bought with Helix's /DoorBuy.
function PLUGIN:InitializedPlugins()
	local command = ix.command.list["doorbuy"]

	if (command and !command.mafiaDoorsWrapped) then
		local run = command.OnRun
		command.mafiaDoorsWrapped = true

		command.OnRun = function(this, client, ...)
			if (ix.mafiaDoors.ForDoor(client:GetEyeTrace().Entity)) then
				return "@dNotAllowedToOwn"
			end

			return run(this, client, ...)
		end
	end
end

function ix.mafiaDoors.FindFaction(name)
	name = name:lower()

	for uniqueID, faction in pairs(ix.faction.teams) do
		if (uniqueID:lower() == name or faction.name:lower() == name) then
			return faction
		end
	end

	for uniqueID, faction in pairs(ix.faction.teams) do
		if (ix.util.StringMatches(uniqueID, name) or ix.util.StringMatches(faction.name, name)) then
			return faction
		end
	end
end

ix.log.AddType("mafiaDoors", function(client, text)
	return string.format("%s %s.", IsValid(client) and client:Name() or "The server", text)
end)

--[[
	SERVER ONLY. Faction door ownership.
	Owners are kept here, by the door's map creation ID, and never in a networked variable, so the
	server alone decides who learns them. Helix's double doors (ixParent / ixChildren) share their
	parent's owner.
]]

local PLUGIN = PLUGIN

util.AddNetworkString("ixMafiaDoorOwners")

ix.mafiaDoors = ix.mafiaDoors or {}
PLUGIN.owners = PLUGIN.owners or {} -- [map creation ID] = faction uniqueID

local function Root(door)
	return IsValid(door.ixParent) and door.ixParent or door
end

local function DoorID(door)
	local id = Root(door):MapCreationID()

	return (id and id >= 0) and id or nil
end

local function Save()
	local data = {}

	for id, faction in pairs(PLUGIN.owners) do
		data[#data + 1] = {id = id, faction = faction}
	end

	PLUGIN:SetData(data)
end

-- The faction table that owns this door, or nil.
function ix.mafiaDoors.GetOwner(door)
	local id = IsValid(door) and door:IsDoor() and DoorID(door)
	local uniqueID = id and PLUGIN.owners[id]

	return uniqueID and ix.faction.teams[uniqueID] or nil
end

-- May this player be told that faction owns a door?
function ix.mafiaDoors.CanSee(client, faction)
	local character = IsValid(client) and client:GetCharacter()

	if (!character or !faction) then
		return false
	end

	return faction.publicDoors == true or character:GetFaction() == faction.index
end

-- Each player gets the list of doors (entity index -> faction index) they may see, nothing else.
function ix.mafiaDoors.SendTo(client)
	if (!IsValid(client) or !client:GetCharacter()) then
		return
	end

	local list = {}

	for id, uniqueID in pairs(PLUGIN.owners) do
		local faction = ix.faction.teams[uniqueID]
		local door = ents.GetMapCreatedEntity(id)

		if (IsValid(door) and ix.mafiaDoors.CanSee(client, faction)) then
			list[#list + 1] = {door:EntIndex(), faction.index}

			for childID in pairs(door.ixChildren or {}) do
				local child = ents.GetMapCreatedEntity(childID)

				if (IsValid(child)) then
					list[#list + 1] = {child:EntIndex(), faction.index}
				end
			end
		end
	end

	net.Start("ixMafiaDoorOwners")
		net.WriteUInt(#list, 12)

		for _, entry in ipairs(list) do
			net.WriteUInt(entry[1], 16)
			net.WriteUInt(entry[2], 8)
		end
	net.Send(client)
end

function ix.mafiaDoors.SendAll()
	for _, client in player.Iterator() do
		ix.mafiaDoors.SendTo(client)
	end
end

-- faction = a faction table, or nil to clear. Returns false for doors that aren't part of the map.
function ix.mafiaDoors.SetOwner(door, faction)
	local id = DoorID(door)

	if (!id) then
		return false
	end

	PLUGIN.owners[id] = faction and faction.uniqueID or nil

	-- Helix's F2 door menu writes this table; faction doors never had one.
	local root = Root(door)
	root.ixAccess = root.ixAccess or {}

	Save()
	ix.mafiaDoors.SendAll()

	return true
end

-- Helix keeps faction doors in a networked variable that every player receives. Move any such
-- door here (once, the first start after this plugin is added) and clear the variable.
local function TakeOverHelixDoors()
	local changed = false

	for _, door in ents.Iterator() do
		if (door:IsDoor() and door:GetNetVar("faction")) then
			local faction = ix.faction.indices[door:GetNetVar("faction")]
			local id = DoorID(door)

			if (faction and id and !PLUGIN.owners[id]) then
				PLUGIN.owners[id] = faction.uniqueID
				Root(door).ixAccess = Root(door).ixAccess or {}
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
	self.owners = {}

	for _, entry in ipairs(self:GetData() or {}) do
		local id = tonumber(entry.id)

		if (id and entry.faction) then
			self.owners[id] = entry.faction
		end
	end

	-- Helix's doors plugin loads its data in the same hook; let it finish first.
	timer.Simple(0, function()
		TakeOverHelixDoors()
		ix.mafiaDoors.SendAll()
	end)
end

function PLUGIN:PlayerLoadedCharacter(client, character)
	ix.mafiaDoors.SendTo(client)
end

function PLUGIN:CharacterVarChanged(character, key, oldValue, value)
	if (key == "faction" and oldValue != value) then
		ix.mafiaDoors.SendTo(character:GetPlayer())
	end
end

-- Members of the owning faction have access, as with Helix's faction doors.
function PLUGIN:CanPlayerAccessDoor(client, door, access)
	local faction = ix.mafiaDoors.GetOwner(door)
	local character = client:GetCharacter()

	if (faction and character and character:GetFaction() == faction.index) then
		return true
	end
end

-- Helix refuses to sell faction doors by looking at the variable we clear, so refuse here instead.
function PLUGIN:InitializedPlugins()
	local command = ix.command.list["doorbuy"]

	if (command and !command.mafiaDoorsWrapped) then
		local run = command.OnRun
		command.mafiaDoorsWrapped = true

		command.OnRun = function(this, client, ...)
			if (ix.mafiaDoors.GetOwner(client:GetEyeTrace().Entity)) then
				return "@dNotAllowedToOwn"
			end

			return run(this, client, ...)
		end
	end
end

local function FindFaction(name)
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

-- Same name as Helix's command, so it replaces it (schema plugins load after Helix's own).
ix.command.Add("DoorSetFaction", {
	description = "Give the door you're looking at to a faction. No name clears it.",
	privilege = "Manage Doors",
	adminOnly = true,
	arguments = bit.bor(ix.type.text, ix.type.optional),
	OnRun = function(self, client, name)
		local door = client:GetEyeTrace().Entity

		if (!IsValid(door) or !door:IsDoor()) then
			return "Look at a door."
		end

		local faction

		if (name and name != "") then
			faction = FindFaction(name)

			if (!faction) then
				return "@invalidFaction"
			end
		end

		if (!ix.mafiaDoors.SetOwner(door, faction)) then
			return "That door isn't part of the map, so it can't be saved."
		end

		ix.log.Add(client, "mafiaDoors", faction and ("gave a door to " .. faction.name) or "cleared a door's faction")

		return faction and ("This door now belongs to " .. faction.name .. ".") or "This door no longer belongs to a faction."
	end
})

ix.log.AddType("mafiaDoors", function(client, text)
	return string.format("%s %s.", IsValid(client) and client:Name() or "The server", text)
end)

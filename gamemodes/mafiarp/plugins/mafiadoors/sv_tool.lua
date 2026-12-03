--[[
	SERVER ONLY. Setting properties up, for admins, with the physgun out:
	  R on a door         add it to your selection, or take it out again (selected doors glow)
	  Shift+R             open the property window for the selection: name it, pick the faction
	                      that owns it, save. With nothing selected, Shift+R on a door of an
	                      existing property selects all its doors and opens that property.
	The window only sends back a name, a faction and which button was pressed; the doors are the
	selection kept here, and everything is checked again.
	Admin commands: /DoorSetFaction, /PropertyList, /FactionSetHead.
]]

local PLUGIN = PLUGIN

util.AddNetworkString("ixMafiaPropSelection") -- server -> admin: the selected door entities
util.AddNetworkString("ixMafiaPropEditor")    -- server -> admin: the property window
util.AddNetworkString("ixMafiaPropEditorSave") -- admin -> server: save / delete / clear

local MAX_NAME = 48

local function IsStaff(client)
	return IsValid(client) and client:IsAdmin()
end

local function HoldingPhysgun(client)
	local weapon = client:GetActiveWeapon()

	return IsValid(weapon) and weapon:GetClass() == "weapon_physgun"
end

local function Selection(client)
	client.ixMafiaPropSel = client.ixMafiaPropSel or {}

	return client.ixMafiaPropSel
end

local function SendSelection(client)
	local list = {}

	for mapID in pairs(Selection(client)) do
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

	net.Start("ixMafiaPropSelection")
		net.WriteUInt(#list, 10)

		for _, door in ipairs(list) do
			net.WriteUInt(door:EntIndex(), 16)
		end
	net.Send(client)
end

local function ClearSelection(client)
	client.ixMafiaPropSel = {}
	client.ixMafiaPropEditing = nil
	SendSelection(client)
end

ix.mafiaDoors.ClearSelection = ClearSelection

local function LookedAtDoor(client)
	local door = client:GetEyeTrace().Entity

	return IsValid(door) and door:IsDoor() and door or nil
end

-- R: one door in or out of the selection.
function ix.mafiaDoors.ToggleDoor(client, door)
	local mapID = ix.mafiaDoors.DoorID(door)

	if (!mapID) then
		return "That door isn't part of the map, so it can't be saved."
	end

	local selection = Selection(client)
	selection[mapID] = !selection[mapID] or nil
	SendSelection(client)

	local property = ix.mafiaDoors.ForDoor(door)
	local count = table.Count(selection)

	return (selection[mapID] and "Selected" or "Unselected") .. " a door" ..
		(property and (" of " .. property.name) or "") .. ". " .. Schema.Count(count, "door") .. " selected."
end

-- The property most of the selection already belongs to, if any.
local function SelectionProperty(selection)
	local counts, best, bestCount = {}, nil, 0

	for mapID in pairs(selection) do
		local id = PLUGIN.byDoor[mapID]

		if (id) then
			counts[id] = (counts[id] or 0) + 1

			if (counts[id] > bestCount) then
				best, bestCount = id, counts[id]
			end
		end
	end

	return ix.mafiaDoors.Get(best)
end

-- Shift+R: the property window.
function ix.mafiaDoors.OpenEditor(client, door)
	local selection = Selection(client)

	if (table.IsEmpty(selection) and door) then
		local property = ix.mafiaDoors.ForDoor(door)

		if (property) then
			for mapID in pairs(property.doors) do
				selection[mapID] = true
			end

			SendSelection(client)
		end
	end

	if (table.IsEmpty(selection)) then
		return "Select some doors first: R on each door with the physgun."
	end

	local property = SelectionProperty(selection)
	client.ixMafiaPropEditing = property and property.id or 0

	local factions = {}

	for _, faction in ipairs(ix.faction.indices) do
		factions[#factions + 1] = {id = faction.uniqueID, name = faction.name}
	end

	local shared = {}

	for uniqueID in pairs(property and property.shared or {}) do
		shared[#shared + 1] = ix.faction.teams[uniqueID].name
	end

	table.sort(shared)

	net.Start("ixMafiaPropEditor")
		net.WriteString(util.TableToJSON({
			existing = property != nil,
			name = property and property.name or "",
			faction = property and property.faction or "",
			doors = table.Count(selection),
			had = property and table.Count(property.doors) or 0,
			shared = shared,
			factions = factions
		}))
	net.Send(client)
end

function PLUGIN:KeyPress(client, key)
	if (key != IN_RELOAD or !IsStaff(client) or !HoldingPhysgun(client)) then
		return
	end

	if ((client.ixMafiaNextPropKey or 0) > CurTime()) then
		return
	end

	client.ixMafiaNextPropKey = CurTime() + 0.25

	local door = LookedAtDoor(client)

	if (client:KeyDown(IN_SPEED)) then
		ix.org.Reply(client, ix.mafiaDoors.OpenEditor(client, door))
	elseif (door) then
		ix.org.Reply(client, ix.mafiaDoors.ToggleDoor(client, door))
	end
end

local editorActions = {}

function editorActions.save(client, property, request)
	local name = string.Trim(string.sub(tostring(request.name or ""), 1, MAX_NAME))
	local factionID = tostring(request.faction or "")
	local faction = ix.faction.teams[factionID]
	local selection = Selection(client)

	if (name == "") then
		return "Give the property a name."
	end

	if (factionID != "" and !faction) then
		return "@invalidFaction"
	end

	if (table.IsEmpty(selection)) then
		return "Select some doors first."
	end

	property = ix.mafiaDoors.Set(property and property.id, name, faction and faction.uniqueID or nil, selection)
	ClearSelection(client)

	ix.log.Add(client, "mafiaDoors", "saved the property " .. name .. " (" .. Schema.Count(table.Count(property.doors), "door") ..
		", " .. (faction and faction.name or "no owner") .. ")")

	return name .. " saved: " .. Schema.Count(table.Count(property.doors), "door") .. ", " ..
		(faction and ("owned by " .. faction.name) or "owned by nobody") .. "."
end

function editorActions.delete(client, property)
	if (!property) then
		return
	end

	ix.mafiaDoors.Remove(property)
	ClearSelection(client)
	ix.log.Add(client, "mafiaDoors", "deleted the property " .. property.name)

	return "Deleted " .. property.name .. ". Its doors belong to nobody."
end

function editorActions.clear(client)
	ClearSelection(client)

	return "Selection cleared."
end

net.Receive("ixMafiaPropEditorSave", function(_, client)
	local request = util.JSONToTable(net.ReadString() or "") or {}
	local action = editorActions[tostring(request.action or "")]
	local editing = client.ixMafiaPropEditing

	if (!action or !IsStaff(client) or editing == nil) then
		return
	end

	if ((client.ixMafiaNextPropSave or 0) > CurTime()) then
		return
	end

	client.ixMafiaNextPropSave = CurTime() + 0.5

	-- The property the window was opened for; it may have been deleted since.
	local property = editing != 0 and ix.mafiaDoors.Get(editing) or nil

	if (editing != 0 and !property) then
		ClearSelection(client)
		ix.org.Reply(client, "That property is gone. Start again.")
		return
	end

	client.ixMafiaPropEditing = nil
	ix.org.Reply(client, action(client, property, request))
end)

--[[ Admin commands ]]

-- Same name as Helix's command, so it replaces it (schema plugins load after Helix's own), and
-- the door's owner never goes into Helix's broadcast variable.
ix.command.Add("DoorSetFaction", {
	description = "Give the property this door belongs to (or just this door) to a faction. No name: nobody owns it.",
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
			faction = ix.mafiaDoors.FindFaction(name)

			if (!faction) then
				return "@invalidFaction"
			end
		end

		if (!ix.mafiaDoors.SetOwner(door, faction)) then
			return "That door isn't part of the map, so it can't be saved."
		end

		local property = ix.mafiaDoors.ForDoor(door)

		ix.log.Add(client, "mafiaDoors", (faction and ("gave " .. (property and property.name or "a door") .. " to " .. faction.name))
			or ("left " .. (property and property.name or "a door") .. " with no owner"))

		return faction and ((property and property.name or "This door") .. " now belongs to " .. faction.name .. ".")
			or "This door no longer belongs to a faction."
	end
})

ix.command.Add("PropertyList", {
	description = "List every property, its owner, doors and who it's shared with.",
	adminOnly = true,
	OnRun = function(self, client)
		local lines = {}

		for id, property in SortedPairs(ix.mafiaDoors.All()) do
			local owner = ix.mafiaDoors.OwnerFaction(property)
			local shared = {}

			for uniqueID in pairs(property.shared) do
				shared[#shared + 1] = ix.faction.teams[uniqueID].name
			end

			table.sort(shared)
			lines[#lines + 1] = string.format("#%d %s: %s, %s%s", id, property.name, owner and owner.name or "nobody",
				Schema.Count(table.Count(property.doors), "door"), #shared > 0 and (", shared with " .. table.concat(shared, ", ")) or "")
		end

		return Schema.PrintLines(client, #lines > 0 and table.concat(lines, "\n") or
			"There are no properties. With the physgun out, R on doors to select them, then Shift+R.")
	end
})

ix.command.Add("FactionSetHead", {
	description = "Make a character the head of their faction for properties (sharing and selling), or stop them being it.",
	adminOnly = true,
	arguments = ix.type.character,
	OnRun = function(self, client, character)
		local bHead = !character:GetData("mafiaHead", false)

		character:SetData("mafiaHead", bHead or nil)
		ix.log.Add(client, "mafiaDoors", (bHead and "made " or "removed ") .. character:GetName() ..
			(bHead and " head of their faction" or " as head of their faction"))

		return character:GetName() .. (bHead and " now runs their faction's properties." or " no longer runs their faction's properties.") ..
			(ix.org.IsLeader(character) and !bHead and " They still can as their faction's top rank." or "")
	end
})

--[[
	SERVER ONLY. Door codes.

	An admin lets a door take a code: /DoorKeypad while looking at it, standing on the outside with
	the door shut (that's how the door knows which side is outside). Run it again to take it away.

	The head of the faction that owns the door's property can then look at the door and, from the
	C menu, put a code on it, change it or take it off. While a code is on, the door locks itself:
	  - from outside, anyone opens it by looking at it and punching in the code (C menu)
	  - members of the owning faction, and of factions the property is shared with, walk straight in
	  - from inside, it opens for everyone, so nobody is shut in
	A few seconds after it opens it swings shut and locks again (also after a lockpick or keys).
	Three wrong codes in a row and the keypad ignores that person for a while.

	A code belongs to the faction that set it: when the property changes hands (or the door leaves
	it) the code is wiped and the door unlocked. Codes live only here and in the plugin's saved data.
	Members of the owning faction can read them in "Your faction's places".
]]

local PLUGIN = PLUGIN

local RELOCK_SECONDS = 6
local MAX_FAILS = 3
local FAIL_LOCKOUT = 30
local CODE_MIN, CODE_MAX = 3, 8

local Root = function(door)
	return IsValid(door.ixParent) and door.ixParent or door
end

local function Entry(door)
	local mapID = ix.mafiaDoors.DoorID(door)

	return mapID and PLUGIN.keypads[mapID] or nil, mapID
end

-- The door's code, if it has one that still counts: the faction that set it owns the door.
local function ActiveCode(door)
	local entry = Entry(door)
	local property = ix.mafiaDoors.ForDoor(door)

	if (entry and entry.code and property and property.faction == entry.faction) then
		return entry.code, property
	end
end

ix.mafiaDoors.KeypadCode = ActiveCode

function ix.mafiaDoors.KeypadAllowed(door)
	return Entry(door) != nil
end

-- Both halves of a double door.
local function Halves(door)
	local root = Root(door)
	local list = {root}

	for childID in pairs(root.ixChildren or {}) do
		local child = ents.GetMapCreatedEntity(childID)

		if (IsValid(child)) then
			list[#list + 1] = child
		end
	end

	return list
end

local function IsLocked(door)
	return Root(door):GetInternalVariable("m_bLocked") == true
end

local function Lock(door)
	for _, half in ipairs(Halves(door)) do
		half:Fire("close")
		half:Fire("lock", "", 0.5)
	end
end

local function Unlock(door)
	for _, half in ipairs(Halves(door)) do
		half:Fire("unlock")
	end
end

-- Which side of the door a spot is on: 1 or -1, along the door's thinnest side (its face).
local function SideOf(door, position)
	local root = Root(door)
	local size = root:OBBMaxs() - root:OBBMins()
	local normal = math.abs(size.x) <= math.abs(size.y) and root:GetForward() or root:GetRight()

	return (position - root:WorldSpaceCenter()):Dot(normal) >= 0 and 1 or -1
end

local function IsOutside(client, door, entry)
	return SideOf(door, client:GetPos()) == entry.side
end

-- Shuts and locks the door a few seconds from now, if it still has a code then.
local function QueueRelock(door)
	local root = Root(door)
	local name = "ixMafiaKeypad" .. root:EntIndex()

	timer.Create(name, RELOCK_SECONDS, 1, function()
		if (IsValid(root) and ActiveCode(root)) then
			Lock(root)
		end
	end)
end

-- Unlocks the door and swings it open for this player, then relocks it later.
local function Open(client, door)
	Unlock(door)

	door:Fire("use", "", 0.1, client, client)

	QueueRelock(door)
end

-- Wipes codes the door's owner didn't set (sold, or the door left the property), and makes sure
-- every door with a code is locked.
local function Sweep()
	local changed = false

	for mapID, entry in pairs(PLUGIN.keypads) do
		local door = ents.GetMapCreatedEntity(mapID)

		if (entry.code) then
			local property = PLUGIN.properties[PLUGIN.byDoor[mapID]]

			if (!property or property.faction != entry.faction) then
				entry.code, entry.faction = nil, nil
				changed = true

				if (IsValid(door)) then
					Unlock(door)
				end
			elseif (IsValid(door) and !IsLocked(door)) then
				Lock(door)
			end
		end
	end

	if (changed) then
		ix.mafiaDoors.Save()
	end
end

function PLUGIN:MafiaPropertyChanged()
	Sweep()
end

function PLUGIN:PlayerUse(client, door)
	if (!IsValid(door) or !door:IsDoor()) then
		return
	end

	local code, property = ActiveCode(door)

	if (!code) then
		return
	end

	-- Open by keys or a lockpick: it still locks itself again.
	if (!IsLocked(door)) then
		if (!timer.Exists("ixMafiaKeypad" .. Root(door):EntIndex())) then
			QueueRelock(door)
		end

		return
	end

	-- PlayerUse can come every tick while E is held.
	if ((client.ixMafiaNextKeypadUse or 0) > CurTime()) then
		return false
	end

	client.ixMafiaNextKeypadUse = CurTime() + 1

	if (client:IsRestricted()) then
		return false
	end

	local entry = Entry(door)

	if (!IsOutside(client, door, entry) or ix.mafiaDoors.CanEnter(client:GetCharacter(), property)) then
		Open(client, door)
		return false
	end

	door:EmitSound("doors/handle_pushbar_locked1.wav", 55)
	client:Notify("It's locked. There's a keypad: look at it and press C.")

	return false
end

--[[ The C menu, looking at a door ]]

local function IsDoorWithKeypad(client, door)
	return IsValid(door) and door:IsDoor() and Entry(door) != nil
end

-- The head of the faction that owns this door's property.
local function RunsDoor(client, door)
	if (!IsDoorWithKeypad(client, door)) then
		return false
	end

	local character = client:GetCharacter()

	return ix.mafiaDoors.IsHead(character) and ix.mafiaDoors.IsOwner(character, ix.mafiaDoors.ForDoor(door))
end

local function CleanCode(text)
	text = string.Trim(tostring(text or ""))

	if (!text:match("^%d+$") or #text < CODE_MIN or #text > CODE_MAX) then
		return nil
	end

	return text
end

ix.interact.Add("doorCodeEnter", {
	target = "entity",
	section = "Door",
	order = 10,
	label = "Punch in the code",
	reach = 96,
	Show = function(client, door)
		return IsDoorWithKeypad(client, door) and ActiveCode(door) != nil and IsLocked(door)
	end,
	fields = {
		{key = "code", type = "text", label = "Code", max = CODE_MAX}
	},
	Run = function(client, door, values)
		local code, property = ActiveCode(door)
		local mapID = ix.mafiaDoors.DoorID(door)

		client.ixMafiaKeypadFails = client.ixMafiaKeypadFails or {}

		local fails = client.ixMafiaKeypadFails[mapID]

		if (fails and fails.lockedUntil and fails.lockedUntil > CurTime()) then
			door:EmitSound("buttons/button10.wav", 55)
			return "The keypad won't take anything right now."
		end

		if (string.Trim(tostring(values.code or "")) != code) then
			fails = (fails and !fails.lockedUntil) and fails or {count = 0}
			fails.count = fails.count + 1

			if (fails.count >= MAX_FAILS) then
				fails.lockedUntil = CurTime() + FAIL_LOCKOUT
			end

			client.ixMafiaKeypadFails[mapID] = fails
			door:EmitSound("buttons/button10.wav", 55)

			return fails.lockedUntil and "Wrong code. The keypad stops answering." or "Wrong code."
		end

		client.ixMafiaKeypadFails[mapID] = nil
		door:EmitSound("buttons/button9.wav", 55)
		Open(client, door)
		ix.log.Add(client, "mafiaDoors", "opened a door of " .. property.name .. " with its code")
	end
})

ix.interact.Add("doorCodeSet", {
	target = "entity",
	section = "Door",
	order = 20,
	label = function(client, door)
		return ActiveCode(door) and "Change the door code" or "Put a code on this door"
	end,
	reach = 96,
	Show = RunsDoor,
	fields = {
		{key = "code", type = "text", label = "Code (" .. CODE_MIN .. " to " .. CODE_MAX .. " digits)", max = CODE_MAX}
	},
	Run = function(client, door, values)
		local code = CleanCode(values.code)

		if (!code) then
			return "A code is " .. CODE_MIN .. " to " .. CODE_MAX .. " digits."
		end

		local entry = Entry(door)
		local property = ix.mafiaDoors.ForDoor(door)

		entry.code, entry.faction = code, property.faction
		ix.mafiaDoors.Save()
		Lock(door)

		-- Nobody gets locked out of a new code by their mistakes with the old one.
		for _, other in player.Iterator() do
			if (other.ixMafiaKeypadFails) then
				other.ixMafiaKeypadFails[ix.mafiaDoors.DoorID(door)] = nil
			end
		end

		ix.log.Add(client, "mafiaDoors", "set the code on a door of " .. property.name)

		return "The code is " .. code .. ". The door locks itself; your people walk straight in."
	end
})

ix.interact.Add("doorCodeClear", {
	target = "entity",
	section = "Door",
	order = 30,
	label = "Take the code off",
	reach = 96,
	Show = function(client, door)
		return RunsDoor(client, door) and ActiveCode(door) != nil
	end,
	Run = function(client, door)
		local entry = Entry(door)
		local property = ix.mafiaDoors.ForDoor(door)

		entry.code, entry.faction = nil, nil
		ix.mafiaDoors.Save()
		Unlock(door)
		ix.log.Add(client, "mafiaDoors", "took the code off a door of " .. property.name)

		return "No code on it now. It's unlocked."
	end
})

--[[ Admins ]]

ix.command.Add("DoorKeypad", {
	description = "Let the door you look at take a code from its owners, or stop it. Stand outside, door shut.",
	privilege = "Manage Doors",
	adminOnly = true,
	OnRun = function(self, client)
		local door = client:GetEyeTrace().Entity

		if (!IsValid(door) or !door:IsDoor()) then
			return "Look at a door."
		end

		local entry, mapID = Entry(door)

		if (!mapID) then
			return "That door isn't part of the map."
		end

		if (entry) then
			PLUGIN.keypads[mapID] = nil
			ix.mafiaDoors.Save()

			if (entry.code) then
				Unlock(door)
			end

			ix.log.Add(client, "mafiaDoors", "took the keypad off door " .. mapID)

			return "That door can't take a code any more" .. (entry.code and "; its code is gone and it's unlocked." or ".")
		end

		PLUGIN.keypads[mapID] = {side = SideOf(door, client:GetPos())}
		ix.mafiaDoors.Save()
		ix.log.Add(client, "mafiaDoors", "let door " .. mapID .. " take a code")

		local property = ix.mafiaDoors.ForDoor(door)

		return "That door can take a code now. Your side is the outside; from the other side it always opens. " ..
			(property and ("Heads of " .. (ix.mafiaDoors.OwnerFaction(property) or {name = "its owner"}).name ..
				" set it from the C menu.") or "It isn't part of a property yet, so nobody can set one.")
	end
})

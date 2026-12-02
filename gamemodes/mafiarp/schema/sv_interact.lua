--[[
	SERVER ONLY. The interaction menu and accept / decline cards. How to add lines is
	explained in sh_interact.lua.

	  client -> ixMafiaInteractOpen    "I pressed C"
	  server -> ixMafiaInteractMenu    the lines that apply to what they're looking at
	  client -> ixMafiaInteractRun     a line and its field values, checked again here
	  server -> ixMafiaPrompt          show (or hide) an accept / decline card
	  client -> ixMafiaPromptAnswer    the answer
]]

util.AddNetworkString("ixMafiaInteractOpen")
util.AddNetworkString("ixMafiaInteractMenu")
util.AddNetworkString("ixMafiaInteractRun")
util.AddNetworkString("ixMafiaPrompt")
util.AddNetworkString("ixMafiaPromptAnswer")

local REACH = {player = 96, entity = 128}
local LOOK_DISTANCE = 160 -- the trace; each line checks its own reach
local MENU_LIFETIME = 120 -- a menu left open longer than this has to be reopened
local MAX_FIELDS = 6
local MAX_TEXT = 200

-- Headings in the order they appear. Unknown ones go after these, alphabetically.
local SECTIONS = {[""] = 0, Police = 10, Department = 20, Family = 30, Money = 40, Town = 50, Notes = 90}

function ix.interact.Add(id, data)
	data.id = id
	data.order = data.order or 50
	data.section = data.section or ""
	ix.interact.actions[id] = data
end

-- Messages starting with "@" are language keys, like command returns.
function ix.interact.Reply(client, message)
	if (!isstring(message) or message == "" or !IsValid(client)) then
		return
	end

	message = Schema.PrintLines(client, message) -- several lines go to chat

	if (!message) then
		return
	end

	if (message:sub(1, 1) == "@") then
		client:NotifyLocalized(message:sub(2))
	else
		client:Notify(message)
	end
end

-- Everyone online with a character except client, as choices for a "who" field.
-- filter(player, character) can narrow it down.
function ix.interact.Players(client, filter)
	local list = {}

	for _, other in player.Iterator() do
		local character = other:GetCharacter()

		if (other != client and character and (!filter or filter(other, character))) then
			list[#list + 1] = {value = other:UserID(), label = character:GetName()}
		end
	end

	table.SortByMember(list, "label", true)
	return list
end

-- The player a "who" choice from ix.interact.Players points at, if they're still here.
function ix.interact.PlayerFrom(value)
	value = tonumber(value)

	for _, other in player.Iterator() do
		if (other:UserID() == value) then
			return other
		end
	end
end

local function Throttle(client, key, seconds)
	local now = CurTime()

	if ((client[key] or 0) > now) then
		return true
	end

	client[key] = now + seconds
end

-- What the client is looking at: a player, an entity or nothing ("self").
local function LookTarget(client)
	local trace = util.TraceLine({
		start = client:GetShootPos(),
		endpos = client:GetShootPos() + client:GetAimVector() * LOOK_DISTANCE,
		filter = client
	})

	local entity = trace.Entity

	if (IsValid(entity) and entity:IsPlayer()) then
		if (entity:GetCharacter() and entity:Alive()) then
			return entity, "player"
		end
	elseif (IsValid(entity)) then
		return entity, "entity"
	end
end

local function InReach(client, action, target)
	if (!target) then
		return true
	end

	local reach = (action.reach or REACH[action.target] or 96) + 48 -- origin to origin, a little slack

	return IsValid(target) and client:GetPos():DistToSqr(target:GetPos()) <= reach * reach
end

local function Applies(client, action, target, kind)
	if (action.target != kind) then
		return false
	end

	if (kind == "entity" and action.classes and !action.classes[target:GetClass()]) then
		return false
	end

	if (!InReach(client, action, target)) then
		return false
	end

	local ok, result = pcall(action.Show, client, target)

	if (!ok) then
		ErrorNoHalt("[MafiaRP] interaction " .. action.id .. " Show: " .. tostring(result) .. "\n")
		return false
	end

	return result == true
end

local function Label(action, client, target)
	if (isfunction(action.label)) then
		return action.label(client, target)
	end

	return action.label
end

-- Builds the field list to send, and remembers the offered choices for checking later.
local function BuildFields(client, action, target)
	local fields, choices = {}, {}

	for i, field in ipairs(action.fields or {}) do
		if (i > MAX_FIELDS) then
			break
		end

		local out = {
			type = field.type,
			label = field.label,
			placeholder = field.placeholder,
			optional = field.optional,
			max = field.max
		}

		if (field.type == "choice") then
			out.choices = field.choices(client, target) or {}
			choices[i] = {}

			for _, choice in ipairs(out.choices) do
				choice.value = tostring(choice.value)
				choices[i][choice.value] = true
			end
		end

		fields[i] = out
	end

	return fields, choices
end

local function TargetTitle(client, target, kind)
	if (kind == "player") then
		local mine, theirs = client:GetCharacter(), target:GetCharacter()

		if (mine.DoesRecognize and !mine:DoesRecognize(theirs)) then
			return "Someone", "PERSON"
		end

		return theirs:GetName(), "PERSON"
	elseif (kind == "entity") then
		local name = target.PrintName

		return (isstring(name) and name != "") and name or "Something", "NEARBY"
	end

	return client:GetCharacter():GetName(), "YOU"
end

-- Looks at what the client faces and sends the lines that apply. Nothing applies to the
-- person or object: fall back to their own lines.
function ix.interact.Open(client)
	local character = client:GetCharacter()

	if (!character) then
		return
	end

	local target, kind = LookTarget(client)
	local list = {}

	for _ = 1, 2 do
		kind = kind or "self"

		for _, action in pairs(ix.interact.actions) do
			if (Applies(client, action, target, kind)) then
				list[#list + 1] = action
			end
		end

		if (#list > 0 or kind == "self") then
			break
		end

		target, kind = nil, nil
	end

	table.sort(list, function(a, b)
		if (a.section != b.section) then
			local x, y = SECTIONS[a.section] or 60, SECTIONS[b.section] or 60

			if (x != y) then
				return x < y
			end

			return a.section < b.section
		end

		if (a.order != b.order) then
			return a.order < b.order
		end

		return a.id < b.id
	end)

	local snapshot = {target = target, kind = kind, character = character, actions = {}, expires = CurTime() + MENU_LIFETIME}
	local lines = {}

	for _, action in ipairs(list) do
		local fields, choices = BuildFields(client, action, target)

		snapshot.actions[action.id] = choices
		lines[#lines + 1] = {id = action.id, label = Label(action, client, target), section = action.section, fields = fields}
	end

	client.ixInteract = snapshot

	local title, kicker = TargetTitle(client, target, kind)

	net.Start("ixMafiaInteractMenu")
		net.WriteEntity(target or NULL)
		net.WriteString(util.TableToJSON({title = title, kicker = kicker, lines = lines}))
	net.Send(client)
end

-- Turns the strings the client sent into the values Run gets. Returns values or nil, error.
local function ReadValues(action, choices, raw)
	local values = {}

	for i, field in ipairs(action.fields or {}) do
		local value = string.Trim(tostring(raw[i] or ""))

		if (value == "") then
			if (!field.optional) then
				return nil, "Fill in " .. string.lower(field.label or "every field") .. "."
			end

			value = nil
		elseif (field.type == "number") then
			value = tonumber(value)

			if (!value or value != value or value != math.floor(value) or value < (field.min or 0) or value > 2 ^ 31) then
				return nil, (field.label or "That") .. " has to be a whole number" ..
					((field.min or 0) > 0 and (" of at least " .. field.min) or "") .. "."
			end
		elseif (field.type == "choice") then
			if (!choices[i] or !choices[i][value]) then
				return nil, "That choice isn't on the list any more."
			end
		else
			value = string.sub(value, 1, math.min(field.max or MAX_TEXT, MAX_TEXT))
		end

		if (field.key) then
			values[field.key] = value
		end

		values[i] = value
	end

	return values
end

-- Runs a line from the menu the client was last sent. Every check runs again here.
function ix.interact.Run(client, id, raw)
	local snapshot = client.ixInteract
	local action = ix.interact.actions[id]

	if (!snapshot or !action or snapshot.expires < CurTime() or client:GetCharacter() != snapshot.character) then
		return "That menu's out of date. Open it again."
	end

	local choices = snapshot.actions[id]
	local target = snapshot.target

	if (!choices) then
		return "That menu's out of date. Open it again."
	end

	if (target and !IsValid(target)) then
		client.ixInteract = nil
		return "They're gone."
	end

	if (!Applies(client, action, target, snapshot.kind)) then
		return InReach(client, action, target) and "You can't do that right now." or "@mafiaTooFar"
	end

	local values, err = ReadValues(action, choices, raw)

	if (!values) then
		return err
	end

	-- Helpers that act on "the person you're looking at" use this person for the duration.
	client.ixInteractTarget = snapshot.kind == "player" and target or nil

	local ok, result = pcall(action.Run, client, target, values)

	client.ixInteractTarget = nil

	if (!ok) then
		ErrorNoHalt("[MafiaRP] interaction " .. id .. " Run: " .. tostring(result) .. "\n")
		return "Something went wrong."
	end

	return result
end

net.Receive("ixMafiaInteractOpen", function(_, client)
	if (!Throttle(client, "ixMafiaNextInteract", 0.25)) then
		ix.interact.Open(client)
	end
end)

net.Receive("ixMafiaInteractRun", function(_, client)
	local id = net.ReadString()
	local count = math.min(net.ReadUInt(4) or 0, MAX_FIELDS)
	local raw = {}

	for i = 1, count do
		raw[i] = string.sub(net.ReadString() or "", 1, MAX_TEXT)
	end

	if (!client:GetCharacter()) then
		return
	end

	if (Throttle(client, "ixMafiaNextInteractRun", 0.4)) then
		client:NotifyLocalized("mafiaSlowDown")
		return
	end

	ix.interact.Reply(client, ix.interact.Run(client, id, raw))
end)

--[[ Accept / decline cards ]]

ix.interact.prompts = ix.interact.prompts or {} -- [player] = {id, callback, character}

local nextPrompt = 0

local function HidePrompt(client, id)
	net.Start("ixMafiaPrompt")
		net.WriteUInt(id, 16)
		net.WriteBool(false)
	net.Send(client)
end

local function Resolve(client, id, bAccepted, bTimedOut)
	local prompt = ix.interact.prompts[client]

	if (!prompt or prompt.id != id) then
		return
	end

	ix.interact.prompts[client] = nil
	timer.Remove("ixMafiaPrompt." .. id)

	local valid = IsValid(client) and client:GetCharacter() == prompt.character

	if (IsValid(client)) then
		HidePrompt(client, id)
	end

	local ok, result = pcall(prompt.callback, valid and bAccepted == true, bTimedOut == true)

	if (!ok) then
		ErrorNoHalt("[MafiaRP] prompt callback: " .. tostring(result) .. "\n")
	elseif (valid) then
		ix.interact.Reply(client, result)
	end
end

function ix.interact.IsAsking(client)
	return ix.interact.prompts[client] != nil
end

function ix.interact.Ask(client, data, callback)
	if (!IsValid(client) or !client:GetCharacter()) then
		return false, "They're not around."
	end

	if (ix.interact.IsAsking(client)) then
		return false, "They're already thinking something over."
	end

	nextPrompt = nextPrompt % 65535 + 1

	local id = nextPrompt
	local seconds = math.Clamp(math.floor(data.seconds or 30), 5, 600)

	ix.interact.prompts[client] = {id = id, callback = callback, character = client:GetCharacter()}

	timer.Create("ixMafiaPrompt." .. id, seconds, 1, function()
		Resolve(client, id, false, true)
	end)

	net.Start("ixMafiaPrompt")
		net.WriteUInt(id, 16)
		net.WriteBool(true)
		net.WriteString(data.title or "")
		net.WriteString(data.text or "")
		net.WriteString(data.accept or "Accept")
		net.WriteString(data.decline or "Decline")
		net.WriteUInt(seconds, 16)
	net.Send(client)

	return true
end

-- Withdraws a card without an answer (the offer was taken back). The callback still runs.
function ix.interact.Cancel(client)
	local prompt = ix.interact.prompts[client]

	if (prompt) then
		Resolve(client, prompt.id, false, false)
	end
end

net.Receive("ixMafiaPromptAnswer", function(_, client)
	local id = net.ReadUInt(16)
	local bAccepted = net.ReadBool()

	Resolve(client, id, bAccepted, false)
end)

hook.Add("PlayerDisconnected", "ixMafiaInteract", function(client)
	ix.interact.Cancel(client)
	client.ixInteract = nil
end)

hook.Add("PlayerLoadedCharacter", "ixMafiaInteract", function(client)
	ix.interact.Cancel(client)
	client.ixInteract = nil
end)

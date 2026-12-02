--[[
	SERVER ONLY. The wanted list. Kept in memory by character ID and sent only to police.
	Entries expire after mafiaWantedMinutes. Jailing a wanted person clears them and pays the
	arresting officer (see sv_jail.lua).
]]

ix.law.wanted = ix.law.wanted or {} -- [character id] = {name, reason, by, expires (os.time)}

function ix.law.IsWanted(character)
	local entry = ix.law.wanted[character:GetID()]
	return entry != nil and entry.expires > os.time()
end

local function PoliceOnline()
	local receivers = {}

	for _, client in player.Iterator() do
		if (ix.law.IsOfficer(client)) then
			receivers[#receivers + 1] = client
		end
	end

	return receivers
end

ix.law.PoliceOnline = PoliceOnline

function ix.law.SendWanted(receivers)
	receivers = receivers or PoliceOnline()

	if (istable(receivers) and #receivers == 0) then
		return
	end

	local now = os.time()
	local entries = {}

	for _, entry in pairs(ix.law.wanted) do
		if (entry.expires > now) then
			entries[#entries + 1] = entry
		end
	end

	table.SortByMember(entries, "expires")

	net.Start("ixMafiaWanted")
		net.WriteUInt(math.min(#entries, 255), 8)

		for i = 1, math.min(#entries, 255) do
			net.WriteString(entries[i].name)
			net.WriteString(entries[i].reason)
			net.WriteUInt(math.Clamp(entries[i].expires - now, 0, 65535), 16)
		end
	net.Send(receivers)
end

-- Puts a character on the list (or renews them) and tells every officer. No checks: callers do those.
function ix.law.AddWanted(id, name, reason, by)
	ix.law.wanted[id] = {
		name = name,
		reason = reason,
		by = by,
		expires = os.time() + ix.config.Get("mafiaWantedMinutes", 30) * 60
	}

	ix.law.SendWanted()

	for _, officer in ipairs(PoliceOnline()) do
		officer:Notify("Wanted: " .. name .. ", " .. reason .. ".")
	end

	-- Word gets around, a little later.
	timer.Simple(math.random(30, 90), function()
		local character = ix.char.loaded[id]
		local client = character and character:GetPlayer()

		if (IsValid(client) and client:GetCharacter() == character and ix.law.IsWanted(character)) then
			client:Notify("Word on the street: the cops are looking for you.")
		end
	end)
end

function ix.law.SetWanted(client, target, reason)
	local err = ix.law.CheckOfficer(client, "arrest")

	if (err) then
		return err
	end

	reason = string.sub(string.Trim(reason or ""), 1, 80)

	if (reason == "") then
		return "Give a reason."
	end

	local character = target:GetCharacter()

	if (!character) then
		return "That player has no character loaded."
	end

	ix.law.AddWanted(character:GetID(), character:GetName(), reason, client:GetCharacter():GetName())
	ix.log.Add(client, "mafiaLaw", "put " .. character:GetName() .. " on the wanted list (" .. reason .. ").")

	return nil
end

-- An officer taking a name off the list by hand.
function ix.law.ClearWantedBy(client, id)
	local err = ix.law.CheckOfficer(client, "arrest")

	if (err) then
		return err
	end

	local entry = id and ix.law.wanted[id]

	if (!entry or !ix.law.ClearWanted(id)) then
		return "They aren't wanted."
	end

	ix.log.Add(client, "mafiaLaw", "took " .. entry.name .. " off the wanted list.")
	return entry.name .. " is off the wanted list."
end

function ix.law.ClearWanted(id)
	if (ix.law.wanted[id]) then
		ix.law.wanted[id] = nil
		ix.law.SendWanted()
		return true
	end
end

timer.Create("ixMafiaWanted", 30, 0, function()
	local now, changed = os.time(), false

	for id, entry in pairs(ix.law.wanted) do
		if (entry.expires <= now) then
			ix.law.wanted[id] = nil
			changed = true
		end
	end

	if (changed) then
		ix.law.SendWanted()
	end
end)

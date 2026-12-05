--[[
	SERVER ONLY. The law's lines in the C menu (see schema/sh_interact.lua). Show only decides
	what's listed; the ix.law functions check everything again when a line runs.
]]

local function Officer(client, perm)
	return ix.law.CheckOfficer(client, perm) == nil
end

local function Restraint(target)
	return ix.law.GetRestraint(target)
end

local OthersOnline = ix.interact.Players
local PlayerFrom = ix.interact.PlayerFrom

--[[ On a person ]]

ix.interact.Add("lawFrisk", {
	target = "player",
	section = "Police",
	order = 10,
	label = "Frisk",
	Show = function(client) return Officer(client, "frisk") end,
	Run = function(client) return ix.law.Frisk(client) end
})

ix.interact.Add("lawConfiscate", {
	target = "player",
	section = "Police",
	order = 11,
	label = "Seize contraband",
	Show = function(client) return Officer(client, "frisk") end,
	Run = function(client) return ix.law.Confiscate(client) end
})

ix.interact.Add("lawCuff", {
	target = "player",
	section = "Police",
	order = 20,
	label = "Handcuff",
	Show = function(client, target) return Officer(client, "arrest") and Restraint(target) != "cuffs" end,
	Run = function(client) return ix.law.TryCuff(client) end
})

ix.interact.Add("lawUncuff", {
	target = "player",
	section = "Police",
	order = 21,
	label = function(_, target) return Restraint(target) == "rope" and "Cut the zip ties" or "Take the cuffs off" end,
	Show = function(client, target) return Officer(client) and Restraint(target) != nil end,
	Run = function(client) return ix.law.TryUncuff(client) end
})

ix.interact.Add("lawJail", {
	target = "player",
	section = "Police",
	order = 30,
	label = "Book into jail",
	fields = {
		{key = "minutes", type = "number", label = "Minutes", min = 1, placeholder = "10"},
		{key = "reason", type = "text", label = "Charge", optional = true, max = 80, placeholder = "Possession"}
	},
	Show = function(client, target) return Officer(client, "arrest") and Restraint(target) == "cuffs" end,
	Run = function(client, _, values) return ix.law.TryJail(client, values.minutes, values.reason) end
})

ix.interact.Add("lawUnjail", {
	target = "player",
	section = "Police",
	order = 31,
	label = "Release from jail",
	Show = function(client, target)
		return ix.law.IsJailed(target) and (client:IsAdmin() or Officer(client, "arrest"))
	end,
	Run = function(client, target) return ix.law.TryUnjail(client, target) end
})

ix.interact.Add("lawInterrogate", {
	target = "player",
	section = "Police",
	order = 40,
	label = "Offer a deal to talk",
	Show = function(client, target)
		local faction = ix.faction.indices[target:GetCharacter():GetFaction()]
		return Officer(client, "arrest") and Restraint(target) == "cuffs" and faction != nil and faction.isFamily == true
	end,
	Run = function(client) return ix.law.Interrogate(client) end
})

ix.interact.Add("lawWanted", {
	target = "player",
	section = "Police",
	order = 50,
	label = "Put on the wanted list",
	fields = {{key = "reason", type = "text", label = "Reason", max = 80}},
	Show = function(client, target) return Officer(client, "arrest") and !ix.law.IsWanted(target:GetCharacter()) end,
	Run = function(client, target, values)
		return ix.law.SetWanted(client, target, values.reason) or
			(target:GetCharacter():GetName() .. " is on the wanted list.")
	end
})

ix.interact.Add("lawUnwanted", {
	target = "player",
	section = "Police",
	order = 51,
	label = "Take off the wanted list",
	Show = function(client, target) return Officer(client, "arrest") and ix.law.IsWanted(target:GetCharacter()) end,
	Run = function(client, target) return ix.law.ClearWantedBy(client, target:GetCharacter():GetID()) end
})

ix.interact.Add("lawRecord", {
	target = "player",
	section = "Police",
	order = 60,
	label = "Check their record",
	Show = function(client) return Officer(client) end,
	Run = function(client, target) return ix.law.ShowRecord(client, target) end
})

-- Anyone: rope comes off by hand, restrained people can be led.
ix.interact.Add("lawUntie", {
	target = "player",
	order = 10,
	label = "Untie",
	Show = function(client, target) return !client:IsRestricted() and Restraint(target) == "rope" end,
	Run = function(client) return ix.law.TryUntie(client) end
})

ix.interact.Add("lawEscort", {
	target = "player",
	order = 11,
	label = function(client, target)
		return target:GetNetVar("mafiaEscort") == client and "Let go" or "Lead them"
	end,
	Show = function(client, target)
		local kind = Restraint(target)
		local leader = target:GetNetVar("mafiaEscort")

		if (client:IsRestricted() or !kind or (IsValid(leader) and leader != client)) then
			return false
		end

		return kind == "rope" or ix.law.IsOfficer(client)
	end,
	Run = function(client) return ix.law.ToggleEscort(client) end
})

--[[ On yourself ]]

ix.interact.Add("lawLetGo", {
	target = "self",
	order = 10,
	label = function(client) return "Let go of " .. client.ixMafiaEscorting:GetCharacter():GetName() end,
	Show = function(client)
		local current = client.ixMafiaEscorting
		return IsValid(current) and current:GetNetVar("mafiaEscort") == client and current:GetCharacter() != nil
	end,
	Run = function(client) return ix.law.ToggleEscort(client) end
})

ix.interact.Add("lawJailTime", {
	target = "self",
	order = 20,
	label = "How long you have left",
	Show = function(client) return ix.law.IsJailed(client) end,
	Run = function(client)
		return Schema.Count(math.ceil(ix.law.GetJailRemaining(client) / 60), "minute") .. " left. Bail is " ..
			ix.currency.Get(ix.law.GetBail(client)) .. "."
	end
})

local function NearDesk(client)
	local desk = ix.law.jail.release
	return !desk or client:GetPos():DistToSqr(desk) <= 300 * 300
end

local function JailedOthers(client)
	return OthersOnline(client, function(other)
		return ix.law.IsJailed(other)
	end)
end

ix.interact.Add("lawBail", {
	target = "self",
	section = "Town",
	order = 10,
	label = "Post someone's bail",
	fields = {{key = "who", type = "choice", label = "Who", choices = function(client)
		local list = JailedOthers(client)

		for _, entry in ipairs(list) do
			entry.label = entry.label .. "  ·  " .. ix.currency.Get(ix.law.GetBail(PlayerFrom(entry.value)))
		end

		return list
	end}},
	Show = function(client)
		return !ix.law.IsJailed(client) and NearDesk(client) and #JailedOthers(client) > 0
	end,
	Run = function(client, _, values)
		local target = PlayerFrom(values.who)
		return target and ix.law.PayBail(client, target) or "They're not here any more."
	end
})

ix.interact.Add("lawReleaseAny", {
	target = "self",
	section = "Police",
	order = 30,
	label = "Release someone from jail",
	fields = {{key = "who", type = "choice", label = "Who", choices = JailedOthers}},
	Show = function(client)
		return (client:IsAdmin() or Officer(client, "arrest")) and #JailedOthers(client) > 0
	end,
	Run = function(client, _, values)
		local target = PlayerFrom(values.who)
		return target and ix.law.TryUnjail(client, target) or "They're not here any more."
	end
})

ix.interact.Add("lawWantedAny", {
	target = "self",
	section = "Police",
	order = 49,
	label = "Put a name on the wanted list",
	fields = {
		{key = "who", type = "choice", label = "Who", choices = function(client)
			return OthersOnline(client, function(_, character) return !ix.law.IsWanted(character) end)
		end},
		{key = "reason", type = "text", label = "Reason", max = 80}
	},
	Show = function(client) return Officer(client, "arrest") end,
	Run = function(client, _, values)
		local target = PlayerFrom(values.who)

		if (!target or !target:GetCharacter()) then
			return "They're not here any more."
		end

		return ix.law.SetWanted(client, target, values.reason) or
			(target:GetCharacter():GetName() .. " is on the wanted list.")
	end
})

ix.interact.Add("lawClearWanted", {
	target = "self",
	section = "Police",
	order = 50,
	label = "Take a name off the wanted list",
	fields = {{key = "who", type = "choice", label = "Who", choices = function()
		local list, now = {}, os.time()

		for id, entry in pairs(ix.law.wanted) do
			if (entry.expires > now) then
				list[#list + 1] = {value = id, label = entry.name .. "  ·  " .. entry.reason}
			end
		end

		table.SortByMember(list, "label", true)
		return list
	end}},
	Show = function(client)
		if (!Officer(client, "arrest")) then
			return false
		end

		local now = os.time()

		for _, entry in pairs(ix.law.wanted) do
			if (entry.expires > now) then
				return true
			end
		end

		return false
	end,
	Run = function(client, _, values) return ix.law.ClearWantedBy(client, tonumber(values.who)) end
})

ix.interact.Add("lawRecordAny", {
	target = "self",
	section = "Police",
	order = 60,
	label = "Look up a record",
	fields = {{key = "who", type = "choice", label = "Who", choices = function(client) return OthersOnline(client) end}},
	Show = function(client) return Officer(client) end,
	Run = function(client, _, values)
		local target = PlayerFrom(values.who)
		return target and ix.law.ShowRecord(client, target) or "They're not here any more."
	end
})

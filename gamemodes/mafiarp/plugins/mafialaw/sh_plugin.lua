--[[
	MafiaRP Law: police frisk and confiscate.
	Items with ITEM.contraband = true (liquor, stills, the Thompson) are illegal to carry.
	Commands work on the player you're looking at, up close. All checks are on the server.
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Law"
PLUGIN.author = "atreides42"
PLUGIN.description = "Police frisking and contraband seizure."

ix.config.Add("mafiaSeizureReward", 25, "Percent of seized contraband's value the city pays the officer.", nil, {
	data = {min = 0, max = 100},
	category = "MafiaRP Organisations"
})

local REACH = 96 * 96

-- The player the officer is looking at, if close enough. Server only.
local function GetSuspect(client)
	local target = client:GetEyeTraceNoCursor().Entity

	if (!IsValid(target) or !target:IsPlayer() or !target:GetCharacter()) then
		return nil, "Look at the person, up close."
	end

	if (client:GetPos():DistToSqr(target:GetPos()) > REACH) then
		return nil, "@mafiaTooFar"
	end

	return target
end

local function CheckOfficer(client)
	local character = client:GetCharacter()

	if (!character or !ix.org.IsPolice(character:GetFaction())) then
		return "Only the police can do that."
	end

	if (!ix.org.HasPerm(character, "frisk")) then
		return "@mafiaNoPerm"
	end
end

local function GetContraband(character)
	local found = {}

	for _, item in pairs(character:GetInventory():GetItems()) do
		if (item.contraband) then
			found[#found + 1] = item
		end
	end

	return found
end

-- ix.log only exists on the server.
if (SERVER) then
	ix.log.AddType("mafiaLaw", function(client, text)
		return string.format("%s %s", client:Name(), text)
	end)
end

ix.command.Add("Frisk", {
	description = "Pat down the person you're looking at for contraband.",
	OnRun = function(self, client)
		local err = CheckOfficer(client)

		if (err) then
			return err
		end

		local target, reason = GetSuspect(client)

		if (!target) then
			return reason
		end

		local found = GetContraband(target:GetCharacter())
		target:Notify("You're being frisked.")
		ix.log.Add(client, "mafiaLaw", "frisked " .. target:Name() .. " and found " .. #found .. " illegal items.")

		if (#found == 0) then
			return target:Name() .. " is clean."
		end

		local names = {}

		for _, item in ipairs(found) do
			names[#names + 1] = item:GetName()
		end

		return target:Name() .. " is carrying: " .. table.concat(names, ", ") .. ". Use /Confiscate to seize it."
	end
})

ix.command.Add("Confiscate", {
	description = "Seize every piece of contraband the person you're looking at is carrying.",
	OnRun = function(self, client)
		local err = CheckOfficer(client)

		if (err) then
			return err
		end

		local target, reason = GetSuspect(client)

		if (!target) then
			return reason
		end

		local found = GetContraband(target:GetCharacter())

		if (#found == 0) then
			return target:Name() .. " has nothing illegal on them."
		end

		local value = 0

		for _, item in ipairs(found) do
			value = value + (item.price or 0)
			item:Remove()
		end

		local reward = math.floor(value * ix.config.Get("mafiaSeizureReward", 25) / 100)

		if (reward > 0) then
			client:GetCharacter():GiveMoney(reward)
		end

		target:Notify("The police seized " .. #found .. (#found == 1 and " item" or " items") .. " from you.")
		ix.log.Add(client, "mafiaLaw", "seized " .. #found .. " items from " .. target:Name() .. ".")

		return "Seized " .. #found .. (#found == 1 and " item" or " items") ..
			(reward > 0 and (". The city pays you " .. ix.currency.Get(reward) .. ".") or ".")
	end
})

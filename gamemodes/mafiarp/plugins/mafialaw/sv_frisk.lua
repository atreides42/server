--[[
	SERVER ONLY. Frisk and confiscate. Items with ITEM.contraband = true are illegal to carry
	(liquor, stills, the Thompson, dirty money...). Checks the main inventory and any bags in it.
]]

local function GetContraband(character)
	local found = {}

	for _, item in pairs(character:GetInventory():GetItems()) do
		if (item.contraband and !item.isBag) then
			found[#found + 1] = item
		end
	end

	return found
end

ix.law.GetContraband = GetContraband

-- What an item is worth to the seizure reward. Items can override with ITEM:GetSeizureValue().
local function ItemValue(item)
	if (item.GetSeizureValue) then
		return item:GetSeizureValue() or 0
	end

	return item.price or 0
end

-- Removes every contraband item. Returns count, total value.
function ix.law.SeizeContraband(character)
	local found = GetContraband(character)
	local value = 0

	for _, item in ipairs(found) do
		value = value + ItemValue(item)
		item:Remove()
	end

	return #found, value
end

function ix.law.Frisk(client)
	local err = ix.law.CheckOfficer(client, "frisk")

	if (err) then
		return err
	end

	local target, reason = ix.law.GetLookTarget(client)

	if (!target) then
		return reason
	end

	local found = GetContraband(target:GetCharacter())
	target:Notify("You're being frisked.")
	ix.log.Add(client, "mafiaLaw", "frisked " .. target:Name() .. " and found " .. Schema.Count(#found, "illegal item") .. ".")

	if (#found == 0) then
		return target:Name() .. " is clean."
	end

	local names = {}

	for _, item in ipairs(found) do
		names[#names + 1] = item:GetName()
	end

	return target:Name() .. " is carrying: " .. table.concat(names, ", ") .. ". Use /Confiscate to seize it."
end

function ix.law.Confiscate(client)
	local err = ix.law.CheckOfficer(client, "frisk")

	if (err) then
		return err
	end

	local target, reason = ix.law.GetLookTarget(client)

	if (!target) then
		return reason
	end

	local count, value = ix.law.SeizeContraband(target:GetCharacter())

	if (count == 0) then
		return target:Name() .. " has nothing illegal on them."
	end

	local reward = math.floor(value * ix.config.Get("mafiaSeizureReward", 25) / 100)

	if (reward > 0) then
		client:GetCharacter():GiveMoney(reward)
	end

	target:Notify("The police seized " .. count .. (count == 1 and " item" or " items") .. " from you.")
	ix.log.Add(client, "mafiaLaw", "seized " .. Schema.Count(count, "item") .. " from " .. target:Name() .. ".")

	return "Seized " .. count .. (count == 1 and " item" or " items") ..
		(reward > 0 and (". The city pays you " .. ix.currency.Get(reward) .. ".") or ".")
end

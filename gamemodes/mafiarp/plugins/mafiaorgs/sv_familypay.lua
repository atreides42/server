--[[
	SERVER ONLY. Family earnings. Families don't keep a shared pot: passive income (turf, fronts,
	the numbers cut, dice takings) is split evenly between the family's members who are online
	when it comes in. If nobody is on, it's lost.
]]

ix.log.AddType("mafiaFamilyPay", function(_, factionName, amount, note, count)
	return string.format("The %s earned %s (%s), split between %d online.", factionName, amount, note, count)
end)

-- Online characters in a faction.
local function OnlineMembers(faction)
	local members = {}

	for _, client in player.Iterator() do
		local character = client:GetCharacter()

		if (character and character:GetFaction() == faction.index) then
			members[#members + 1] = client
		end
	end

	return members
end

-- Splits amount between the family's online members. Returns what was paid out in total.
function ix.org.PayFamily(uniqueID, amount, note)
	local faction = ix.faction.teams[uniqueID]
	amount = math.floor(tonumber(amount) or 0)

	if (!faction or !faction.isFamily or amount <= 0) then
		return 0
	end

	local members = OnlineMembers(faction)

	if (#members == 0) then
		return 0
	end

	local each = math.floor(amount / #members)

	if (each <= 0) then
		return 0
	end

	for _, client in ipairs(members) do
		client:GetCharacter():GiveMoney(each)
		client:Notify(string.format("Your cut%s: %s.", note and note != "" and (" from " .. note) or "", ix.currency.Get(each)))
	end

	ix.log.Add(nil, "mafiaFamilyPay", faction.name, amount, note or "", #members)
	return each * #members
end

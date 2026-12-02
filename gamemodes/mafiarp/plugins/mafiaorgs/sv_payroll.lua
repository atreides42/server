--[[
	SERVER ONLY. Payroll. One timer pays everyone at once instead of a timer per player.
	  Civilians: FACTION.basePay, from the city.
	  Police:    their rank's pay, from the city.
	  Families:  their rank's pay, out of the family treasury. Highest ranks are paid first,
	             so when money runs short the bosses get paid and the associates don't.
	Factions here don't set Helix's own FACTION.pay, so nobody is paid twice.
	Other plugins can block a paycheck with the usual Helix hook CanPlayerEarnSalary.
]]

local function GetPay(character, faction)
	local info = ix.org.GetRankInfo(character)

	if (info) then
		return info.pay or 0
	end

	return faction.basePay or 0
end

local function RunPayroll()
	local families = {} -- [faction index] = {{client, character, pay, rank}, ...}

	for _, client in player.Iterator() do
		local character = client:GetCharacter()
		local faction = character and ix.faction.indices[character:GetFaction()]

		if (!faction or hook.Run("CanPlayerEarnSalary", client, faction) == false) then
			continue
		end

		local pay = math.floor(hook.Run("GetSalaryAmount", client, faction) or GetPay(character, faction))

		if (pay <= 0) then
			continue
		end

		if (faction.isFamily) then
			families[faction.index] = families[faction.index] or {}
			table.insert(families[faction.index], {client = client, character = character, pay = pay, rank = character:GetRank()})
		else
			character:GiveMoney(pay)
			client:Notify("Payday: " .. ix.currency.Get(pay) .. ".")
		end
	end

	for index, members in pairs(families) do
		local faction = ix.faction.indices[index]
		local balance = ix.org.GetBalance(faction.uniqueID)
		local paid, total = {}, 0

		table.SortByMember(members, "rank")

		for _, member in ipairs(members) do
			if (total + member.pay <= balance) then
				total = total + member.pay
				paid[#paid + 1] = member
			else
				member.client:Notify("The family couldn't cover your pay this time.")
			end
		end

		if (total > 0 and ix.org.TakeFunds(faction.uniqueID, total, "Payroll, " .. #paid .. " paid")) then
			for _, member in ipairs(paid) do
				if (IsValid(member.client) and member.client:GetCharacter() == member.character) then
					member.character:GiveMoney(member.pay)
					member.client:Notify("Payday from the family: " .. ix.currency.Get(member.pay) .. ".")
				end
			end
		end
	end
end

timer.Create("ixMafiaPayroll", math.max(ix.config.Get("mafiaPayInterval", 600), 30), 0, RunPayroll)

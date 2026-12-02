--[[
	SERVER ONLY. Payroll. One timer pays everyone at once instead of a timer per player.
	  Factions with ranks (police): their rank's pay.
	  Everyone else (civilians, families): FACTION.basePay.
	All of it comes from the city, not from a family's fund.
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
	for _, client in player.Iterator() do
		local character = client:GetCharacter()
		local faction = character and ix.faction.indices[character:GetFaction()]

		if (!faction or hook.Run("CanPlayerEarnSalary", client, faction) == false) then
			continue
		end

		local pay = math.floor(hook.Run("GetSalaryAmount", client, faction) or GetPay(character, faction))

		if (pay > 0) then
			character:GiveMoney(pay)
			client:Notify("Payday: " .. ix.currency.Get(pay) .. ".")
		end
	end
end

timer.Create("ixMafiaPayroll", math.max(ix.config.Get("mafiaPayInterval", 600), 30), 0, RunPayroll)

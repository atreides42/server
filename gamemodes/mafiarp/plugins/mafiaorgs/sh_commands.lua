--[[
	Admin commands. Players do everything else from the C menu (sv_actions.lua) and the
	Family / Department tab. Shared so admins get autocomplete; OnRun only runs on the server.
]]

-- Admin tools. Use Helix's /PlyTransfer to move someone between factions.
ix.command.Add("SetRank", {
	description = "Set a character's rank number within their faction (1 is the lowest).",
	adminOnly = true,
	arguments = {ix.type.character, ix.type.number},
	OnRun = function(self, client, target, rank)
		local faction = ix.faction.indices[target:GetFaction()]

		if (!faction or !faction.ranks) then
			return target:GetName() .. "'s faction has no ranks."
		end

		rank = ix.org.ClampRank(faction.index, rank)
		target:SetRank(rank)
		ix.log.Add(client, "mafiaOrg", "set " .. target:GetName() .. " to " .. faction.ranks[rank].name .. " (admin).")
		ix.org.RefreshMenus(faction.index)

		return target:GetName() .. " is now " .. faction.ranks[rank].name .. " of the " .. faction.name .. "."
	end
})

ix.command.Add("TreasurySet", {
	description = "Set a family's treasury balance.",
	superAdminOnly = true,
	arguments = {ix.type.string, ix.type.number},
	OnRun = function(self, client, name, amount)
		local faction = ix.faction.teams[name:lower()]

		if (!faction) then
			for _, v in ipairs(ix.faction.indices) do
				if (ix.util.StringMatches(v.name, name)) then
					faction = v
					break
				end
			end
		end

		if (!faction or !faction.isFamily) then
			return "No family called \"" .. name .. "\"."
		end

		amount = math.max(math.floor(amount), 0)

		local balance = ix.org.GetBalance(faction.uniqueID)

		if (amount > balance) then
			ix.org.AddFunds(faction.uniqueID, amount - balance, "Adjusted by staff", client)
		elseif (amount < balance) then
			ix.org.TakeFunds(faction.uniqueID, balance - amount, "Adjusted by staff", client)
		end

		ix.org.RefreshMenus(faction.index)
		return "The " .. faction.name .. " treasury now holds " .. ix.currency.Get(ix.org.GetBalance(faction.uniqueID)) .. "."
	end
})

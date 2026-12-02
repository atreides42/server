--[[
	Chat commands. Registered on both sides so players get autocomplete and argument hints,
	but OnRun only ever runs on the server. A returned string is shown to the player
	("@key" strings are translated).
]]

ix.command.Add("Invite", {
	description = "Invite a civilian into your family or the department.",
	arguments = ix.type.player,
	OnRun = function(self, client, target)
		return ix.org.Invite(client, target)
	end
})

ix.command.Add("AcceptInvite", {
	description = "Accept the invitation you were given.",
	OnRun = function(self, client)
		return ix.org.AnswerInvite(client, true)
	end
})

ix.command.Add("DeclineInvite", {
	description = "Turn down the invitation you were given.",
	OnRun = function(self, client)
		return ix.org.AnswerInvite(client, false)
	end
})

ix.command.Add("LeaveOrg", {
	description = "Leave your family or the department and go back to being a civilian.",
	OnRun = function(self, client)
		return ix.org.Leave(client)
	end
})

ix.command.Add("Promote", {
	description = "Promote someone below your rank by one step.",
	arguments = ix.type.character,
	OnRun = function(self, client, target)
		ix.org.ChangeRank(client, target:GetID(), 1)
	end
})

ix.command.Add("Demote", {
	description = "Demote someone below your rank by one step.",
	arguments = ix.type.character,
	OnRun = function(self, client, target)
		ix.org.ChangeRank(client, target:GetID(), -1)
	end
})

ix.command.Add("Uninvite", {
	description = "Remove someone below your rank from your organisation.",
	arguments = ix.type.character,
	OnRun = function(self, client, target)
		ix.org.Remove(client, target:GetID())
	end
})

ix.command.Add("FamilyDeposit", {
	description = "Put money into your family's treasury.",
	arguments = ix.type.number,
	OnRun = function(self, client, amount)
		return ix.org.Deposit(client, amount)
	end
})

ix.command.Add("FamilyWithdraw", {
	description = "Take money out of your family's treasury (needs the treasury permission).",
	arguments = ix.type.number,
	OnRun = function(self, client, amount)
		return ix.org.Withdraw(client, amount)
	end
})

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

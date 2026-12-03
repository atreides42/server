--[[
	Admin commands. Players do everything else from the C menu (sv_actions.lua) and the
	Family / Department tab. Shared so admins get autocomplete; OnRun only runs on the server.
]]

-- Replaces Helix's /PlyTransfer. Helix's version sets the faction in a way that hides the change
-- from CharacterVarChanged, so ranks, invites and faction doors never caught up.
-- /PlyWhitelist already moves the player's active character; this is for anything else.
ix.command.Add("PlyTransfer", {
	description = "@cmdPlyTransfer",
	adminOnly = true,
	arguments = {ix.type.character, ix.type.text},
	OnRun = function(self, client, target, name)
		local faction = ix.faction.teams[name]

		if (!faction) then
			for _, v in ipairs(ix.faction.indices) do
				if (ix.util.StringMatches(L(v.name, client), name) or ix.util.StringMatches(v.uniqueID, name)) then
					faction = v
					break
				end
			end
		end

		if (!faction) then
			return "@invalidFaction"
		end

		local targetPlayer = target:GetPlayer()

		if (!IsValid(targetPlayer) or !targetPlayer:HasWhitelist(faction.index)) then
			return target:GetName() .. " isn't whitelisted for the " .. faction.name .. ". /PlyWhitelist moves them in."
		end

		local bMoved, err = ix.org.Transfer(target, faction.index, client)

		if (!bMoved) then
			return err
		end

		return target:GetName() .. " is now in the " .. faction.name .. "."
	end
})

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

--[[
	SERVER ONLY. The organisation's lines in the C menu (see schema/sh_interact.lua).
	Show only decides what's listed; the ix.org functions check everything again.
]]

local function Org(client)
	local character = client:GetCharacter()
	local index = character and character:GetFaction()

	-- Families are whitelisted: only the department invites, promotes and removes in game.
	if (index and ix.org.IsOrg(index) and !ix.org.IsFamily(index)) then
		return character, ix.faction.indices[index]
	end
end

-- Someone in your organisation, below your rank, and you hold perm.
local function CanManage(client, target, perm)
	local character, faction = Org(client)
	local theirs = target:GetCharacter()

	if (!character or theirs:GetFaction() != faction.index or !ix.org.HasPerm(character, perm)) then
		return false
	end

	local _, mine = ix.org.GetRankInfo(character)
	local _, rank = ix.org.GetRankInfo(theirs)

	return rank < mine
end

ix.interact.Add("orgInvite", {
	target = "player",
	section = "Department",
	order = 10,
	label = function(client)
		local _, faction = Org(client)
		return "Invite to the " .. faction.name
	end,
	Show = function(client, target)
		local character = Org(client)

		return character != nil and ix.org.HasPerm(character, "invite") and
			target:GetCharacter():GetFaction() == FACTION_CITIZEN
	end,
	Run = function(client, target)
		return ix.org.Invite(client, target)
	end
})

ix.interact.Add("orgPromote", {
	target = "player",
	section = "Department",
	order = 20,
	label = "Promote",
	Show = function(client, target)
		if (!CanManage(client, target, "promote")) then
			return false
		end

		-- Only to below your own rank.
		local _, mine = ix.org.GetRankInfo(client:GetCharacter())
		local _, rank = ix.org.GetRankInfo(target:GetCharacter())

		return rank + 1 < mine
	end,
	Run = function(client, target)
		ix.org.ChangeRank(client, target:GetCharacter():GetID(), 1)
	end
})

ix.interact.Add("orgDemote", {
	target = "player",
	section = "Department",
	order = 30,
	label = "Demote",
	Show = function(client, target)
		if (!CanManage(client, target, "promote")) then
			return false
		end

		local _, rank = ix.org.GetRankInfo(target:GetCharacter())
		return rank > 1
	end,
	Run = function(client, target)
		ix.org.ChangeRank(client, target:GetCharacter():GetID(), -1)
	end
})

ix.interact.Add("orgRemove", {
	target = "player",
	section = "Department",
	order = 40,
	label = "Remove from the department",
	Show = function(client, target)
		return CanManage(client, target, "kick")
	end,
	Run = function(client, target)
		ix.org.Remove(client, target:GetCharacter():GetID())
	end
})

ix.interact.Add("orgLeave", {
	target = "self",
	section = "Department",
	order = 90,
	label = function(client)
		local _, faction = Org(client)
		return "Leave the " .. faction.name
	end,
	Show = function(client)
		local character = Org(client)
		return character != nil and !ix.org.IsLeader(character)
	end,
	Run = function(client)
		local _, faction = Org(client)
		local asked, err = ix.interact.Ask(client, {
			title = "Leaving",
			text = "Hand in your badge and leave the " .. faction.name .. "?",
			accept = "Leave",
			decline = "Stay",
			seconds = 20
		}, function(bAccepted)
			if (bAccepted) then
				return ix.org.Leave(client)
			end
		end)

		return !asked and err or nil
	end
})

--[[ The family fund. Also in the Family tab; here so it's a press away. ]]

local function InFamily(client)
	local character = client:GetCharacter()
	return character != nil and ix.org.IsFamily(character:GetFaction())
end

ix.interact.Add("familyDeposit", {
	target = "self",
	section = "Family",
	order = 10,
	label = "Put money in the family fund",
	fields = {{key = "amount", type = "number", label = "Amount", min = 1}},
	Show = InFamily,
	Run = function(client, _, values)
		return ix.org.Deposit(client, values.amount)
	end
})

ix.interact.Add("familyWithdraw", {
	target = "self",
	section = "Family",
	order = 20,
	label = "Take money from the family fund",
	fields = {{key = "amount", type = "number", label = "Amount", min = 1}},
	Show = function(client)
		return InFamily(client) and ix.org.HasPerm(client:GetCharacter(), "treasury")
	end,
	Run = function(client, _, values)
		return ix.org.Withdraw(client, values.amount)
	end
})

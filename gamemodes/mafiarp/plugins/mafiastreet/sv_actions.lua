--[[
	SERVER ONLY. Robbing and bribing in the C menu (see schema/sh_interact.lua).
	Show only decides what's listed; ix.street checks everything again.
]]

local function Helpless(target)
	-- Only someone tied up or cuffed. Downed isn't enough: tie them up first.
	return ix.law.GetRestraint(target) != nil
end

ix.interact.Add("streetRob", {
	target = "player",
	order = 30,
	label = "Go through their pockets",
	Show = function(client, target)
		return !client:IsRestricted() and !ix.law.IsOfficer(client) and Helpless(target) and !ix.law.IsJailed(target)
	end,
	Run = function(client) return ix.street.Rob(client) end
})

ix.interact.Add("streetBribe", {
	target = "player",
	section = "Money",
	order = 30,
	label = "Hold out an envelope",
	reach = 128,
	fields = {{key = "amount", type = "number", label = "How much", min = 1}},
	Show = function(client, target)
		return !client:IsRestricted() and !ix.law.IsOfficer(client) and ix.law.IsOfficer(target) and
			!ix.interact.IsAsking(target)
	end,
	Run = function(client, _, values) return ix.street.Bribe(client, values.amount) end
})

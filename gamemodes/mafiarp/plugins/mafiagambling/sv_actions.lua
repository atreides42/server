--[[
	SERVER ONLY. The dice table's line in the C menu (see schema/sh_interact.lua).
]]

ix.interact.Add("diceRoll", {
	target = "entity",
	classes = {ix_mafia_dicetable = true},
	label = function()
		return "Roll against the house (" .. ix.currency.Get(ix.config.Get("mafiaDiceMinBet", 10)) .. " to " ..
			ix.currency.Get(ix.config.Get("mafiaDiceMaxBet", 500)) .. ")"
	end,
	fields = {{key = "bet", type = "number", label = "Bet", min = 1}},
	Show = function(client) return !client:IsRestricted() end,
	Run = function(client, _, values) return ix.gambling.Roll(client, values.bet) end
})

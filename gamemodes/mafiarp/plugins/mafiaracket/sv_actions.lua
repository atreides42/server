--[[
	SERVER ONLY. The numbers game in the C menu, on any shopkeeper (see schema/sh_interact.lua).
	Collecting and statements stay in the shopkeeper's own window (E).
]]

ix.interact.Add("numbersBet", {
	target = "entity",
	classes = {ix_mafia_shopkeeper = true},
	section = "Money",
	label = "Play the numbers",
	fields = {
		{key = "number", type = "text", label = "Three digits", max = 3, placeholder = "417"},
		{key = "bet", type = "number", label = "Bet", min = 1, optional = true}
	},
	Show = function(client) return !client:IsRestricted() end,
	Run = function(client, _, values) return ix.racket.PlaceBet(client, values.number, values.bet) end
})

--[[
	MafiaRP Economy: bank accounts and cash at risk.

	  sv_bank.lua    SERVER  deposits and withdrawals, distance checks, death drops
	  cl_bank.lua    CLIENT  the teller window
	  entities/      ix_mafia_bank, the bank teller (a cash register on a counter)

	Cash on hand is what you carry and can lose. Bank money is safe, but you can only move it
	at a teller. Spawn a teller from the Helix entities tab and make it persistent (C menu).
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Economy"
PLUGIN.author = "atreides42"
PLUGIN.description = "Bank accounts at teller counters, and cash dropped on death."

local category = "MafiaRP Economy"

ix.config.Add("mafiaDeathDropPercent", 25, "Percent of cash on hand a character drops when they die.", nil, {
	data = {min = 0, max = 100},
	category = category
})

ix.config.Add("mafiaBankMax", 5000000, "Most a character can keep in the bank.", nil, {
	data = {min = 1000, max = 100000000},
	category = category
})

ix.config.Add("mafiaStartingBank", 500, "Money a new character starts with in the bank.", nil, {
	data = {min = 0, max = 100000},
	category = category
})

-- Bank balance. isLocal: only sent to the character's own player, nobody else ever sees it.
-- bNoDisplay without OnValidate means it can't be set from the creation screen.
ix.char.RegisterVar("bank", {
	field = "bank",
	fieldType = ix.type.number,
	default = 0,
	isLocal = true,
	bNoDisplay = true
})

if (SERVER) then
	util.AddNetworkString("ixMafiaBankOpen")
	util.AddNetworkString("ixMafiaBankAction")
end

ix.util.Include("sv_bank.lua")
ix.util.Include("cl_bank.lua")

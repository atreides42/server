--[[
	MafiaRP Economy: bank accounts and cash at risk.

	  sv_bank.lua    SERVER  accounts, deposits and withdrawals, the item bank, death drops
	  cl_bank.lua    CLIENT  the banker and ATM windows
	  entities/      ix_mafia_banker (NPC who opens accounts) and ix_mafia_atm

	Talk to a banker to open an account. After that, any ATM on the map lets you move money
	in and out and open your safe deposit box (an item bank). Cash on hand is what you carry
	and can lose; money and items in the bank are safe.
	Spawn bankers and ATMs from the MafiaRP entities tab and make them persistent (C menu).
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Economy"
PLUGIN.author = "atreides42"
PLUGIN.description = "Banker NPC, ATMs, bank accounts with a safe deposit box, and cash dropped on death."

local category = "MafiaRP Economy"

ix.config.Add("mafiaDeathDropPercent", 25, "Percent of cash on hand a character drops when they die.", nil, {
	data = {min = 0, max = 100},
	category = category
})

ix.config.Add("mafiaBankMax", 5000000, "Most a character can keep in the bank.", nil, {
	data = {min = 1000, max = 100000000},
	category = category
})

ix.config.Add("mafiaAccountFee", 50, "What a banker charges to open an account.", nil, {
	data = {min = 0, max = 100000},
	category = category
})

ix.config.Add("mafiaStartingBank", 500, "Money the bank puts in a newly opened account.", nil, {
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

-- Safe deposit box size. Changing it later is fine for growing; shrinking can hide items
-- that sit outside the new size until it's grown again.
ix.mafiaBank = ix.mafiaBank or {}
ix.mafiaBank.boxWidth = 6
ix.mafiaBank.boxHeight = 5
ix.inventory.Register("mafia:bankbox", ix.mafiaBank.boxWidth, ix.mafiaBank.boxHeight)

ix.lang.AddTable("english", {
	mafiaNoAccount = "You don't have a bank account. Talk to a banker to open one."
})

if (SERVER) then
	util.AddNetworkString("ixMafiaBankerOpen")    -- server -> client: banker window
	util.AddNetworkString("ixMafiaBankerAccount") -- client -> server: "open my account"
	util.AddNetworkString("ixMafiaBankOpen")      -- server -> client: ATM window
	util.AddNetworkString("ixMafiaBankAction")    -- client -> server: deposit / withdraw
	util.AddNetworkString("ixMafiaBankBox")       -- client -> server: open the safe deposit box
end

ix.util.Include("sv_bank.lua")
ix.util.Include("cl_bank.lua")

--[[
	MafiaRP Economy: bank accounts and cash at risk.

	  sv_bank.lua    SERVER  accounts, deposits and withdrawals, the item bank, death drops
	  sv_actions.lua SERVER  handing cash to someone (C menu)
	  cl_bank.lua    CLIENT  the banker and ATM windows
	  entities/      ix_mafia_banker (NPC who opens accounts) and ix_mafia_atm

	Talk to a banker to open an account. A character can hold up to two (mafiaAccountMax): the
	first costs mafiaAccountFirstFee, each one after it mafiaAccountExtraFee. Every account has
	its own balance and its own 15-slot safe deposit box. Any ATM on the map lets you pick an
	account, move money in and out and open its box. Cash on hand is what you carry and can
	lose; money and items in the bank are safe.
	Spawn bankers and ATMs from the MafiaRP entities tab and make them persistent (C menu).
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Economy"
PLUGIN.author = "atreides42"
PLUGIN.description = "Banker NPC, ATMs, up to two bank accounts each with a safe deposit box, and cash dropped on death."

local category = "MafiaRP Economy"

ix.config.Add("mafiaDeathDropPercent", 25, "Percent of cash on hand a character drops when they die.", nil, {
	data = {min = 0, max = 100},
	category = category
})

ix.config.Add("mafiaBankMax", 5000000, "Most one bank account can hold.", nil, {
	data = {min = 1000, max = 100000000},
	category = category
})

ix.config.Add("mafiaAccountMax", 2, "How many bank accounts one character can open.", nil, {
	data = {min = 1, max = 5},
	category = category
})

ix.config.Add("mafiaAccountFirstFee", 1000, "What a banker charges to open a character's first account.", nil, {
	data = {min = 0, max = 1000000},
	category = category
})

ix.config.Add("mafiaAccountExtraFee", 10000, "What a banker charges for every account after the first.", nil, {
	data = {min = 0, max = 1000000},
	category = category
})

ix.config.Add("mafiaStartingBank", 0, "Money the bank puts in a character's first account when it opens.", nil, {
	data = {min = 0, max = 100000},
	category = category
})

-- Old single-account balance. Accounts now live in char data "mafiaAccounts" (sv_bank.lua);
-- this is only read once to move an old balance into the character's first account.
-- isLocal: only sent to the character's own player. bNoDisplay: not set at creation.
ix.char.RegisterVar("bank", {
	field = "bank",
	fieldType = ix.type.number,
	default = 0,
	isLocal = true,
	bNoDisplay = true
})

-- Safe deposit box size, 5 x 3 = 15 slots per account. Each account remembers the size its
-- box was made with, so changing this only affects boxes opened afterwards.
-- "mafia:bankbox" is the old 6 x 5 box: characters who had one keep it as their first account.
ix.mafiaBank = ix.mafiaBank or {}
ix.mafiaBank.boxWidth = 5
ix.mafiaBank.boxHeight = 3
ix.inventory.Register("mafia:account", ix.mafiaBank.boxWidth, ix.mafiaBank.boxHeight)
ix.inventory.Register("mafia:bankbox", 6, 5)

-- A character's accounts, in order: {{box = inventory ID, balance = n, w = width, h = height}, ...}.
-- Character data is networked to the owner only, so the client reads its own balances here.
function ix.mafiaBank.GetAccounts(character)
	return character and character:GetData("mafiaAccounts") or {}
end

-- What the next account would cost, given how many the character has.
function ix.mafiaBank.NextFee(count)
	if (count == 0) then
		return ix.config.Get("mafiaAccountFirstFee", 1000)
	end

	return ix.config.Get("mafiaAccountExtraFee", 10000)
end

ix.lang.AddTable("english", {
	mafiaNoAccount = "You don't have a bank account. Talk to a banker to open one."
})

if (SERVER) then
	util.AddNetworkString("ixMafiaBankerOpen")    -- server -> client: banker window
	util.AddNetworkString("ixMafiaBankerAccount") -- client -> server: "open my account"
	util.AddNetworkString("ixMafiaBankOpen")      -- server -> client: ATM window
	util.AddNetworkString("ixMafiaBankAction")    -- client -> server: deposit / withdraw (account, amount)
	util.AddNetworkString("ixMafiaBankBox")       -- client -> server: open an account's safe deposit box
end

ix.util.Include("sv_bank.lua")
ix.util.Include("sv_actions.lua")
ix.util.Include("cl_bank.lua")

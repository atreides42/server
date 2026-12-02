--[[
	MafiaRP Rackets: protection money from shopkeepers.
	Admins place shopkeeper NPCs (/ShopkeeperCreate <name>). A family member leans on one for a
	few seconds and the shop starts paying that family. Payments pile up in the shop's till and
	someone has to come and collect in person (most goes to the treasury, the rest to whoever
	collected). Another family can lean on the shop to take it over, but not while the
	protecting family has someone close by. Police can take a statement to break the racket,
	if the shopkeeper is brave enough to talk.

	  sv_racket.lua  SERVER  everything: saving, leaning, collecting, statements, payments
	  sv_numbers.lua SERVER  the numbers game, played at any shopkeeper
	  cl_racket.lua  CLIENT  the shopkeeper's window
	  entities/      ix_mafia_shopkeeper
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Rackets"
PLUGIN.author = "atreides42"
PLUGIN.description = "Protection money from shopkeepers."

ix.racket = ix.racket or {}

local category = "MafiaRP Rackets"

local function Config(key, default, description, min, max)
	ix.config.Add(key, default, description, nil, {
		data = {min = min, max = max},
		category = category
	})
end

Config("mafiaRacketPay", 75, "What a protected shop puts in its till for its family every cycle.", 0, 100000)
Config("mafiaRacketInterval", 600, "Seconds between protection payments (applies after a map change).", 60, 7200)
Config("mafiaRacketTillCap", 4, "Payments a till holds before the shop stops paying until someone collects.", 1, 50)
Config("mafiaRacketCollectorShare", 25, "Percent of a collection the collector keeps. The rest goes to the treasury.", 0, 100)
Config("mafiaRacketLeanTime", 10, "Seconds of leaning on a shopkeeper to take the shop.", 1, 120)
Config("mafiaRacketGuardRadius", 800, "A shop can't be taken while someone from its family is this close.", 0, 5000)
Config("mafiaRacketTakeoverCooldown", 600, "Seconds after a takeover before anyone can lean on the shop again.", 0, 7200)
Config("mafiaRacketTipChance", 30, "Percent chance a shopkeeper calls the police while being leaned on.", 0, 100)
Config("mafiaRacketStatementChance", 40, "Percent chance a shopkeeper talks to the police.", 0, 100)
Config("mafiaRacketStatementReward", 150, "Paid by the city to an officer whose statement breaks a racket.", 0, 100000)

if (SERVER) then
	util.AddNetworkString("ixMafiaShopOpen")   -- server -> client: shopkeeper window
	util.AddNetworkString("ixMafiaShopAction") -- client -> server: lean / collect / statement

	ix.log.AddType("mafiaRacket", function(client, text)
		return string.format("%s %s", IsValid(client) and client:Name() or "The server", text)
	end)
end

Config("mafiaNumbersInterval", 1800, "Seconds between draws of the numbers game.", 300, 86400)
Config("mafiaNumbersMinBet", 10, "Smallest bet on the numbers.", 1, 10000)
Config("mafiaNumbersMaxBet", 200, "Largest bet on the numbers.", 1, 100000)
Config("mafiaNumbersOdds", 500, "A straight hit (all three digits) pays this many times the bet.", 1, 5000)
Config("mafiaNumbersTwoOdds", 40, "Matching the last two digits pays this many times the bet.", 0, 500)
Config("mafiaNumbersHouseCut", 10, "Percent of every bet that goes to the family protecting the shop it was placed at.", 0, 100)

ix.util.Include("sv_racket.lua")
ix.util.Include("sv_numbers.lua")
ix.util.Include("cl_racket.lua")

ix.command.Add("ShopkeeperCreate", {
	description = "Put a shopkeeper who can be shaken down where you're looking.",
	adminOnly = true,
	arguments = ix.type.text,
	OnRun = function(self, client, name)
		return ix.racket.Create(client, name)
	end
})

ix.command.Add("Numbers", {
	description = "Play the numbers at a shopkeeper: pick three digits and a bet.",
	arguments = {ix.type.string, bit.bor(ix.type.number, ix.type.optional)},
	OnRun = function(self, client, number, bet)
		return ix.racket.PlaceBet(client, number, bet)
	end
})

ix.command.Add("ShopkeeperRemove", {
	description = "Remove the shopkeeper you're looking at.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.racket.Remove(client)
	end
})

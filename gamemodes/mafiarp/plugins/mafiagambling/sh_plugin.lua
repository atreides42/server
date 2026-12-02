--[[
	MafiaRP Gambling: dice tables.

	Admins place dice tables (/DiceTableCreate). /Roll <bet> at a table plays against the house,
	street dice style: 7 or 11 on the first throw wins, 2, 3 or 12 loses, anything else is your
	point and you keep throwing until you make it again (win) or throw a 7 (lose). Wins pay even money.

	The house is whichever family holds the turf the table stands on. Lost bets go into the
	table's float and are paid into that family's treasury every so often; wins are paid out of the
	float first, then the treasury, so a hot streak can cost a family real money. A table on nobody's
	turf is run by the city. Members can't play their own family's table.

	  sv_dice.lua SERVER  placing, saving, rolling, settling the float
	  entities/   ix_mafia_dicetable
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Gambling"
PLUGIN.author = "atreides42"
PLUGIN.description = "Dice tables run by whoever holds the turf."

ix.gambling = ix.gambling or {}

local category = "MafiaRP Gambling"

local function Config(key, default, description, min, max)
	ix.config.Add(key, default, description, nil, {
		data = {min = min, max = max},
		category = category
	})
end

Config("mafiaDiceMinBet", 10, "Smallest bet at a dice table.", 1, 100000)
Config("mafiaDiceMaxBet", 500, "Largest bet at a dice table.", 1, 1000000)
Config("mafiaDiceCooldown", 4, "Seconds between one player's rolls.", 1, 60)
Config("mafiaDiceSettleInterval", 600, "Seconds between paying each table's float into its family's treasury.", 60, 7200)

ix.util.Include("sv_dice.lua")

if (SERVER) then
	ix.log.AddType("mafiaGambling", function(client, text)
		return string.format("%s %s", IsValid(client) and client:Name() or "The server", text)
	end)
end

ix.command.Add("Roll", {
	description = "Throw dice against the house at a dice table.",
	arguments = ix.type.number,
	OnRun = function(self, client, bet)
		return ix.gambling.Roll(client, bet)
	end
})

ix.command.Add("DiceTableCreate", {
	description = "Put a dice table where you're looking.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.gambling.Create(client)
	end
})

ix.command.Add("DiceTableRemove", {
	description = "Remove the dice table you're looking at.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.gambling.Remove(client)
	end
})

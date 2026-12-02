--[[
	MafiaRP Bootlegging: stills that brew moonshine, liquor runs to speakeasies, and police raids.
	The Copper Still item (schema/items/sh_still.lua) spawns the ix_mafia_still entity.
	All brewing, collecting and raiding happens on the server, in the entity and sv_bootleg.lua.

	  E on a still          take the finished jars (anyone can: theft is fair game)
	  Alt + E (owner only)  pack it up and put it back in your inventory
	  E as police           smash it and get the bounty (needs the "raid" permission)

	Liquor runs (sv_runs.lua, cl_runs.lua): a family member buys a crate at a warehouse
	(/PickupCrate) and drives it to the speakeasy written on it. Whoever holds the crate when it
	reaches that speakeasy gets paid, so crates can be hijacked, and police can seize them.
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Bootlegging"
PLUGIN.author = "atreides42"
PLUGIN.description = "Moonshine stills and police raids."

local category = "MafiaRP Bootlegging"

ix.config.Add("mafiaStillBrewTime", 300, "Seconds for a still to brew one jar.", nil, {
	data = {min = 10, max = 3600},
	category = category
})

ix.config.Add("mafiaStillMaxJars", 4, "Jars a still holds before it stops brewing.", nil, {
	data = {min = 1, max = 20},
	category = category
})

ix.config.Add("mafiaStillLimit", 2, "Stills one character can have set up at once.", nil, {
	data = {min = 1, max = 10},
	category = category
})

ix.config.Add("mafiaStillTurfBonus", 25, "Percent faster brewing when the still is on its owner's family turf.", nil, {
	data = {min = 0, max = 90},
	category = category
})

ix.config.Add("mafiaRaidReward", 150, "Money an officer is paid by the city for smashing a still.", nil, {
	data = {min = 0, max = 10000},
	category = category
})

ix.config.Add("mafiaRaidMinAge", 180, "Seconds a still must have been running before smashing it pays a bounty (stops officers planting their own).", nil, {
	data = {min = 0, max = 3600},
	category = category
})

-- Liquor runs. Numbers are first guesses.
ix.config.Add("mafiaRunCost", 300, "What a family member pays at the warehouse for a crate of liquor.", nil, {
	data = {min = 0, max = 100000},
	category = category
})

ix.config.Add("mafiaRunPayout", 1000, "What a speakeasy pays for a delivered crate.", nil, {
	data = {min = 0, max = 100000},
	category = category
})

ix.config.Add("mafiaRunTreasuryShare", 50, "Percent of a delivery's payout that goes to the family treasury. The driver keeps the rest.", nil, {
	data = {min = 0, max = 100},
	category = category
})

ix.config.Add("mafiaRunCooldown", 900, "Seconds before the same character can pick up another crate.", nil, {
	data = {min = 0, max = 7200},
	category = category
})

ix.config.Add("mafiaRunTipChance", 35, "Percent chance the police get a tip when a crate is picked up.", nil, {
	data = {min = 0, max = 100},
	category = category
})

ix.bootleg = ix.bootleg or {}

ix.util.Include("sv_bootleg.lua")
ix.util.Include("sv_runs.lua")
ix.util.Include("cl_runs.lua")

ix.command.Add("RunAddPickup", {
	description = "Mark where you're standing as a warehouse where liquor runs start.",
	adminOnly = true,
	arguments = ix.type.text,
	OnRun = function(self, client, name)
		return ix.bootleg.AddRunPoint(client, "pickups", name)
	end
})

ix.command.Add("RunAddDrop", {
	description = "Mark where you're standing as a speakeasy that takes deliveries.",
	adminOnly = true,
	arguments = ix.type.text,
	OnRun = function(self, client, name)
		return ix.bootleg.AddRunPoint(client, "drops", name)
	end
})

ix.command.Add("RunClearPoints", {
	description = "Remove every warehouse and speakeasy point on this map.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.bootleg.ClearRunPoints()
	end
})

ix.command.Add("PickupCrate", {
	description = "Buy a crate of liquor at the warehouse to deliver to a speakeasy.",
	OnRun = function(self, client)
		return ix.bootleg.StartRun(client)
	end
})

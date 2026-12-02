--[[
	MafiaRP Bootlegging: stills that brew moonshine, and police raids.
	The Copper Still item (schema/items/sh_still.lua) spawns the ix_mafia_still entity.
	All brewing, collecting and raiding happens on the server, in the entity and sv_bootleg.lua.

	  E on a still          take the finished jars (anyone can: theft is fair game)
	  Alt + E (owner only)  pack it up and put it back in your inventory
	  E as police           smash it and get the bounty (needs the "raid" permission)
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

ix.util.Include("sv_bootleg.lua")

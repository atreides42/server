--[[
	MafiaRP Street: robbing people and bribing police.

	Rob:   rob someone tied up or cuffed (C menu on them). Downed isn't
	       enough: tie them up first. After a few seconds you take part of the cash
	       they carry and any loot (marked bills, drugs). Nobody can be robbed
	       twice in a row inside mafiaRobCooldown.
	Bribe: offer an officer an envelope (C menu on them). They get a card to take it or wave it off.
	       Paying off an officer takes your name off the wanted list. Internal Affairs sometimes
	       finds out: the officer is fined, loses a rank and makes the paper.

	  sv_street.lua  SERVER  everything
	  sv_actions.lua SERVER  the C menu lines
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Street"
PLUGIN.author = "atreides42"
PLUGIN.description = "Robbing people and bribing the police."

ix.street = ix.street or {}

local category = "MafiaRP Street"

local function Config(key, default, description, min, max)
	ix.config.Add(key, default, description, nil, {
		data = {min = min, max = max},
		category = category
	})
end

Config("mafiaRobTime", 6, "Seconds it takes to go through someone's pockets.", 0, 60)
Config("mafiaRobPercent", 50, "Percent of the cash someone carries that a robbery takes.", 0, 100)
Config("mafiaRobMax", 2000, "Most cash one robbery can take.", 0, 1000000)
Config("mafiaRobCooldown", 900, "Seconds after being robbed before someone can be robbed again.", 0, 7200)
Config("mafiaRobTipChance", 25, "Percent chance a robbery gets reported to the police.", 0, 100)
Config("mafiaBribeWindow", 30, "Seconds an officer has to take a bribe.", 5, 300)
Config("mafiaBribeRisk", 15, "Percent chance Internal Affairs finds out about a bribe.", 0, 100)
Config("mafiaBribeFine", 200, "Percent of a discovered bribe the officer is fined (from cash on hand).", 0, 1000)

ix.util.Include("sv_street.lua")
ix.util.Include("sv_actions.lua")

if (SERVER) then
	ix.log.AddType("mafiaStreet", function(client, text)
		return string.format("%s %s", IsValid(client) and client:Name() or "The server", text)
	end)
end

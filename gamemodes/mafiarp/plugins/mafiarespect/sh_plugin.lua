--[[
	MafiaRP Respect: how much the street fears each family.

	Families earn respect by doing family business: taking and holding turf, shaking down shops,
	finished contracts, liquor runs, heists, buying fronts and winning fights with rival families.
	They lose it when members get jailed, fronts get padlocked, shopkeepers talk and turf is lost.
	It cools off a little every hour, so it shows what a family has done lately.

	Standing comes in tiers. Each tier above the first makes protected shops pay more and makes
	shopkeepers less willing to talk to the police. A new tier makes the paper.
	/Families shows everyone the standings. Members see their own in the Family tab's holdings.

	Truces: an Underboss or Don offers one with /Truce <family> and the other side's takes it with
	/AcceptTruce <family>. While it lasts neither family can take the other's turf or shops, and a
	member killing one of theirs breaks it at a heavy cost in respect.

	  sv_respect.lua SERVER  points, tiers, decay, saving, kills between families
	  sv_truce.lua   SERVER  truces: offers, acceptance, breaking them
	Other plugins call ix.respect.Add(factionIndex, amount, reason) if this plugin is loaded.
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Respect"
PLUGIN.author = "atreides42"
PLUGIN.description = "Family standing on the street, with tiers and perks."

ix.respect = ix.respect or {}

-- Points needed for each tier, lowest first.
ix.respect.tiers = {
	{points = 0, name = "Nobodies"},
	{points = 50, name = "Known"},
	{points = 150, name = "Respected"},
	{points = 400, name = "Feared"},
	{points = 1000, name = "Untouchable"}
}

local category = "MafiaRP Respect"

local function Config(key, default, description, min, max)
	ix.config.Add(key, default, description, nil, {
		data = {min = min, max = max},
		category = category
	})
end

Config("mafiaRespectDecay", 3, "Percent of each family's respect that cools off every hour.", 0, 100)
Config("mafiaRespectRacketBonus", 10, "Extra percent protected shops pay for each tier above the first.", 0, 100)
Config("mafiaRespectSilence", 5, "Points off a shopkeeper's chance to talk to police for each tier above the first.", 0, 50)
Config("mafiaTruceTime", 3600, "Seconds a truce between two families lasts.", 300, 86400)
Config("mafiaTruceBreakPenalty", 30, "Respect a family loses for killing someone from a family they're at truce with.", 0, 1000)
Config("mafiaRespectKill", 3, "Respect for killing a member of a rival family (once per victim per 10 minutes).", 0, 100)

ix.util.Include("sv_respect.lua")
ix.util.Include("sv_truce.lua")

if (SERVER) then
	ix.log.AddType("mafiaRespect", function(client, text)
		return text
	end)
end

ix.command.Add("Truce", {
	description = "Offer another family a truce (Underboss or Don).",
	arguments = ix.type.text,
	OnRun = function(self, client, family)
		return ix.respect.OfferTruce(client, family)
	end
})

ix.command.Add("AcceptTruce", {
	description = "Accept the truce another family offered (Underboss or Don).",
	arguments = ix.type.text,
	OnRun = function(self, client, family)
		return ix.respect.AcceptTruce(client, family)
	end
})

ix.command.Add("Families", {
	description = "Who runs this city: every family's standing on the street.",
	OnRun = function(self, client)
		return ix.respect.ShowStandings(client)
	end
})

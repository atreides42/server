--[[
	MafiaRP Respect: how much the street fears each family.

	Families earn respect by doing family business: taking and holding turf, shaking down shops,
	finished contracts, liquor runs, heists, buying fronts and winning fights with rival families.
	They lose it when members get jailed, fronts get padlocked, shopkeepers talk and turf is lost.
	It cools off a little every hour, so it shows what a family has done lately.

	Standing comes in tiers. Each tier above the first makes protected shops pay more and makes
	shopkeepers less willing to talk to the police. A new tier makes the paper.
	/Families shows everyone the standings. Members see their own in the Family tab's holdings.

	  sv_respect.lua SERVER  points, tiers, decay, saving, kills between families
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
Config("mafiaRespectKill", 3, "Respect for killing a member of a rival family (once per victim per 10 minutes).", 0, 100)

ix.util.Include("sv_respect.lua")

if (SERVER) then
	ix.log.AddType("mafiaRespect", function(client, text)
		return text
	end)
end

ix.command.Add("Families", {
	description = "Who runs this city: every family's standing on the street.",
	OnRun = function(self, client)
		return ix.respect.ShowStandings(client)
	end
})

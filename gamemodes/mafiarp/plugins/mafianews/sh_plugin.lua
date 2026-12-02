--[[
	MafiaRP News: "The City Herald". Big events (a vault cracked, turf changing hands, a front
	shut down, a body found) print a headline on everyone's screen, and players can buy a
	classified ad with /Paper. The server writes every headline; clients only show the card.

	Other plugins publish with:  if (ix.news) then ix.news.Publish(headline, subline) end
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP News"
PLUGIN.author = "atreides42"
PLUGIN.description = "The City Herald: automatic headlines and paid classified ads."

ix.news = ix.news or {}

ix.config.Add("mafiaNewsAdCost", 100, "What a classified ad in the paper costs.", nil, {
	data = {min = 0, max = 100000},
	category = "MafiaRP News"
})

ix.config.Add("mafiaNewsAdCooldown", 300, "Seconds between ads from the same player.", nil, {
	data = {min = 0, max = 3600},
	category = "MafiaRP News"
})

ix.option.Add("mafiaNewsCards", ix.type.bool, true, {
	category = "MafiaRP"
})

ix.lang.AddTable("english", {
	optMafiaNewsCards = "Show newspaper headlines",
	optdMafiaNewsCards = "The City Herald card at the top of the screen when something big happens."
})

if (SERVER) then
	util.AddNetworkString("ixMafiaNews")
end

ix.util.Include("sv_news.lua")
ix.util.Include("cl_news.lua")

ix.command.Add("Paper", {
	description = "Buy a classified ad in the City Herald.",
	arguments = ix.type.text,
	OnRun = function(self, client, text)
		return ix.news.BuyAd(client, text)
	end
})

ix.command.Add("News", {
	description = "Read the last few headlines.",
	OnRun = function(self, client)
		return Schema.PrintLines(client, ix.news.Recent())
	end
})

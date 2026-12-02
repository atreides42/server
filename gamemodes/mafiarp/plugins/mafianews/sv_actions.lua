--[[
	SERVER ONLY. The paper in the C menu (see schema/sh_interact.lua).
]]

ix.interact.Add("newsRead", {
	target = "self",
	section = "Town",
	order = 30,
	label = "Read the paper",
	Show = function() return true end,
	Run = function() return ix.news.Recent() end
})

ix.interact.Add("newsAd", {
	target = "self",
	section = "Town",
	order = 31,
	label = function()
		local cost = ix.config.Get("mafiaNewsAdCost", 100)
		return "Place a classified ad" .. (cost > 0 and (" (" .. ix.currency.Get(cost) .. ")") or "")
	end,
	fields = {{key = "text", type = "text", label = "The ad", max = 90, placeholder = "Used Buick, runs good"}},
	Show = function() return true end,
	Run = function(client, _, values) return ix.news.BuyAd(client, values.text) end
})

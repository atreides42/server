--[[
	SERVER ONLY. Food lines in the C menu (see schema/sh_interact.lua). Deeds, suppliers and
	stoves keep their own windows (E).
]]

ix.interact.Add("foodSkill", {
	target = "self",
	section = "Notes",
	order = 20,
	label = "Your cooking",
	Show = function() return true end,
	Run = function(client) return ix.food.SkillReport(client) end
})

ix.interact.Add("foodProperties", {
	target = "self",
	section = "Notes",
	order = 30,
	label = "Your properties",
	Show = function(client) return ix.food.HasAnyProperty(client:GetCharacter()) end,
	Run = function(client) return ix.food.MyProperties(client) end
})

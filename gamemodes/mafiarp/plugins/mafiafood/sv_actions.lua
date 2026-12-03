--[[
	SERVER ONLY. Food lines in the C menu (see schema/sh_interact.lua). Suppliers and stoves keep
	their own windows (E). Your faction's properties are listed by the mafiadoors plugin.
]]

ix.interact.Add("foodSkill", {
	target = "self",
	section = "Notes",
	order = 20,
	label = "Your cooking",
	Show = function() return true end,
	Run = function(client) return ix.food.SkillReport(client) end
})

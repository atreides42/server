--[[
	SERVER ONLY. Evidence in the C menu (see schema/sh_interact.lua). Bagging casings stays on E.
]]

local function Police(client)
	local character = client:GetCharacter()
	return character != nil and ix.org.IsPolice(character:GetFaction()) and !client:IsRestricted()
end

ix.interact.Add("evidenceDust", {
	target = "entity",
	section = "Police",
	order = 90,
	label = "Dust for prints",
	reach = 96,
	Show = function(client, target) return Police(client) and target:GetClass() != "ix_mafia_evidence" end,
	Run = function(client) return ix.evidence.Dust(client) end
})

ix.interact.Add("evidenceCases", {
	target = "self",
	section = "Police",
	order = 70,
	label = "Open case files",
	Show = Police,
	Run = function(client) return ix.evidence.ListCases(client) end
})

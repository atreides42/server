--[[
	SERVER ONLY. Payphone lines in the C menu (see schema/sh_interact.lua). Picking up the
	phone stays on E.
]]

local PHONE = {ix_mafia_payphone = true}

ix.interact.Add("phoneWiretap", {
	target = "entity",
	classes = PHONE,
	section = "Police",
	label = "Tap the line",
	Show = function(client) return ix.law != nil and ix.law.CheckOfficer(client, "raid") == nil end,
	Run = function(client) return ix.phones.Wiretap(client) end
})

ix.interact.Add("phoneSweep", {
	target = "entity",
	classes = PHONE,
	section = "Family",
	label = "Check it for a tap",
	Show = function(client)
		local character = client:GetCharacter()
		return !client:IsRestricted() and ix.org.IsFamily(character:GetFaction())
	end,
	Run = function(client) return ix.phones.Sweep(client) end
})

--[[
	SERVER ONLY. Wounds in the C menu (see schema/sh_interact.lua).
]]

ix.interact.Add("woundsRevive", {
	target = "player",
	order = 5,
	label = "Patch them up",
	Show = function(client, target) return !client:IsRestricted() and ix.wounds.IsDowned(target) end,
	Run = function(client) return ix.wounds.TryRevive(client) end
})

ix.interact.Add("woundsGiveUp", {
	target = "self",
	order = 1,
	label = "Give up",
	Show = function(client) return ix.wounds.IsDowned(client) end,
	Run = function(client)
		local asked, err = ix.interact.Ask(client, {
			title = "Bleeding out",
			text = "Stop fighting it?",
			accept = "Let go",
			decline = "Hold on",
			seconds = 15
		}, function(bAccepted)
			if (bAccepted) then
				return ix.wounds.GiveUp(client)
			end
		end)

		return !asked and err or nil
	end
})

--[[
	Admin commands for setting up the jail. Officers and everyone else use the C menu
	(sv_actions.lua). Shared so admins get autocomplete; OnRun only runs on the server.
]]

ix.command.Add("JailAddSpot", {
	description = "Mark where you're standing as a jail cell.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.law.AddCell(client)
	end
})

ix.command.Add("JailClearSpots", {
	description = "Remove every jail cell spot on this map.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.law.ClearCells()
	end
})

ix.command.Add("JailSetRelease", {
	description = "Mark where you're standing as the release point and bail desk.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.law.SetRelease(client)
	end
})

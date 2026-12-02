--[[
	MafiaRP Phones: payphones. Drop a coin and call the police (anonymously: they hear what you
	said and where the phone is, not who you are) or ring your family or department.
	Police with a warrant can /Wiretap a payphone: family calls made from it are relayed to them,
	caller's name and all. Families can /Sweep a phone for a tap and pull it out.
	Admins place them with /PayphoneCreate. The server sends every message; the client only has
	the little dialling window.
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Phones"
PLUGIN.author = "atreides42"
PLUGIN.description = "Payphones: anonymous tips to the police and calls to your family."

ix.config.Add("mafiaPhoneCost", 1, "What a payphone call costs.", nil, {
	data = {min = 0, max = 1000},
	category = "MafiaRP Phones"
})

ix.config.Add("mafiaPhoneCooldown", 30, "Seconds between calls from the same player.", nil, {
	data = {min = 0, max = 600},
	category = "MafiaRP Phones"
})

ix.config.Add("mafiaWiretapTime", 1800, "Seconds a wiretap stays on a payphone.", nil, {
	data = {min = 60, max = 86400},
	category = "MafiaRP Phones"
})

if (SERVER) then
	util.AddNetworkString("ixMafiaPhoneOpen") -- server -> client: open the dialling window
	util.AddNetworkString("ixMafiaPhoneCall") -- client -> server: who to call and what to say
end

ix.util.Include("sv_phones.lua")
ix.util.Include("cl_phones.lua")

ix.command.Add("PayphoneCreate", {
	description = "Put a payphone where you're looking (on a wall or the floor).",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.phones.Create(client)
	end
})

ix.command.Add("Wiretap", {
	description = "Tap the payphone you're looking at (police, needs a warrant on a family).",
	OnRun = function(self, client)
		return ix.phones.Wiretap(client)
	end
})

ix.command.Add("Sweep", {
	description = "Check the payphone you're looking at for a police tap (families).",
	OnRun = function(self, client)
		return ix.phones.Sweep(client)
	end
})

ix.command.Add("PayphoneRemove", {
	description = "Remove the payphone you're looking at.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.phones.Remove(client)
	end
})

--[[
	MafiaRP Organisations: ranks, invitations, family treasuries and payroll.

	File layout (server-heavy by design):
	  sv_treasury.lua  SERVER  family money: balances, ledger, saving
	  sv_members.lua   SERVER  invites, promotions, removals (online and offline characters)
	  sv_payroll.lua   SERVER  one shared payroll timer for everyone
	  sv_net.lua       SERVER  answers the family menu and checks every request it sends
	  sh_commands.lua  SHARED  chat commands (shared so the client gets autocomplete; they run on the server)
	  cl_menu.lua      CLIENT  the "Family" / "Department" tab, draws what the server sends
	  cl_invite.lua    CLIENT  the small invitation card

	Rank tables live on each faction file (schema/factions). Read-only helpers are in schema/sh_orgs.lua.
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Organisations"
PLUGIN.author = "atreides42"
PLUGIN.description = "Crime families and the police: ranks, invites, treasuries and pay."

local category = "MafiaRP Organisations"

ix.config.Add("mafiaPayInterval", 600, "Seconds between paychecks.", function(_, newValue)
	if (SERVER and timer.Exists("ixMafiaPayroll")) then
		timer.Adjust("ixMafiaPayroll", math.max(newValue, 30), 0)
	end
end, {
	data = {min = 30, max = 3600},
	category = category
})

ix.config.Add("mafiaInviteTime", 60, "Seconds a player has to accept an invitation.", nil, {
	data = {min = 10, max = 600},
	category = category
})

ix.config.Add("mafiaLeaveCooldown", 900, "Seconds before a character who left or was removed can be invited again.", nil, {
	data = {min = 0, max = 86400},
	category = category
})

ix.config.Add("mafiaMadeRequired", true, "Families can only promote an Associate who has made their bones (killed a rival or finished a contract).", nil, {
	category = category
})

ix.config.Add("mafiaTreasuryMax", 1000000, "Most a family treasury can hold.", nil, {
	data = {min = 1000, max = 100000000},
	category = category
})

ix.lang.AddTable("english", {
	family = "Family",
	department = "Department",
	mafiaNoOrg = "You aren't in a family or the department.",
	mafiaNoPerm = "Your rank can't do that.",
	mafiaNotFamily = "Only crime families have a treasury.",
	mafiaInvalidAmount = "Enter a whole amount above zero.",
	mafiaTooFar = "You need to be closer.",
	mafiaSlowDown = "Slow down a little."
})

if (SERVER) then
	util.AddNetworkString("ixMafiaTreasury")   -- server -> members: new balance
	util.AddNetworkString("ixMafiaOrgRequest") -- client -> server: "send me the menu data"
	util.AddNetworkString("ixMafiaOrgData")    -- server -> client: roster, ledger, balance
	util.AddNetworkString("ixMafiaOrgAction")  -- client -> server: a button press, checked like a command
	util.AddNetworkString("ixMafiaInvite")     -- server -> client: show / hide the invitation card
end

ix.util.Include("sv_treasury.lua")
ix.util.Include("sv_members.lua")
ix.util.Include("sv_payroll.lua")
ix.util.Include("sv_net.lua")
ix.util.Include("sh_commands.lua")
ix.util.Include("cl_menu.lua")
ix.util.Include("cl_invite.lua")

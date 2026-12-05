--[[
	MafiaRP scoreboard (Tab). Names and faces only of people your character knows.

	The server decides who each player may see and sends only that: an unknown person arrives as
	"Unknown" with no name, face or organisation, so there is nothing to read out of the client.
	  sv_plugin.lua      who is known, and the per-viewer list it sends
	  sv_actions.lua     introducing yourself (C menu)
	  cl_scoreboard.lua  the panel (draws what the server sent, decides nothing)

	Always known: police, and any faction with FACTION.isGovernment or FACTION.isGloballyRecognized.
	Otherwise a character is known through Helix's recognition (character:DoesRecognize).
	Organisation names show only for those public factions and for your own faction.
	Admins see everyone, with unknown people marked, so they can handle reports.
]]

PLUGIN.name = "MafiaRP Scoreboard"
PLUGIN.author = "atreides42"
PLUGIN.description = "Tab scoreboard that hides strangers' names and faces."

ix.mafiaScoreboard = ix.mafiaScoreboard or {}

-- Factions everyone recognises on sight: police and government.
function ix.mafiaScoreboard.IsPublicFaction(index)
	local faction = ix.faction.indices[index]

	return faction != nil and (faction.isPolice == true or faction.isGovernment == true
		or faction.isGloballyRecognized == true)
end

ix.util.Include("sv_plugin.lua")
ix.util.Include("sv_actions.lua")
ix.util.Include("cl_scoreboard.lua")

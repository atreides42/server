--[[
	MafiaRP Evidence: shootings and break-ins leave traces, and detectives build cases from them.

	Gunfire drops shell casings where the shooter stood. Cracking a safe or picking a lock leaves
	fingerprints on it, unless the thief carries gloves. Police bag casings (E) and dust for
	prints (/Dust). Each piece is filed against whoever left it, without a name, until enough
	pieces point at the same person: then the lab names them and they go on the wanted list.
	Anyone else can pick a casing up to get rid of it, so cleaning up after a job matters.

	  sv_evidence.lua SERVER  casings, prints, bagging, cases, expiry
	  entities/       ix_mafia_evidence (draws a faint label for police close by)
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Evidence"
PLUGIN.author = "atreides42"
PLUGIN.description = "Shell casings, fingerprints and detective work."

ix.evidence = ix.evidence or {}

local category = "MafiaRP Evidence"

local function Config(key, default, description, min, max)
	ix.config.Add(key, default, description, nil, {
		data = {min = min, max = max},
		category = category
	})
end

Config("mafiaEvidenceCasingInterval", 4, "A shooter drops at most one casing every this many seconds.", 1, 60)
Config("mafiaEvidenceLifetime", 1200, "Seconds casings and prints stay before they're gone.", 60, 7200)
Config("mafiaEvidenceMax", 80, "Most casings lying around the map at once. The oldest go first.", 10, 500)
Config("mafiaEvidenceNeeded", 3, "Pieces of evidence against one person before the lab names them.", 1, 20)
Config("mafiaEvidenceCaseTime", 3600, "Seconds a piece of evidence stays useful in a case file.", 300, 86400)
Config("mafiaEvidenceReward", 100, "Paid by the city to the officer whose evidence names a suspect.", 0, 100000)
Config("mafiaEvidenceBagTime", 2, "Seconds to bag or pick up a casing.", 0, 30)
Config("mafiaEvidenceDustTime", 4, "Seconds to dust something for prints.", 0, 30)

ix.util.Include("sv_evidence.lua")

if (SERVER) then
	ix.log.AddType("mafiaEvidence", function(client, text)
		return string.format("%s %s", IsValid(client) and client:Name() or "The server", text)
	end)
end

ix.command.Add("Dust", {
	description = "Dust the door, safe or object you're looking at for fingerprints (police).",
	OnRun = function(self, client)
		return ix.evidence.Dust(client)
	end
})

ix.command.Add("Evidence", {
	description = "List the open case files (police).",
	OnRun = function(self, client)
		return ix.evidence.ListCases(client)
	end
})

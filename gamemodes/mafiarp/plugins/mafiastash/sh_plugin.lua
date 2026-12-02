--[[
	MafiaRP Stash: a family's hidden storage, and what happens when someone finds it.

	Admins place a stash for a family (/StashCreate <family>). Members open it with E: a shared
	inventory for guns, marked bills, liquor and anything else the family doesn't want on them.
	Rival crews can work the padlock with a Lockpick Set; the owners hear about it as soon as they
	start, and if it opens the thieves have a minute to clean it out. Police need a warrant on the
	family (an informant, or a solved evidence case against a member) to raid it: every piece of
	contraband inside is seized, and the officer gets the usual share of its value.

	  sv_stash.lua SERVER  placing, saving, opening, break-ins, raids
	  entities/    ix_mafia_stash (only the owning family sees a label)
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Stash"
PLUGIN.author = "atreides42"
PLUGIN.description = "Family stashes, break-ins and police raids with a warrant."

ix.stash = ix.stash or {}
ix.stash.width = 6
ix.stash.height = 4

ix.inventory.Register("mafia:stash", ix.stash.width, ix.stash.height)

local category = "MafiaRP Stash"

local function Config(key, default, description, min, max)
	ix.config.Add(key, default, description, nil, {
		data = {min = min, max = max},
		category = category
	})
end

Config("mafiaStashPickTime", 20, "Seconds to pick another family's stash padlock. The owners are told when it starts.", 1, 300)
Config("mafiaStashLootTime", 60, "Seconds thieves have to take things after the padlock opens.", 10, 600)
Config("mafiaStashRaidTime", 8, "Seconds police spend searching a stash.", 1, 120)
Config("mafiaStashRaidCooldown", 1800, "Seconds after a raid before the same stash can be raided again.", 0, 86400)

ix.util.Include("sv_stash.lua")

if (SERVER) then
	ix.log.AddType("mafiaStash", function(client, text)
		return string.format("%s %s", IsValid(client) and client:Name() or "The server", text)
	end)
end

ix.command.Add("StashCreate", {
	description = "Put a family's stash where you're looking.",
	adminOnly = true,
	arguments = ix.type.text,
	OnRun = function(self, client, family)
		return ix.stash.Create(client, family)
	end
})

ix.command.Add("StashRemove", {
	description = "Remove the stash you're looking at (its contents are lost).",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.stash.Remove(client)
	end
})

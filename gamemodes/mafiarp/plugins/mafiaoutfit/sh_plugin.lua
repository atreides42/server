--[[
	MafiaRP Outfits: modular heads and clothing.

	A character is an invisible "rig" player model (it only carries the skeleton, animations,
	hitboxes and ragdoll physics) with separate part models bonemerged onto it: a head, hands,
	and one model per clothing slot. Parts come from complete player models, cut up by
	tools/outfit (see its README), so a head from one model can wear a shirt from a second,
	pants from a third and a jacket from a fourth.

	  sh_registry.lua  the registry: rigs, heads, default parts, clothing slots and items
	  sh_vars.lua      the "head" character var and the creation checks (both sides use them)
	  sv_outfit.lua    SERVER: works out what a character wears and puts the parts on them,
	                   their ragdolls and their corpse; first-person hands
	  sv_store.lua     SERVER: clothing stores (buying)
	  sv_actions.lua   SERVER: "Put on" / "Take off" in the C menu, admin commands
	  cl_outfit.lua    CLIENT: dressing model previews (character menu) and the store window
	  parts/           one registration file per source model, written by tools/outfit
	  items/base/      the clothing item base; every clothing item is made from it

	Ownership is ordinary Helix inventory: a clothing item is something you carry, and a worn
	item is one with data "equip" = true. Every decision (what you can wear, what goes over
	what, what a store sells you) is made on the server. Clients only draw.

	Characters made before this plugin (or in a faction with FACTION.outfitHeads = false) keep
	their complete player model and are left alone.
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Outfits"
PLUGIN.author = "atreides42"
PLUGIN.description = "Modular heads and clothing: pick a head, buy clothes, mix and match."

ix.outfit = ix.outfit or {}

local category = "MafiaRP Outfits"

ix.config.Add("mafiaOutfitCorpseTime", 120, "Seconds a dressed body stays on the ground after death.", nil, {
	data = {min = 5, max = 1800},
	category = category
})

ix.config.Add("mafiaClothierPricePercent", 100, "Percent of each clothing item's price that clothing stores charge.", nil, {
	data = {min = 0, max = 1000},
	category = category
})

ix.lang.AddTable("english", {
	mafiaNeedHead = "Pick a face for your character.",
	mafiaBadHead = "That face isn't available to this character."
})

ix.util.Include("sh_registry.lua")
ix.util.Include("sh_vars.lua")
ix.util.Include("sv_outfit.lua")
ix.util.Include("sv_store.lua")
ix.util.Include("sv_actions.lua")
ix.util.Include("cl_outfit.lua")

-- Generated registrations (one file per source model, plus the rigs).
ix.util.IncludeDir(PLUGIN.folder .. "/parts", true)

ix.command.Add("ClothierCreate", {
	description = "Put a clothing store clerk where you're looking. Optional line: only sell items tagged with it.",
	adminOnly = true,
	arguments = {ix.type.string, bit.bor(ix.type.string, ix.type.optional)},
	OnRun = function(self, client, name, line)
		return ix.outfit.CreateClothier(client, name, line)
	end
})

ix.command.Add("ClothierRemove", {
	description = "Remove the clothing store clerk you're looking at.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.outfit.RemoveClothier(client)
	end
})

ix.command.Add("OutfitSetHead", {
	description = "Give a character a head from the outfit list (turns a complete-model character into a dressed one).",
	adminOnly = true,
	arguments = {ix.type.character, ix.type.string},
	OnRun = function(self, client, character, headID)
		return ix.outfit.AdminSetHead(character, headID)
	end
})

ix.command.Add("OutfitList", {
	description = "List the registered rigs, heads and clothing.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.outfit.Summary()
	end
})

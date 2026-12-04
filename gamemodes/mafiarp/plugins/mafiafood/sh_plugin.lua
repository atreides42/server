--[[
	MafiaRP Food: suppliers who sell raw ingredients, stoves to cook on, and a cooking skill that
	grows with practice. Properties are the mafiadoors plugin's: groups of doors a faction owns.

	The loop: your faction owns a property with a stove -> buy ingredients from a supplier NPC ->
	cook them at the property's stove -> sell or hand out the meals however you like. Prices,
	menus, opening hours and disputes are roleplay; none of that is scripted.

	  sh_recipes.lua     SHARED  which ingredients suppliers sell, recipes, skill levels (data only)
	  sv_stoves.lua      SERVER  stove placement (linked to a property), who may cook, saving
	  sv_supply.lua      SERVER  supplier NPCs selling ingredients
	  sv_cooking.lua     SERVER  stoves, cooking, quality, the cooking skill, being well fed
	  sv_hunger.lua      SERVER  hunger: empties over time, meals fill it, starving wears you down
	  sv_actions.lua     SERVER  the C menu line: your cooking
	  cl_food.lua        CLIENT  the supplier and stove windows; "well fed" and hunger HUD lines
	  entities/          ix_mafia_supplier (NPC), ix_mafia_stove
	  items/             ingredients (base_ingredients) and meals (base_meals)

	There are no keys or door locks in here (a separate lock system is planned).
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Food"
PLUGIN.author = "atreides42"
PLUGIN.description = "Ingredient suppliers, stoves, cooking and a cooking skill."

ix.food = ix.food or {}
ix.food.hungry = 25 -- hunger (sv_hunger.lua) at or below this shows "Hungry" on the HUD

local category = "MafiaRP Food"

local function Config(key, default, description, min, max)
	ix.config.Add(key, default, description, nil, {
		data = {min = min, max = max},
		category = category
	})
end

-- Stoves. Numbers are first guesses: tune them in play.
Config("mafiaPropertyLinkRange", 1500, "How far a stove can be from a property's nearest door to be linked to it.", 100, 10000)

-- Suppliers.
Config("mafiaSupplierOwnersOnly", true, "Only members of a faction that owns a property can buy from suppliers.")
Config("mafiaSupplierPricePercent", 100, "Percent of each ingredient's listed price suppliers charge.", 1, 1000)

-- Cooking.
Config("mafiaCookBurnChance", 25, "Percent chance a Novice burns a dish. Each skill level takes mafiaCookBurnPerLevel off.", 0, 100)
Config("mafiaCookBurnPerLevel", 5, "Percent less chance of burning a dish per skill level.", 0, 100)
Config("mafiaCookExtraPerLevel", 8, "Percent chance per skill level of an extra portion.", 0, 100)
Config("mafiaCookXPPercent", 100, "Percent of each recipe's listed experience that cooking it gives.", 0, 1000)
Config("mafiaFedMinutes", 10, "Minutes a meal keeps you well fed.", 0, 120)
Config("mafiaFedRegen", 1, "Health a well fed character gets back every 10 seconds.", 0, 20)

-- Hunger (sv_hunger.lua).
Config("mafiaHungerMinutes", 120, "Minutes of play for a full stomach to empty. 0 turns hunger off.", 0, 1440)
Config("mafiaStarveDamage", 2, "Health a starving character loses every minute.", 0, 20)
Config("mafiaStarveFloor", 30, "Starving never takes health below this.", 1, 100)

ix.util.Include("sh_recipes.lua")

if (SERVER) then
	util.AddNetworkString("ixMafiaSupplierOpen")  -- server -> client: a supplier's price list
	util.AddNetworkString("ixMafiaSupplierBuy")   -- client -> server: ingredient + quantity
	util.AddNetworkString("ixMafiaStoveOpen")     -- server -> client: recipes and the cook's skill
	util.AddNetworkString("ixMafiaStoveAction")   -- client -> server: cook

	ix.log.AddType("mafiaFood", function(client, text)
		return string.format("%s %s", IsValid(client) and client:Name() or "The server", text)
	end)
end

ix.util.Include("sv_stoves.lua")
ix.util.Include("sv_supply.lua")
ix.util.Include("sv_cooking.lua")
ix.util.Include("sv_hunger.lua")
ix.util.Include("sv_actions.lua")
ix.util.Include("cl_food.lua")

-- Admin setup. Look at a spot (or the thing) and run them.
ix.command.Add("StoveCreate", {
	description = "Put a stove where you're looking, linked to the property with the nearest door.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.food.CreateStove(client)
	end
})

ix.command.Add("SupplierCreate", {
	description = "Put an ingredient supplier where you're looking.",
	adminOnly = true,
	arguments = ix.type.text,
	OnRun = function(self, client, name)
		return ix.food.CreateSupplier(client, name)
	end
})

ix.command.Add("FoodRemove", {
	description = "Remove the stove or supplier you're looking at.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.food.RemoveThing(client)
	end
})

ix.command.Add("CookSetXP", {
	description = "Set a character's cooking experience.",
	adminOnly = true,
	arguments = {ix.type.character, ix.type.number},
	OnRun = function(self, client, character, xp)
		return ix.food.SetXP(character, xp, client)
	end
})

-- Everyone.

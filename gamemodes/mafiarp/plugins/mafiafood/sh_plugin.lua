--[[
	MafiaRP Food: properties people own, suppliers who sell them raw ingredients, stoves to cook
	on, and a cooking skill that grows with practice.

	The loop: buy a property at its deed sign -> buy ingredients from a supplier NPC -> cook them
	at the property's stove -> sell or hand out the meals however you like. Prices, menus, opening
	hours and disputes are roleplay; none of that is scripted.

	  sh_recipes.lua     SHARED  which ingredients suppliers sell, recipes, skill levels (data only)
	  sv_properties.lua  SERVER  properties: buying, selling, saving
	  sv_supply.lua      SERVER  supplier NPCs selling ingredients
	  sv_cooking.lua     SERVER  stoves, cooking, quality, the cooking skill, being well fed
	  cl_food.lua        CLIENT  the deed, supplier and stove windows; "well fed" HUD line
	  entities/          ix_mafia_deed (for-sale sign), ix_mafia_supplier (NPC), ix_mafia_stove
	  items/             ingredients (base_ingredients) and meals (base_meals)

	There are no keys or door locks in here (a separate lock system is planned).
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Food"
PLUGIN.author = "atreides42"
PLUGIN.description = "Properties, ingredient suppliers, cooking and a cooking skill."

ix.food = ix.food or {}

local category = "MafiaRP Food"

local function Config(key, default, description, min, max)
	ix.config.Add(key, default, description, nil, {
		data = {min = min, max = max},
		category = category
	})
end

-- Properties. Numbers are first guesses: tune them in play.
Config("mafiaPropertyLimit", 1, "Properties one character can own at once.", 1, 10)
Config("mafiaPropertySellPercent", 60, "Percent of the price an owner gets back selling a property.", 0, 100)
Config("mafiaPropertyInactiveDays", 14, "Days an owner can go without playing that character before the city takes the property back. 0 never.", 0, 365)
Config("mafiaPropertyLinkRange", 1500, "How far a stove can be from a deed sign to be linked to it.", 100, 10000)

-- Suppliers.
Config("mafiaSupplierOwnersOnly", true, "Only property owners can buy from suppliers.")
Config("mafiaSupplierPricePercent", 100, "Percent of each ingredient's listed price suppliers charge.", 1, 1000)

-- Cooking.
Config("mafiaCookBurnChance", 25, "Percent chance a Novice burns a dish. Each skill level takes mafiaCookBurnPerLevel off.", 0, 100)
Config("mafiaCookBurnPerLevel", 5, "Percent less chance of burning a dish per skill level.", 0, 100)
Config("mafiaCookExtraPerLevel", 8, "Percent chance per skill level of an extra portion.", 0, 100)
Config("mafiaCookXPPercent", 100, "Percent of each recipe's listed experience that cooking it gives.", 0, 1000)
Config("mafiaFedMinutes", 10, "Minutes a meal keeps you well fed.", 0, 120)
Config("mafiaFedRegen", 1, "Health a well fed character gets back every 10 seconds.", 0, 20)

ix.util.Include("sh_recipes.lua")

if (SERVER) then
	util.AddNetworkString("ixMafiaDeedOpen")      -- server -> client: a property's window
	util.AddNetworkString("ixMafiaDeedAction")    -- client -> server: buy / sell
	util.AddNetworkString("ixMafiaSupplierOpen")  -- server -> client: a supplier's price list
	util.AddNetworkString("ixMafiaSupplierBuy")   -- client -> server: ingredient + quantity
	util.AddNetworkString("ixMafiaStoveOpen")     -- server -> client: recipes and the cook's skill
	util.AddNetworkString("ixMafiaStoveAction")   -- client -> server: cook

	ix.log.AddType("mafiaFood", function(client, text)
		return string.format("%s %s", IsValid(client) and client:Name() or "The server", text)
	end)
end

ix.util.Include("sv_properties.lua")
ix.util.Include("sv_supply.lua")
ix.util.Include("sv_cooking.lua")
ix.util.Include("cl_food.lua")

-- Admin setup. Look at a spot (or the thing) and run them.
ix.command.Add("PropertyCreate", {
	description = "Put a property's deed sign where you're looking. Then place its stoves.",
	adminOnly = true,
	arguments = {ix.type.number, ix.type.text},
	OnRun = function(self, client, price, name)
		return ix.food.CreateProperty(client, price, name)
	end
})

ix.command.Add("PropertySetOwner", {
	description = "Give the property whose deed you're looking at to a character, or \"none\".",
	adminOnly = true,
	arguments = ix.type.string,
	OnRun = function(self, client, name)
		return ix.food.AdminSetOwner(client, name)
	end
})

ix.command.Add("PropertyList", {
	description = "List every property, its owner and what's linked to it.",
	adminOnly = true,
	OnRun = function(self, client)
		return Schema.PrintLines(client, ix.food.ListProperties())
	end
})

ix.command.Add("StoveCreate", {
	description = "Put a stove where you're looking, linked to the nearest property.",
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
	description = "Remove the deed sign (and its whole property), stove or supplier you're looking at.",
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
ix.command.Add("Cooking", {
	description = "Your cooking skill and the recipes you know.",
	OnRun = function(self, client)
		return Schema.PrintLines(client, ix.food.SkillReport(client))
	end
})

ix.command.Add("Properties", {
	description = "The properties you own.",
	OnRun = function(self, client)
		return Schema.PrintLines(client, ix.food.MyProperties(client))
	end
})

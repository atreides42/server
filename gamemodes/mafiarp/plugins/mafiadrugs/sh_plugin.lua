--[[
	MafiaRP Drugs: the families buy from shady dealers, the street sells to the buyers.

	  1. A family member talks to a dealer NPC (E) and orders one drug in bulk. Dealers take
	     marked bills first and cash for the rest, and only deal with the families.
	  2. mafiaDrugDeliveryTime later a crate is dropped at a random delivery spot. The buyer is
	     told where and gets a marker. Anyone can open it (E) and take what fits, so it can be
	     hijacked; police with "raid" seize the lot. It vanishes once it's empty, or if nobody
	     comes for it within mafiaDrugCrateLifetime.
	  3. The family sells to players outside the family however they like (it's roleplay: hand
	     the bags over).
	  4. Those players sell to buyer NPCs: each buyer wants one drug and pays its street price.
	     Buyers won't deal with family members or police, so the families need the street.
	     Every sale risks an anonymous tip that puts the seller on the wanted list.

	Drugs are items (items/drugs/), contraband and loot: frisks, jail, stash raids and robbery all
	treat them like any other hot goods. Prices live on the items so each drug is one file.

	  sv_drugs.lua  SERVER  orders, deliveries, crates, buyers, saving
	  cl_drugs.lua  CLIENT  the dealer's window and the delivery marker
	  entities/     ix_mafia_dealer, ix_mafia_drugbuyer, ix_mafia_drugcrate
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Drugs"
PLUGIN.author = "atreides42"
PLUGIN.description = "Dealers, delayed deliveries and street buyers."

ix.drugs = ix.drugs or {}

local category = "MafiaRP Drugs"

local function Config(key, default, description, min, max)
	ix.config.Add(key, default, description, nil, {
		data = {min = min, max = max},
		category = category
	})
end

-- Numbers are first guesses.
Config("mafiaDrugDeliveryTime", 600, "Seconds between ordering from a dealer and the crate being dropped off.", 10, 7200)
Config("mafiaDrugOrderMax", 20, "Most units of a drug one order can be.", 1, 100)
Config("mafiaDrugOrderCooldown", 900, "Seconds after ordering before the same character can order again.", 0, 86400)
Config("mafiaDrugCrateLifetime", 1200, "Seconds a dropped crate waits before someone else takes it away.", 60, 7200)
Config("mafiaDrugDropTipChance", 25, "Percent chance the police get a tip when a crate is dropped off.", 0, 100)
Config("mafiaDrugSaleTipChance", 10, "Percent chance a sale to a buyer gets the seller put on the wanted list.", 0, 100)

ix.config.Add("mafiaDrugBuyersRefuseFamilies", true, "Buyers won't take drugs from family members, so the families have to sell through other players.", nil, {
	category = category
})

-- Every drug item, cheapest first. Drug items use the "drugs" base (items/base/sh_drugs.lua).
function ix.drugs.List()
	local list = {}

	for uniqueID, item in pairs(ix.item.list) do
		if (item.base == "base_drugs") then
			list[#list + 1] = item
		end
	end

	table.sort(list, function(a, b)
		if (a.dealerPrice != b.dealerPrice) then
			return a.dealerPrice < b.dealerPrice
		end

		return a.uniqueID < b.uniqueID
	end)

	return list
end

function ix.drugs.Get(uniqueID)
	local item = ix.item.list[uniqueID or ""]
	return (item and item.base == "base_drugs") and item or nil
end

-- Finds a drug by item ID or by part of its name or street name, for admin commands.
function ix.drugs.Find(text)
	text = string.lower(string.Trim(text or ""))

	if (text == "") then
		return
	end

	for _, item in ipairs(ix.drugs.List()) do
		if (item.uniqueID == text or string.lower(item.drugName):find(text, 1, true)
			or string.lower(item.name):find(text, 1, true)) then
			return item
		end
	end
end

if (SERVER) then
	util.AddNetworkString("ixMafiaDealerOpen")  -- server -> client: the dealer's window
	util.AddNetworkString("ixMafiaDealerOrder") -- client -> server: drug ID and amount

	ix.log.AddType("mafiaDrugs", function(client, text)
		return string.format("%s %s", IsValid(client) and client:Name() or "The server", text)
	end)
end

ix.util.Include("sv_drugs.lua")
ix.util.Include("cl_drugs.lua")

ix.command.Add("DealerCreate", {
	description = "Put a drug dealer where you're looking.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.drugs.CreateNPC(client, "ix_mafia_dealer")
	end
})

ix.command.Add("DrugBuyerCreate", {
	description = "Put a buyer for one drug where you're looking.",
	adminOnly = true,
	arguments = ix.type.text,
	OnRun = function(self, client, drug)
		return ix.drugs.CreateNPC(client, "ix_mafia_drugbuyer", drug)
	end
})

ix.command.Add("DrugNPCRemove", {
	description = "Remove the dealer or buyer you're looking at.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.drugs.RemoveNPC(client)
	end
})

ix.command.Add("DrugDropAdd", {
	description = "Mark where you're standing as a spot where drug crates get dropped off.",
	adminOnly = true,
	arguments = ix.type.text,
	OnRun = function(self, client, name)
		return ix.drugs.AddDrop(client, name)
	end
})

ix.command.Add("DrugDropClear", {
	description = "Remove every drug drop-off spot on this map.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.drugs.ClearDrops()
	end
})

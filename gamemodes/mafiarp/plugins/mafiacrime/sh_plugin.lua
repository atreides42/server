--[[
	MafiaRP Crime: dirty money, safe and vault heists, business fronts that launder money, lockpicks.

	The loop: crack a safe (Safecracking Tools) -> get Marked Bills (contraband, police can seize
	them) -> wash them at a family-owned business front for clean cash, minus the house's cut.
	Washing raises the front's "heat"; police who look into a hot front shut it down.

	  sv_money.lua    SERVER  giving out marked bills
	  sv_places.lua   SERVER  saving and loading safes and fronts (admins place them with commands)
	  sv_safes.lua    SERVER  cracking, payouts, restock timers, alarms for the police
	  sv_fronts.lua   SERVER  buying, income, laundering, heat and police seizure
	  sv_lockpick.lua SERVER  picking door locks and cuffs
	  cl_crime.lua    CLIENT  the front's window, alarm markers and HUD lines for police
	  entities/       ix_mafia_safe (safes and vaults), ix_mafia_front (the cash register)
	Items: schema/items/sh_dirtymoney.lua, sh_lockpick.lua, sh_safetools.lua.
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Crime"
PLUGIN.author = "atreides42"
PLUGIN.description = "Dirty money, safe heists, business fronts and laundering, lockpicks."

ix.crime = ix.crime or {}

local category = "MafiaRP Crime"

local function Config(key, default, description, min, max)
	ix.config.Add(key, default, description, nil, {
		data = {min = min, max = max},
		category = category
	})
end

-- Safes (small, in shops) and vaults (banks). Numbers are first guesses: tune them in play.
Config("mafiaSafeCrackTime", 45, "Seconds to crack a shop safe.", 5, 600)
Config("mafiaSafeMinPolice", 1, "Police that must be online before a shop safe can be cracked.", 0, 20)
Config("mafiaSafePayoutMin", 400, "Least a shop safe pays out, in marked bills.", 0, 100000)
Config("mafiaSafePayoutMax", 900, "Most a shop safe pays out, in marked bills.", 0, 100000)
Config("mafiaSafeRestock", 1800, "Seconds before a cracked shop safe has money in it again.", 60, 86400)
Config("mafiaVaultCrackTime", 120, "Seconds to crack a bank vault.", 5, 1800)
Config("mafiaVaultMinPolice", 3, "Police that must be online before a vault can be cracked.", 0, 20)
Config("mafiaVaultPayoutMin", 3000, "Least a vault pays out, in marked bills.", 0, 1000000)
Config("mafiaVaultPayoutMax", 6000, "Most a vault pays out, in marked bills.", 0, 1000000)
Config("mafiaVaultRestock", 3600, "Seconds before a cracked vault has money in it again.", 60, 86400)
Config("mafiaAlarmDuration", 180, "Seconds the police keep an alarm marker on their screen.", 10, 900)

-- Business fronts.
Config("mafiaFrontIncome", 100, "Legitimate income a front pays every cycle, split between its family's online members.", 0, 100000)
Config("mafiaFrontIncomeInterval", 600, "Seconds between front income payments (applies after a map change).", 60, 7200)
Config("mafiaLaunderOwnRate", 85, "Percent of marked bills a family gets back washing them at its own front.", 1, 100)
Config("mafiaLaunderRate", 65, "Percent of marked bills anyone else gets back. The rest goes to the owning family.", 1, 100)
Config("mafiaLaunderCapacity", 5000, "Most a single front can wash per hour.", 100, 1000000)
Config("mafiaFrontHeatPer1000", 10, "Heat a front gains per 1000 washed.", 0, 100)
Config("mafiaFrontHeatDecay", 10, "Heat a front loses every 10 minutes.", 0, 100)
Config("mafiaFrontSeizeHeat", 60, "Heat at which a police investigation shuts the front down.", 1, 1000)
Config("mafiaFrontSeizeReward", 300, "Paid by the city to the officer who shuts down a front.", 0, 100000)
Config("mafiaFrontSellPercent", 50, "Percent of the price a family gets back selling a front.", 0, 100)

-- Lockpicks.
Config("mafiaLockpickTime", 10, "Seconds to pick a lock.", 1, 120)
Config("mafiaLockpickChance", 60, "Percent chance a lockpick attempt works.", 1, 100)
Config("mafiaLockpickBreak", 35, "Percent chance the pick snaps on a failed attempt.", 0, 100)
Config("mafiaBreakoutTime", 25, "Seconds of picking a cell lock to break a prisoner out. Police are alerted when it starts.", 1, 300)

ix.lang.AddTable("english", {
	mafiaNeedSafeTools = "You need safecracking tools."
})

if (SERVER) then
	util.AddNetworkString("ixMafiaAlarm")      -- server -> police: alarm at a place
	util.AddNetworkString("ixMafiaFrontOpen")  -- server -> client: a front's window
	util.AddNetworkString("ixMafiaFrontAction") -- client -> server: buy / sell / launder / investigate

	ix.log.AddType("mafiaCrime", function(client, text)
		return string.format("%s %s", IsValid(client) and client:Name() or "The server", text)
	end)
end

ix.util.Include("sv_money.lua")
ix.util.Include("sv_places.lua")
ix.util.Include("sv_safes.lua")
ix.util.Include("sv_fronts.lua")
ix.util.Include("sv_lockpick.lua")
ix.util.Include("cl_crime.lua")

-- Admin commands. Look at a spot (or the thing to remove) and run them.
ix.command.Add("SafeCreate", {
	description = "Put a crackable safe (\"safe\") or bank vault (\"vault\") where you're looking.",
	adminOnly = true,
	arguments = {ix.type.string, bit.bor(ix.type.text, ix.type.optional)},
	OnRun = function(self, client, kind, name)
		return ix.crime.CreateSafe(client, kind:lower(), name)
	end
})

ix.command.Add("FrontCreate", {
	description = "Put a business front (cash register) where you're looking.",
	adminOnly = true,
	arguments = {ix.type.number, ix.type.text},
	OnRun = function(self, client, price, name)
		return ix.crime.CreateFront(client, price, name)
	end
})

ix.command.Add("CrimeRemove", {
	description = "Remove the safe, vault or front you're looking at.",
	adminOnly = true,
	OnRun = function(self, client)
		return ix.crime.RemovePlace(client)
	end
})

ix.command.Add("FrontSetOwner", {
	description = "Give the front you're looking at to a family, or \"none\".",
	adminOnly = true,
	arguments = ix.type.string,
	OnRun = function(self, client, familyName)
		return ix.crime.AdminSetFrontOwner(client, familyName)
	end
})

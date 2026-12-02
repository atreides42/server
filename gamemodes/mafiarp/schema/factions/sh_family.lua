--[[
	PLACEHOLDER FAMILY, and the template for making more.

	Families are whitelisted factions. Nobody starts in one, and there are no invites or ranks:
	an admin whitelists a player (/PlyWhitelist <player> <faction>), and that player can then
	make a character in the family from the character menu. /PlyTransfer moves an existing
	character in or out.

	What being a family gets you (all of it keys off FACTION.isFamily):
	  - a shared family fund every member can deposit to and withdraw from (Family tab)
	  - turf, rackets, fronts, stashes and dice tables pay into that fund
	  - buying from the drug dealers (and buyers won't deal with you, so you sell on the street)
	  - family-only phone calls and the family menu

	To add a family:
	  1. Copy this file in schema/factions/, e.g. sh_moretti.lua. The file name (minus "sh_")
	     becomes the faction's ID and is saved on every character, so pick it once and keep it.
	  2. Change the name, description and color below.
	  3. Change the FACTION_... global at the bottom to match, or delete that line if no code
	     needs to look the faction up.
	  4. Restart the server, then whitelist people with /PlyWhitelist.
	Delete or rename this placeholder once you have real families, but /PlyTransfer anyone
	in it to another faction first: Helix can't load a character whose faction file is gone.
]]

FACTION.name = "The Family" -- placeholder name, shown on the scoreboard and in menus
FACTION.description = "A crime family. Replace this with your family's story."
FACTION.color = Color(150, 60, 55) -- name color on the scoreboard and in chat

FACTION.isDefault = false -- false = whitelist only. Leave this as false for every family.
FACTION.isFamily = true -- turns on the family fund, turf, rackets and the rest

-- Money the family fund starts with the first time the server sees this family.
FACTION.startingTreasury = 2500

-- Paycheck every payroll cycle, paid by the city like a civilian's. 0 = no paycheck;
-- the family then lives off the fund and what its members earn on the street.
FACTION.basePay = 25

-- Optional: player models for this family's characters. Leave it out to use Helix's defaults.
-- FACTION.models = {
-- 	"models/player/group01/male_01.mdl",
-- }

FACTION_FAMILY = FACTION.index

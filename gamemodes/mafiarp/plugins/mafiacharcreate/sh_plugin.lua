--[[
	MafiaRP Character Creation
	Drop this folder into gamemodes/<your schema>/plugins/

	File layout (server-heavy by design):
	  sv_options.lua    SERVER  dropdown choices (never sent to players' game files)
	  sv_validation.lua SERVER  all checks on names, ages, dropdowns and stat points, plus saving
	  sh_vars.lua       SHARED  registers the character vars (Helix needs these on both sides)
	  derma/cl_charmenu.lua CLIENT  the custom character menu (replaces Helix's)
	  cl_menu.lua       CLIENT  quick blank-field checks the menu runs before sending
	  sh_plugin.lua     SHARED  config + the few hooks that must run on both sides (see below)

	Requires Helix's bundled "stamina" and "strength" plugins for the Endurance and Strength effects.
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Character Creation"
PLUGIN.author = "atreides42"
PLUGIN.description = "Character slots, background dropdowns and stat sliders for MafiaRP."

ix.mafiaChar = ix.mafiaChar or {}

-- Config (editable in-game from the Helix config menu, category "MafiaRP Characters").
-- Helix networks these values so the menu can show the right slider ranges.
local category = "MafiaRP Characters"

ix.config.Add("mafiaCharacterSlots", 3, "How many characters each player can have.", nil, {
	data = {min = 1, max = 10},
	category = category
})

ix.config.Add("mafiaStatPoints", 20, "Total points a new character can spend across the stat sliders.", nil, {
	data = {min = 0, max = 100},
	category = category
})

ix.config.Add("mafiaStatSliderMax", 10, "The highest any single stat slider can go at creation.", nil, {
	data = {min = 1, max = 100},
	category = category
})

ix.config.Add("mafiaSpeedPerPoint", 1.5, "Percent added to walk and run speed per point of Speed.", nil, {
	data = {min = 0, max = 10, decimals = 1},
	category = category
})

ix.config.Add("mafiaStaminaRegenPerPoint", 4, "Percent faster stamina regeneration per point of Stamina.", nil, {
	data = {min = 0, max = 20, decimals = 1},
	category = category
})

ix.config.Add("mafiaAgeMin", 18, "Youngest age a new character can be.", nil, {
	data = {min = 1, max = 100},
	category = category
})

ix.config.Add("mafiaAgeMax", 75, "Oldest age a new character can be.", nil, {
	data = {min = 1, max = 120},
	category = category
})

ix.config.Add("mafiaRequireFullName", true, "Require a first and last name (two words) when creating a character.", nil, {
	category = category
})

ix.util.Include("sh_vars.lua")
ix.util.Include("sv_options.lua")
ix.util.Include("sv_validation.lua")
ix.util.Include("cl_menu.lua")

--[[
	Shared hooks. These are kept on both sides on purpose:
	  * Slots and point pool: the server enforces them; the client only uses them to show the
	    right number of slots and size the sliders.
	  * Speed and Stamina: GMod predicts movement and Helix predicts the stamina bar on the client.
	    If only the server applied them, faster characters would rubber-band and the stamina bar
	    would jump around. The server's result is still the one that counts.
]]

function PLUGIN:GetMaxPlayerCharacter(client)
	return ix.config.Get("mafiaCharacterSlots", 3)
end

function PLUGIN:GetDefaultAttributePoints(client)
	return ix.config.Get("mafiaStatPoints", 20)
end

-- Speed: scales walk and run speed.
function PLUGIN:SetupMove(client, mv, cmd)
	local character = client:GetCharacter()

	-- Restrained and downed players move at the law and wounds plugins' pace, not their Speed stat.
	if (!character or client:GetMoveType() == MOVETYPE_NOCLIP or client:GetNetVar("mafiaRestraint") or client:GetNetVar("mafiaDowned")) then
		return
	end

	local points = math.min(character:GetAttribute("spd", 0), ix.config.Get("maxAttributes", 100))

	if (points <= 0) then
		return
	end

	local multiplier = 1 + points * ix.config.Get("mafiaSpeedPerPoint", 1.5) / 100

	mv:SetMaxClientSpeed(mv:GetMaxClientSpeed() * multiplier)
	mv:SetMaxSpeed(mv:GetMaxSpeed() * multiplier)
end

-- Stamina: faster regeneration (hook from Helix's stamina plugin).
function PLUGIN:AdjustStaminaOffset(client, offset)
	if (offset <= 0) then
		return
	end

	local character = client:GetCharacter()
	local points = character and math.min(character:GetAttribute("stm", 0), ix.config.Get("maxAttributes", 100)) or 0

	if (points > 0) then
		return offset * (1 + points * ix.config.Get("mafiaStaminaRegenPerPoint", 4) / 100)
	end
end

--[[
	MafiaRP Wounds: a lethal hit puts you down instead of killing you outright.
	While downed you're on the ground bleeding out for mafiaBleedTime seconds: you can't use
	weapons or items and can only crawl. Anyone with a bandage can revive you (C menu; the
	bandage is used up), police can cuff you, and any more damage finishes you. Nobody can go through
	a downed player's pockets unless they tie them up first (see mafiastreet). If you bleed out, the death counts for whoever put you down (so
	contracts still pay). Giving up (C menu) ends it early.

	  sv_wounds.lua  SERVER  damage, bleeding out, reviving
	  sv_actions.lua SERVER  the C menu lines: revive someone, give up
	  cl_wounds.lua  CLIENT  the screen effect and HUD line
	Movement while downed is shared below so the client predicts it.
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Wounds"
PLUGIN.author = "atreides42"
PLUGIN.description = "Downed state: bleed out, get revived, or get finished off."

ix.wounds = ix.wounds or {}

local category = "MafiaRP Wounds"

ix.config.Add("mafiaDowned", true, "A lethal hit downs players instead of killing them.", nil, {
	category = category
})

ix.config.Add("mafiaBleedTime", 60, "Seconds a downed player has before they bleed out.", nil, {
	data = {min = 5, max = 600},
	category = category
})

ix.config.Add("mafiaReviveTime", 6, "Seconds it takes to get someone back on their feet.", nil, {
	data = {min = 1, max = 60},
	category = category
})

ix.config.Add("mafiaReviveHealth", 25, "Health someone has after being revived.", nil, {
	data = {min = 1, max = 100},
	category = category
})

function ix.wounds.IsDowned(client)
	return client:GetNetVar("mafiaDowned") != nil
end

ix.util.Include("sv_wounds.lua")
ix.util.Include("sv_actions.lua")
ix.util.Include("cl_wounds.lua")

-- Downed: forced crouch, a slow crawl, no jumping or sprinting.
local CRAWL_SPEED = 40

function PLUGIN:SetupMove(client, mv, cmd)
	if (!client:GetNetVar("mafiaDowned")) then
		return
	end

	local buttons = bit.band(mv:GetButtons(), bit.bnot(bit.bor(IN_JUMP, IN_SPEED)))
	mv:SetButtons(bit.bor(buttons, IN_DUCK))
	mv:SetMaxClientSpeed(math.min(mv:GetMaxClientSpeed(), CRAWL_SPEED))
	mv:SetMaxSpeed(math.min(mv:GetMaxSpeed(), CRAWL_SPEED))
end

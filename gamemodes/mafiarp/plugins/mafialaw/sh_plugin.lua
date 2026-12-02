--[[
	MafiaRP Law: frisking, handcuffs and rope, escorting, jail with bail, and the wanted list.

	  sv_law.lua      SERVER  shared server helpers: who you're looking at, timed actions, restraint state
	  sv_frisk.lua    SERVER  frisk and confiscate contraband
	  sv_restrain.lua SERVER  cuffs (police), rope (anyone), untying, escorting
	  sv_jail.lua     SERVER  jail cells, sentences, bail, keeping prisoners inside
	  sv_wanted.lua   SERVER  the wanted list, sent to police only
	  sv_hooks.lua    SERVER  every Helix hook this plugin uses
	  sv_actions.lua  SERVER  the C menu lines: frisk, cuff, jail, bail, deals, the wanted list...
	  sh_commands.lua SHARED  admin commands for placing cells and the bail desk
	  cl_law.lua      CLIENT  HUD lines: restrained, time left in jail, wanted list for police

	Restrained players use Helix's own "restricted" state, so Helix already stops them using
	weapons, items and entities. Movement limits are shared below so the client can predict them.
]]

local PLUGIN = PLUGIN

PLUGIN.name = "MafiaRP Law"
PLUGIN.author = "atreides42"
PLUGIN.description = "Frisking, handcuffs, rope, jail with bail, and the wanted list."

ix.law = ix.law or {}

local category = "MafiaRP Law"

ix.config.Add("mafiaSeizureReward", 25, "Percent of seized contraband's value the city pays the officer.", nil, {
	data = {min = 0, max = 100},
	category = category
})

ix.config.Add("mafiaCuffTime", 3, "Seconds an officer must hold someone to cuff them.", nil, {
	data = {min = 0, max = 15},
	category = category
})

ix.config.Add("mafiaTieTime", 5, "Seconds it takes to tie someone up with rope.", nil, {
	data = {min = 0, max = 30},
	category = category
})

ix.config.Add("mafiaRestrainMaxTime", 600, "Seconds before cuffs or rope come off on their own (stops people being left tied up forever).", nil, {
	data = {min = 60, max = 3600},
	category = category
})

ix.config.Add("mafiaJailMaxMinutes", 15, "Longest sentence an officer can give, in minutes.", nil, {
	data = {min = 1, max = 120},
	category = category
})

ix.config.Add("mafiaJailRadius", 600, "How far a prisoner can get from the nearest cell before they're put back.", nil, {
	data = {min = 100, max = 4000},
	category = category
})

ix.config.Add("mafiaBailPerMinute", 100, "Bail cost per minute of sentence left.", nil, {
	data = {min = 0, max = 10000},
	category = category
})

ix.config.Add("mafiaArrestReward", 75, "Paid by the city to an officer who jails someone on the wanted list.", nil, {
	data = {min = 0, max = 10000},
	category = category
})

ix.config.Add("mafiaEvadeJailMinutes", 5, "Minutes in jail for disconnecting while in police cuffs.", nil, {
	data = {min = 0, max = 60},
	category = category
})

ix.config.Add("mafiaInformantPressure", 30, "Points added to shopkeepers' chance to talk for an hour after an informant names their family.", nil, {
	data = {min = 0, max = 100},
	category = category
})

ix.config.Add("mafiaInformantHeat", 25, "Heat added to each of a family's fronts when an informant names them.", nil, {
	data = {min = 0, max = 200},
	category = category
})

ix.config.Add("mafiaWantedMinutes", 30, "Minutes someone stays on the wanted list.", nil, {
	data = {min = 1, max = 240},
	category = category
})

ix.config.Add("mafiaShotsReported", true, "Police get an alarm when someone is shot dead by anyone but the police.", nil, {
	category = category
})

ix.config.Add("mafiaShotsReportDelay", 15, "Seconds before a shooting is reported to the police.", nil, {
	data = {min = 0, max = 300},
	category = category
})

ix.lang.AddTable("english", {
	mafiaNotPolice = "Only the police can do that.",
	mafiaLookAtPerson = "Look at the person, up close.",
	mafiaRestrained = "You can't do that while restrained."
})

if (SERVER) then
	util.AddNetworkString("ixMafiaWanted") -- server -> police: the wanted list

	ix.log.AddType("mafiaLaw", function(client, text)
		return string.format("%s %s", IsValid(client) and client:Name() or "The server", text)
	end)
end

-- Shared: "cuffs" or "rope" while restrained, nil otherwise.
function ix.law.GetRestraint(client)
	return client:GetNetVar("mafiaRestraint")
end

ix.util.Include("sh_radio.lua")
ix.util.Include("sv_law.lua")
ix.util.Include("sv_informants.lua")
ix.util.Include("sv_frisk.lua")
ix.util.Include("sv_restrain.lua")
ix.util.Include("sv_jail.lua")
ix.util.Include("sv_wanted.lua")
ix.util.Include("sv_hooks.lua")
ix.util.Include("sv_actions.lua")
ix.util.Include("sh_commands.lua")
ix.util.Include("cl_law.lua")

--[[
	Movement, shared for prediction. Restrained players can't sprint or jump and shuffle at
	most at walking pace. While escorted they're pulled toward the officer.
]]
local ESCORT_GAP = 56
local ESCORT_SPEED = 300

function PLUGIN:SetupMove(client, mv, cmd)
	if (!client:GetNetVar("mafiaRestraint")) then
		return
	end

	mv:SetButtons(bit.band(mv:GetButtons(), bit.bnot(bit.bor(IN_JUMP, IN_SPEED))))

	local speed = client:GetWalkSpeed() * 0.8
	mv:SetMaxClientSpeed(math.min(mv:GetMaxClientSpeed(), speed))
	mv:SetMaxSpeed(math.min(mv:GetMaxSpeed(), speed))

	local escort = client:GetNetVar("mafiaEscort")

	if (IsValid(escort)) then
		local offset = escort:GetPos() - mv:GetOrigin()
		offset.z = 0

		local distance = offset:Length()

		if (distance > ESCORT_GAP) then
			offset:Normalize()

			local velocity = offset * math.min((distance - ESCORT_GAP) * 6, ESCORT_SPEED)
			velocity.z = mv:GetVelocity().z

			mv:SetVelocity(velocity)
			mv:SetMaxClientSpeed(ESCORT_SPEED)
			mv:SetMaxSpeed(ESCORT_SPEED)
		end
	end
end

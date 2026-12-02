--[[
	SERVER ONLY. Every Helix hook the law plugin uses, in one place (they all share one PLUGIN
	table, so defining the same hook in two files would silently drop one).
]]

local PLUGIN = PLUGIN

function PLUGIN:LoadData()
	ix.law.LoadJail()
end

local QUIET_WEAPONS = {ix_hands = true, weapon_crowbar = true, weapon_stunstick = true, weapon_fists = true}

-- Dying frees you from cuffs or rope (the weapons the restraint stored are already gone).
-- A shooting that wasn't the police gets reported to them a little later.
function PLUGIN:PlayerDeath(client, inflictor, attacker)
	if (client:GetNetVar("mafiaRestraint")) then
		client.ixRestrictWeps = nil
		ix.law.Release(client)
	end

	if (IsValid(client.ixMafiaEscorting)) then
		ix.law.StopEscort(client.ixMafiaEscorting)
	end

	if (!ix.config.Get("mafiaShotsReported", true) or !IsValid(attacker) or !attacker:IsPlayer() or attacker == client
		or ix.law.IsOfficer(attacker) or !ix.crime or !ix.crime.RaiseAlarm) then
		return
	end

	local weapon = attacker:GetActiveWeapon()

	if (IsValid(weapon) and QUIET_WEAPONS[weapon:GetClass()]) then
		return
	end

	local position = client:GetPos()

	timer.Simple(ix.config.Get("mafiaShotsReportDelay", 15), function()
		ix.crime.RaiseAlarm("Shots fired", position)
	end)
end

-- Respawning in jail: take the new loadout away again and go back to a cell.
function PLUGIN:PostPlayerLoadout(client)
	if (!ix.law.IsJailed(client)) then
		return
	end

	timer.Simple(0, function()
		if (IsValid(client) and ix.law.IsJailed(client)) then
			ix.law.Reapply(client)
			ix.law.SendToCell(client)
		end
	end)
end

function PLUGIN:CanPlayerUseCharacter(client, character)
	if (client:GetNetVar("mafiaRestraint")) then
		return false, "You can't switch characters while restrained."
	end
end

-- Switching away: bank the old character's remaining sentence and clear the state.
function PLUGIN:PrePlayerLoadedCharacter(client, character, oldCharacter)
	if (oldCharacter and ix.law.IsJailed(client)) then
		oldCharacter:SetData("mafiaJail", math.ceil(ix.law.GetJailRemaining(client)), true)
		oldCharacter:Save()
	end

	client:SetLocalVar("mafiaJailEnd", nil)
	client:SetLocalVar("mafiaJailReason", nil)
	client:SetNetVar("mafiaRestraint", nil)
	client.ixRestrictWeps = nil

	if (client:IsRestricted()) then
		client:SetNetVar("restricted", nil)
	end
end

function PLUGIN:PlayerLoadedCharacter(client, character)
	local remaining = tonumber(character:GetData("mafiaJail", 0)) or 0

	if (remaining > 0) then
		if (#ix.law.jail.spots > 0) then
			ix.law.Jail(client, remaining, "Serving the rest of your sentence")
			client:Notify("You still have " .. Schema.Count(math.ceil(remaining / 60), "minute") .. " to serve.")
		else
			character:SetData("mafiaJail", nil, true)
		end
	end

	if (ix.org.IsPolice(character:GetFaction())) then
		ix.law.SendWanted({client})
	end
end

-- Keep the saved sentence current whenever Helix saves the character.
function PLUGIN:CharacterPreSave(character)
	local client = character:GetPlayer()

	if (IsValid(client) and client:GetCharacter() == character and ix.law.IsJailed(client)) then
		character:SetData("mafiaJail", math.ceil(ix.law.GetJailRemaining(client)), true)
	end
end

-- Logging off in police cuffs doesn't get you out of it.
function PLUGIN:OnCharacterDisconnect(client, character)
	if (ix.law.GetRestraint(client) == "cuffs") then
		local minutes = ix.config.Get("mafiaEvadeJailMinutes", 5)

		if (minutes > 0) then
			character:SetData("mafiaJail", math.max(tonumber(character:GetData("mafiaJail", 0)) or 0, minutes * 60), true)
			ix.log.Add(client, "mafiaLaw", "disconnected in cuffs and will serve " .. Schema.Count(minutes, "minute") .. ".")
		end
	end

	if (IsValid(client.ixMafiaEscorting)) then
		ix.law.StopEscort(client.ixMafiaEscorting)
	end
end

-- Belt and braces on top of Helix's own restricted checks.
function PLUGIN:CanPlayerInteractItem(client, action, item)
	if (client:GetNetVar("mafiaRestraint") or ix.law.IsJailed(client)) then
		return false
	end
end

-- No city pay or family pay while locked up.
function PLUGIN:CanPlayerEarnSalary(client)
	if (ix.law.IsJailed(client)) then
		return false
	end
end

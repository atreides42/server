--[[
	SERVER ONLY. Restraints.
	  Cuffs: police only (/Cuff). Only police take them off (/Uncuff), or a lockpick.
	  Rope:  anyone with a Rope item. Anyone else can untie (/Untie).
	Restrained players can be escorted (/Escort). Restraints come off on death, on switching
	character, and after mafiaRestrainMaxTime. Disconnecting in police cuffs earns jail time.
]]

local ESCORT_BREAK = 260 * 260

function ix.law.Restrain(target, kind)
	target:SetNetVar("mafiaRestraint", kind)
	target.ixMafiaRestrainedAt = CurTime()
	ix.law.UpdateRestriction(target)
end

function ix.law.StopEscort(target)
	local officer = target:GetNetVar("mafiaEscort")

	if (IsValid(officer)) then
		officer.ixMafiaEscorting = nil
	end

	target:SetNetVar("mafiaEscort", nil)
end

function ix.law.Release(target)
	if (!target:GetNetVar("mafiaRestraint")) then
		return
	end

	ix.law.StopEscort(target)
	target:SetNetVar("mafiaRestraint", nil)
	target.ixMafiaRestrainedAt = nil
	ix.law.UpdateRestriction(target)
end

-- Police: /Cuff on the person you're looking at.
function ix.law.TryCuff(client)
	local err = ix.law.CheckOfficer(client, "arrest")

	if (err) then
		return err
	end

	local target, reason = ix.law.GetLookTarget(client)

	if (!target) then
		return reason
	end

	if (ix.law.GetRestraint(target) == "cuffs") then
		return target:Name() .. " is already in cuffs."
	end

	ix.law.TimedAction(client, target, ix.config.Get("mafiaCuffTime", 3), "Cuffing...", "You're being cuffed...", function()
		-- Swapping rope for cuffs: whoever was leading them by the rope lets go.
		ix.law.StopEscort(target)
		ix.law.Restrain(target, "cuffs")
		target:Notify("You've been handcuffed.")
		client:Notify("You cuffed " .. target:Name() .. ".")
		ix.log.Add(client, "mafiaLaw", "cuffed " .. target:Name() .. ".")
	end)
end

function ix.law.TryUncuff(client)
	local err = ix.law.CheckOfficer(client)

	if (err) then
		return err
	end

	local target, reason = ix.law.GetLookTarget(client)

	if (!target) then
		return reason
	end

	if (!ix.law.GetRestraint(target)) then
		return target:Name() .. " isn't restrained."
	end

	ix.law.Release(target)
	target:Notify("You've been released.")
	ix.log.Add(client, "mafiaLaw", "released " .. target:Name() .. ".")

	return "You released " .. target:Name() .. "."
end

-- Rope item. Returns true when the action started (the item is removed only if it finishes).
function ix.law.TryTie(client, onDone)
	if (client:IsRestricted()) then
		return false, "@mafiaRestrained"
	end

	local target, reason = ix.law.GetLookTarget(client)

	if (!target) then
		return false, reason
	end

	if (ix.law.GetRestraint(target)) then
		return false, target:Name() .. " is already restrained."
	end

	ix.law.TimedAction(client, target, ix.config.Get("mafiaTieTime", 5), "Tying up...", "You're being tied up...", function()
		if (ix.law.GetRestraint(target)) then
			return
		end

		-- onDone uses up the rope; false means it's gone (dropped or handed over meanwhile).
		if (onDone and onDone() == false) then
			return
		end

		ix.law.Restrain(target, "rope")
		target:Notify("You've been tied up.")
		ix.log.Add(client, "mafiaLaw", "tied up " .. target:Name() .. ".")
	end)

	return true
end

-- Anyone can untie rope; cuffs need police (or a lockpick).
function ix.law.TryUntie(client)
	if (client:IsRestricted()) then
		return "@mafiaRestrained"
	end

	local target, reason = ix.law.GetLookTarget(client)

	if (!target) then
		return reason
	end

	local kind = ix.law.GetRestraint(target)

	if (!kind) then
		return target:Name() .. " isn't restrained."
	end

	if (kind == "cuffs") then
		return "Those are police cuffs. You'd need a key, or a lockpick."
	end

	ix.law.TimedAction(client, target, 3, "Untying...", nil, function()
		ix.law.Release(target)
		target:Notify("You've been untied.")
	end)
end

-- /Escort toggles leading a restrained person around. Police lead cuffed people; anyone
-- can lead someone tied with rope.
function ix.law.ToggleEscort(client)
	if (client:IsRestricted()) then
		return "@mafiaRestrained"
	end

	local current = client.ixMafiaEscorting

	if (IsValid(current) and current:GetNetVar("mafiaEscort") == client) then
		ix.law.StopEscort(current)
		return "You let go of " .. current:Name() .. "."
	end

	local target, reason = ix.law.GetLookTarget(client)

	if (!target) then
		return reason
	end

	local kind = ix.law.GetRestraint(target)

	if (!kind) then
		return target:Name() .. " isn't restrained."
	end

	if (kind == "cuffs" and !ix.law.IsOfficer(client)) then
		return "Only the police can lead someone in cuffs."
	end

	if (IsValid(target:GetNetVar("mafiaEscort"))) then
		return "Someone is already leading " .. target:Name() .. "."
	end

	target:SetNetVar("mafiaEscort", client)
	client.ixMafiaEscorting = target

	return "You take hold of " .. target:Name() .. ". /Escort again to let go."
end

-- Breaks escorts that stretch too far, and times out forgotten restraints.
timer.Create("ixMafiaRestraints", 0.5, 0, function()
	local maxTime = ix.config.Get("mafiaRestrainMaxTime", 600)
	local now = CurTime()

	for _, client in player.Iterator() do
		if (!client:GetNetVar("mafiaRestraint")) then
			continue
		end

		local officer = client:GetNetVar("mafiaEscort")

		if (officer != nil and (!IsValid(officer) or !officer:Alive() or officer:IsRestricted() or
			officer:GetPos():DistToSqr(client:GetPos()) > ESCORT_BREAK)) then
			ix.law.StopEscort(client)
		end

		if (now - (client.ixMafiaRestrainedAt or now) > maxTime) then
			ix.law.Release(client)
			client:Notify("You worked yourself free.")
		end
	end
end)

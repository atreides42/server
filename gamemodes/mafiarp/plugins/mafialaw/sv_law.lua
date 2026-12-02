--[[
	SERVER ONLY. Helpers the rest of the law plugin (and other MafiaRP plugins) use.
]]

local REACH = 96

-- The player `client` is looking at, if close enough. Returns player or nil, error message.
-- While a line from the interaction menu runs, the person that menu was opened on counts.
function ix.law.GetLookTarget(client, reach)
	reach = reach or REACH

	local chosen = client.ixInteractTarget

	if (IsValid(chosen) and chosen:IsPlayer()) then
		if (!chosen:GetCharacter() or !chosen:Alive() or
			client:GetPos():DistToSqr(chosen:GetPos()) > (reach + 48) * (reach + 48)) then
			return nil, "@mafiaLookAtPerson"
		end

		return chosen
	end

	local trace = util.TraceLine({
		start = client:GetShootPos(),
		endpos = client:GetShootPos() + client:GetAimVector() * reach,
		filter = client
	})

	local target = trace.Entity

	if (!IsValid(target) or !target:IsPlayer() or !target:GetCharacter() or !target:Alive()) then
		return nil, "@mafiaLookAtPerson"
	end

	return target
end

-- Returns an error string unless client is police with the given rank permission.
function ix.law.CheckOfficer(client, perm)
	local character = client:GetCharacter()

	if (!character or !ix.org.IsPolice(character:GetFaction())) then
		return "@mafiaNotPolice"
	end

	if (perm and !ix.org.HasPerm(character, perm)) then
		return "@mafiaNoPerm"
	end

	if (client:IsRestricted()) then
		return "@mafiaRestrained"
	end
end

function ix.law.IsOfficer(client)
	local character = client:GetCharacter()
	return character != nil and ix.org.IsPolice(character:GetFaction())
end

--[[
	A timed action on another player: both see a progress bar, and it's cancelled if the actor
	looks away or either of them moves too far. callback runs only if it finishes.
]]
function ix.law.TimedAction(client, target, seconds, actorText, targetText, callback)
	if (seconds <= 0) then
		callback()
		return
	end

	if (client.ixMafiaBusy) then
		return
	end

	client.ixMafiaBusy = true
	client:SetAction(actorText, seconds)

	if (targetText) then
		target:SetAction(targetText, seconds)
	end

	client:DoStaredAction(target, function()
		client.ixMafiaBusy = nil
		client:SetAction()

		if (IsValid(target)) then
			target:SetAction()
		end

		-- Whoever started it must still be up and free when it finishes.
		if (IsValid(target) and target:Alive() and client:Alive() and !client:IsRestricted()) then
			callback()
		end
	end, seconds, function()
		if (IsValid(client)) then
			client.ixMafiaBusy = nil
			client:SetAction()
		end

		if (IsValid(target)) then
			target:SetAction()
		end
	end, REACH)
end

--[[
	Restriction bookkeeping. Cuffs, rope and jail all use Helix's restricted state; this keeps
	it on exactly while at least one of them applies.
]]
function ix.law.ShouldRestrict(client)
	return client:GetNetVar("mafiaRestraint") != nil or ix.law.IsJailed(client) or client:GetNetVar("mafiaDowned") != nil
end

function ix.law.UpdateRestriction(client)
	local bWant = ix.law.ShouldRestrict(client)

	if (bWant and !client:IsRestricted()) then
		client:SetRestricted(true, true)
	elseif (!bWant and client:IsRestricted()) then
		client:SetRestricted(false)
	end
end

-- After a respawn the player has fresh weapons from their loadout: take them away again
-- without remembering the old (already gone) ones.
function ix.law.Reapply(client)
	client.ixRestrictWeps = nil
	client:SetNetVar("restricted", nil)

	if (ix.law.ShouldRestrict(client)) then
		client:SetRestricted(true, true)
	end
end

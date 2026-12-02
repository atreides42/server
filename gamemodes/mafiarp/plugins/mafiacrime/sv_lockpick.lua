--[[
	SERVER ONLY. Lockpicks: open a locked door, get the cuffs off someone else, or break a prisoner
	out of a cell (longer, and the police are alerted when it starts).
	It takes mafiaLockpickTime seconds of working at it, works mafiaLockpickChance percent of the
	time, and a failed attempt can snap the pick.
]]

local REACH = 96

local function Finish(client, itemID, onSuccess)
	local item = ix.item.instances[itemID]

	-- The pick has to still be on them (not dropped or handed over mid-attempt).
	if (!item or item:GetOwner() != client) then
		return
	end

	if (math.random(100) <= ix.config.Get("mafiaLockpickChance", 60)) then
		onSuccess()
		return
	end

	if (math.random(100) <= ix.config.Get("mafiaLockpickBreak", 35)) then
		item:Remove()
		client:Notify("The pick snapped.")
	else
		client:Notify("It won't give. Try again.")
	end
end

function ix.crime.TryLockpick(client, itemID)
	if (client:IsRestricted() or client.ixMafiaBusy) then
		return
	end

	local trace = util.TraceLine({
		start = client:GetShootPos(),
		endpos = client:GetShootPos() + client:GetAimVector() * REACH,
		filter = client
	})

	local entity = trace.Entity
	local seconds = ix.config.Get("mafiaLockpickTime", 10)

	-- Another family's stash (plugins/mafiastash).
	if (IsValid(entity) and entity:GetClass() == "ix_mafia_stash" and ix.stash) then
		local check = ix.stash.CanBreakIn(client, entity)

		if (check) then
			client:Notify(check)
			return
		end

		local seconds = ix.config.Get("mafiaStashPickTime", 20)

		ix.stash.WarnOwners(entity)
		client.ixMafiaBusy = true
		client:SetAction("Working the padlock...", seconds)

		client:DoStaredAction(entity, function()
			client.ixMafiaBusy = nil

			if (!client:Alive() or client:IsRestricted()) then
				return
			end

			Finish(client, itemID, function()
				ix.stash.BrokenInto(client, entity)
			end)
		end, seconds, function()
			if (IsValid(client)) then
				client.ixMafiaBusy = nil
				client:SetAction()
			end
		end, REACH)

		return
	end

	-- A prisoner in a cell: a jailbreak. Long, loud, and the police hear about it at once.
	if (IsValid(entity) and entity:IsPlayer() and ix.law and ix.law.IsJailed(entity)) then
		local character = client:GetCharacter()

		if (ix.org.IsPolice(character:GetFaction())) then
			client:Notify("You have keys for that.")
			return
		end

		local breakout = ix.config.Get("mafiaBreakoutTime", 25)
		ix.crime.RaiseAlarm("Jailbreak in progress", entity:GetPos())

		ix.law.TimedAction(client, entity, breakout, "Picking the cell lock...", "Someone's working on your cell door...", function()
			Finish(client, itemID, function()
				if (!ix.law.IsJailed(entity)) then
					return
				end

				local prisoner = entity:GetCharacter()

				ix.law.Unjail(entity, "The cell door swings open. Run.", true)
				ix.law.AddWanted(prisoner:GetID(), prisoner:GetName(), "Escaped custody", "Jail")
				client:Notify("It's open. Get them out of here.")
				ix.log.Add(client, "mafiaCrime", "broke " .. entity:Name() .. " out of jail.")

				if (ix.respect) then
					ix.respect.Add(character:GetFaction(), 10, "broke " .. prisoner:GetName() .. " out of jail")
				end

				if (ix.news) then
					ix.news.Publish("JAILBREAK", prisoner:GetName() .. " walked out of a cell with help from outside. Police want them back.")
				end
			end)
		end)

		return
	end

	-- Someone in police cuffs.
	if (IsValid(entity) and entity:IsPlayer() and ix.law and ix.law.GetRestraint(entity) == "cuffs") then
		ix.law.TimedAction(client, entity, seconds, "Picking the cuffs...", "Someone's picking your cuffs...", function()
			Finish(client, itemID, function()
				ix.law.Release(entity)
				entity:Notify("The cuffs fall open.")
				client:Notify("Got them off.")
				ix.log.Add(client, "mafiaCrime", "picked " .. entity:Name() .. "'s cuffs.")
			end)
		end)

		return
	end

	if (!IsValid(entity) or !entity:IsDoor()) then
		client:Notify("Look at a locked door, someone in cuffs, or a prisoner in a cell.")
		return
	end

	if (!entity:GetInternalVariable("m_bLocked")) then
		client:Notify("It isn't locked.")
		return
	end

	client.ixMafiaBusy = true
	client:SetAction("Picking the lock...", seconds)
	entity:EmitSound("doors/handle_pushbar_locked1.wav", 55)

	client:DoStaredAction(entity, function()
		client.ixMafiaBusy = nil

		if (!client:Alive() or client:IsRestricted()) then
			return
		end

		Finish(client, itemID, function()
			entity:Fire("unlock")
			entity:EmitSound("doors/door_latch3.wav", 60)
			client:Notify("Click. It's open.")
			ix.log.Add(client, "mafiaCrime", "picked a door lock.")

			if (ix.evidence) then
				ix.evidence.LeavePrint(client, entity, "a picked lock")
			end
		end)
	end, seconds, function()
		if (IsValid(client)) then
			client.ixMafiaBusy = nil
			client:SetAction()
		end
	end, REACH)
end

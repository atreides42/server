--[[
	SERVER ONLY. Robbery and bribes.
]]

local BRIBE_RANGE = 200 * 200

local function IsHelpless(target)
	-- Only someone tied up or cuffed. Downed isn't enough: tie them up first.
	return ix.law.GetRestraint(target) != nil
end

--[[ Robbery ]]

-- Moves every loot item it can fit from one character to another. Returns the names taken.
local function TakeLoot(from, to)
	local taken = {}
	local inventory = to:GetInventory()

	for _, item in pairs(from:GetInventory():GetItems()) do
		if (item.loot and !item:GetData("equip")) then
			local copy = inventory:Add(item.uniqueID, 1, table.Copy(item.data or {}))

			if (copy) then
				taken[#taken + 1] = item:GetName()
				item:Remove()
			end
		end
	end

	return taken
end

function ix.street.Rob(client)
	local character = client:GetCharacter()

	if (!character or client:IsRestricted() or client.ixMafiaBusy) then
		return
	end

	if (ix.org.IsPolice(character:GetFaction())) then
		return "Police frisk and seize. They don't rob people."
	end

	local target, err = ix.law.GetLookTarget(client)

	if (!target) then
		return err
	end

	if (!IsHelpless(target) or ix.law.IsJailed(target)) then
		return "They'd fight you off. Tie them up first."
	end

	if ((target.ixMafiaRobbedUntil or 0) > CurTime()) then
		return "Someone already cleaned them out."
	end

	ix.law.TimedAction(client, target, ix.config.Get("mafiaRobTime", 6), "Going through their pockets...",
		"Someone is going through your pockets...", function()
		local victim = target:GetCharacter()

		if (!victim or !IsHelpless(target) or client:GetCharacter() != character or
			(target.ixMafiaRobbedUntil or 0) > CurTime()) then
			return
		end

		target.ixMafiaRobbedUntil = CurTime() + ix.config.Get("mafiaRobCooldown", 900)

		local cash = math.min(math.floor(victim:GetMoney() * ix.config.Get("mafiaRobPercent", 50) / 100),
			ix.config.Get("mafiaRobMax", 2000))

		if (cash > 0) then
			victim:TakeMoney(cash)
			character:GiveMoney(cash)
		end

		local loot = TakeLoot(victim, character)
		local summary = (cash > 0 and ix.currency.Get(cash) or "") ..
			((cash > 0 and #loot > 0) and " and " or "") .. table.concat(loot, ", ")

		if (summary == "") then
			client:Notify("Empty pockets. Not even a nickel.")
		else
			client:Notify("You took " .. summary .. ".")
			target:Notify("Someone took " .. summary .. " off you.")
		end

		ix.log.Add(client, "mafiaStreet", "robbed " .. target:Name() .. " of " .. (summary != "" and summary or "nothing") .. ".")

		if (math.random(100) <= ix.config.Get("mafiaRobTipChance", 25) and ix.crime and ix.crime.RaiseAlarm) then
			ix.crime.RaiseAlarm("Robbery", target:GetPos())
		end
	end)
end

--[[ Bribes ]]

function ix.street.Bribe(client, amount)
	local character = client:GetCharacter()

	if (!character or client:IsRestricted()) then
		return
	end

	if (ix.org.IsPolice(character:GetFaction())) then
		return "You're on the payroll already. The city's."
	end

	amount = math.floor(tonumber(amount) or 0)

	if (amount < 1) then
		return "@mafiaInvalidAmount"
	end

	if (!character:HasMoney(amount)) then
		return "You don't have " .. ix.currency.Get(amount) .. "."
	end

	local officer, err = ix.law.GetLookTarget(client, 128)

	if (!officer) then
		return err
	end

	if (!ix.law.IsOfficer(officer)) then
		return "They're not a cop."
	end

	officer.ixMafiaBribe = {
		from = client,
		character = character,
		amount = amount,
		expires = CurTime() + ix.config.Get("mafiaBribeWindow", 30)
	}

	local asked, askErr = ix.interact.Ask(officer, {
		title = "An envelope",
		text = character:GetName() .. " holds out an envelope with " .. ix.currency.Get(amount) .. " in it.",
		accept = "Take it",
		decline = "Wave it off",
		seconds = ix.config.Get("mafiaBribeWindow", 30)
	}, function(bAccepted, bTimedOut)
		if (bAccepted) then
			return ix.street.TakeBribe(officer)
		end

		officer.ixMafiaBribe = nil

		if (IsValid(client) and client:GetCharacter() == character) then
			client:Notify(bTimedOut and "They never reach for it. You put the envelope away." or "They wave the envelope off.")
		end
	end)

	if (!asked) then
		officer.ixMafiaBribe = nil
		return askErr
	end

	return "You hold out " .. ix.currency.Get(amount) .. "."
end

local function InternalAffairs(officer, officerCharacter, amount)
	if (!IsValid(officer) or officer:GetCharacter() != officerCharacter) then
		return -- they got lucky: the file went missing
	end

	local fine = math.min(math.floor(amount * ix.config.Get("mafiaBribeFine", 200) / 100), officerCharacter:GetMoney())

	if (fine > 0) then
		officerCharacter:TakeMoney(fine)
	end

	local rank = officerCharacter:GetRank()

	if (rank > 1) then
		officerCharacter:SetRank(ix.org.ClampRank(officerCharacter:GetFaction(), rank - 1))
	end

	officer:Notify("Internal Affairs knows about the envelope. You're fined " .. ix.currency.Get(fine) ..
		(rank > 1 and " and busted down a rank." or "."))
	ix.log.Add(officer, "mafiaStreet", "was caught by Internal Affairs taking " .. ix.currency.Get(amount) .. ".")

	if (ix.news) then
		ix.news.Publish("OFFICER ON THE TAKE", officerCharacter:GetName() .. " was caught with an envelope that wasn't from the city.")
	end
end

function ix.street.TakeBribe(client)
	local character = client:GetCharacter()

	if (!character or !ix.law.IsOfficer(client)) then
		return "@mafiaNotPolice"
	end

	local offer = client.ixMafiaBribe
	client.ixMafiaBribe = nil

	if (!offer or offer.expires < CurTime()) then
		return "Nobody's offering you anything."
	end

	local briber, briberCharacter = offer.from, offer.character

	if (!IsValid(briber) or briber:GetCharacter() != briberCharacter or client:IsRestricted() or
		briber:GetPos():DistToSqr(client:GetPos()) > BRIBE_RANGE) then
		return "They're gone."
	end

	if (!briberCharacter:HasMoney(offer.amount)) then
		briber:Notify("You don't have the money any more.")
		return "The envelope's lighter than they said. Nothing in it."
	end

	briberCharacter:TakeMoney(offer.amount)
	character:GiveMoney(offer.amount)

	local wasWanted = ix.law.ClearWanted(briberCharacter:GetID())

	briber:Notify(character:GetName() .. " pockets the envelope." .. (wasWanted and " Your name comes off the list." or ""))
	ix.log.Add(client, "mafiaStreet", "took a " .. ix.currency.Get(offer.amount) .. " bribe from " .. briberCharacter:GetName() .. ".")

	if (math.random(100) <= ix.config.Get("mafiaBribeRisk", 15)) then
		timer.Simple(math.random(300, 900), function()
			InternalAffairs(client, character, offer.amount)
		end)
	end

	return "You pocket " .. ix.currency.Get(offer.amount) .. "." ..
		(wasWanted and (" " .. briberCharacter:GetName() .. " is off the wanted list.") or "")
end

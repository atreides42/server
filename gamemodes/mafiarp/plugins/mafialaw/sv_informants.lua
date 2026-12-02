--[[
	SERVER ONLY. Informants.
	An officer offers a cuffed family member a deal (C menu). The suspect has a minute to take it:
	they give up what their family runs (police online hear every turf, front and shop), the
	family's fronts heat up and its shopkeepers are likelier to talk for an hour. In return the suspect's next sentence is halved. A few minutes later the
	family hears that somebody talked, but not who.
]]

local OFFER_TIME = 60
local TALK_COOLDOWN = 3600
local WARRANT_TIME = 3600

--[[
	Warrants. An informant or a solved evidence case against a family member gets the police a
	warrant on that family for an hour: with it, officers who can raid may search the family's
	stash (plugins/mafiastash).
]]
ix.law.warrants = ix.law.warrants or {} -- [faction index] = expires (CurTime)

function ix.law.HasWarrant(factionIndex)
	return (ix.law.warrants[factionIndex] or 0) > CurTime()
end

function ix.law.GrantWarrant(factionIndex, reason)
	local faction = ix.faction.indices[factionIndex or 0]

	if (!faction or !faction.isFamily) then
		return
	end

	local fresh = !ix.law.HasWarrant(factionIndex)
	ix.law.warrants[factionIndex] = CurTime() + WARRANT_TIME

	if (fresh) then
		for _, officer in ipairs(ix.law.PoliceOnline()) do
			officer:Notify("The judge signed a warrant on the " .. faction.name .. " (" .. reason .. "). Good for an hour.")
		end
	end
end

function ix.law.Interrogate(client)
	local err = ix.law.CheckOfficer(client, "arrest")

	if (err) then
		return err
	end

	local target, lookErr = ix.law.GetLookTarget(client)

	if (!target) then
		return lookErr
	end

	if (ix.law.GetRestraint(target) != "cuffs") then
		return "Cuff " .. target:Name() .. " first."
	end

	local character = target:GetCharacter()
	local faction = ix.faction.indices[character:GetFaction()]

	if (!faction or !faction.isFamily) then
		return "They don't know anything worth a deal."
	end

	if (os.time() - character:GetData("mafiaTalkedAt", 0) < TALK_COOLDOWN) then
		return "They already talked. They've got nothing new."
	end

	local officerName = client:GetCharacter():GetName()
	target.ixMafiaDealOffer = {officer = client, expires = CurTime() + OFFER_TIME}

	local asked, err = ix.interact.Ask(target, {
		title = "A deal",
		text = officerName .. " leans in: \"Tell me who you work for and what they run, and the judge goes easy.\"",
		accept = "Talk",
		decline = "Say nothing",
		seconds = OFFER_TIME
	}, function(bAccepted)
		if (bAccepted) then
			return ix.law.Talk(target)
		end

		target.ixMafiaDealOffer = nil

		if (IsValid(client)) then
			client:Notify(target:Name() .. " keeps their mouth shut.")
		end
	end)

	if (!asked) then
		target.ixMafiaDealOffer = nil
		return err
	end

	return "You offer " .. target:Name() .. " a deal. They have a minute."
end

function ix.law.Talk(client)
	local offer = client.ixMafiaDealOffer
	client.ixMafiaDealOffer = nil

	if (!offer or offer.expires < CurTime() or !IsValid(offer.officer)) then
		return "Nobody's offering you anything."
	end

	if (ix.law.GetRestraint(client) != "cuffs") then
		return "The moment's passed."
	end

	local character = client:GetCharacter()
	local faction = ix.faction.indices[character:GetFaction()]

	if (!faction or !faction.isFamily) then
		return
	end

	character:SetData("mafiaDeal", true)
	character:SetData("mafiaTalkedAt", os.time())

	-- What they give up.
	local holdings = ix.org.GetHoldings(faction.index)
	local named = {}

	for _, entry in ipairs(holdings) do
		if (entry[1] != "Respect") then
			named[#named + 1] = entry[2] .. " (" .. entry[1]:lower() .. ")"
		end
	end

	for _, front in ipairs(ents.FindByClass("ix_mafia_front")) do
		if (front:GetOwnerFaction() == faction.index) then
			front.heat = (front.heat or 0) + ix.config.Get("mafiaInformantHeat", 25)
		end
	end

	for _, shop in ipairs(ents.FindByClass("ix_mafia_shopkeeper")) do
		if (shop:GetProtector() == faction.index) then
			shop.ixMafiaPressuredUntil = CurTime() + 3600
		end
	end

	local text = character:GetName() .. " talked. The " .. faction.name .. " run: " ..
		(#named > 0 and table.concat(named, ", ") or "nothing we didn't know") .. "."

	for _, officer in ipairs(ix.law.PoliceOnline()) do
		officer:Notify(text)
	end

	ix.law.GrantWarrant(faction.index, "an informant")

	ix.log.Add(client, "mafiaLaw", "informed on the " .. faction.name .. " to " .. offer.officer:Name() .. ".")

	local factionIndex = faction.index

	timer.Simple(math.random(120, 300), function()
		ix.org.NotifyOrg(factionIndex, "Word is somebody's been talking to the cops.")
	end)

	return "You talk. Your next sentence will be half. Pray nobody finds out."
end

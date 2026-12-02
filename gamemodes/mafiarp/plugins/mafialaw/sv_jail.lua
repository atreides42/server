--[[
	SERVER ONLY. Jail.
	Admins mark cells with /JailAddSpot (stand in the cell) and the front desk with /JailSetRelease.
	An officer jails someone they've cuffed with /Jail <minutes> [reason]: contraband is seized,
	the cuffs come off in the cell, and they stay restricted (no weapons or items) until released.
	The clock only runs while that character is being played, so logging off doesn't serve time.
	Prisoners who get too far from every cell are put back. Bail is paid at the front desk.
]]

local PLUGIN = PLUGIN

ix.law.jail = ix.law.jail or {spots = {}, release = nil}

local function SaveJail()
	PLUGIN:SetData({spots = ix.law.jail.spots, release = ix.law.jail.release})
end

function ix.law.LoadJail()
	local data = PLUGIN:GetData() or {}

	ix.law.jail.spots = istable(data.spots) and data.spots or {}
	ix.law.jail.release = isvector(data.release) and data.release or nil
end

function ix.law.IsJailed(client)
	return client:GetLocalVar("mafiaJailEnd") != nil
end

function ix.law.GetJailRemaining(client)
	local finish = client:GetLocalVar("mafiaJailEnd")
	return finish and math.max(finish - CurTime(), 0) or 0
end

function ix.law.GetBail(client)
	return math.ceil(ix.law.GetJailRemaining(client) / 60) * ix.config.Get("mafiaBailPerMinute", 100)
end

local function NearestCellDistSqr(position)
	local best = math.huge

	for _, spot in ipairs(ix.law.jail.spots) do
		best = math.min(best, spot:DistToSqr(position))
	end

	return best
end

local function SendToCell(client)
	local spots = ix.law.jail.spots

	if (#spots == 0) then
		return
	end

	client:SetPos(spots[math.random(#spots)] + Vector(0, 0, 4))
	client:SetLocalVelocity(vector_origin)
end

ix.law.SendToCell = SendToCell

function ix.law.Jail(target, seconds, reason)
	-- The cell comes with a doctor: nobody bleeds out in jail.
	if (ix.wounds and ix.wounds.IsDowned(target)) then
		ix.wounds.Clear(target)
		target:SetHealth(math.max(target:Health(), ix.config.Get("mafiaReviveHealth", 25)))
	end

	ix.law.StopEscort(target)
	target:SetNetVar("mafiaRestraint", nil) -- cuffs come off in the cell
	target.ixMafiaRestrainedAt = nil

	target:SetLocalVar("mafiaJailEnd", CurTime() + seconds)
	target:SetLocalVar("mafiaJailReason", reason)
	target:GetCharacter():SetData("mafiaJail", math.ceil(seconds), true)

	ix.law.UpdateRestriction(target)
	SendToCell(target)
end

-- bStay leaves them where they are (a jailbreak) instead of walking them to the front desk.
function ix.law.Unjail(target, message, bStay)
	if (!ix.law.IsJailed(target)) then
		return
	end

	target:SetLocalVar("mafiaJailEnd", nil)
	target:SetLocalVar("mafiaJailReason", nil)

	local character = target:GetCharacter()

	if (character) then
		character:SetData("mafiaJail", nil, true)
	end

	ix.law.UpdateRestriction(target)

	if (ix.law.jail.release and !bStay) then
		target:SetPos(ix.law.jail.release + Vector(0, 0, 4))
	end

	if (message) then
		target:Notify(message)
	end
end

--[[ Commands land here ]]

function ix.law.TryJail(client, minutes, reason)
	local err = ix.law.CheckOfficer(client, "arrest")

	if (err) then
		return err
	end

	if (#ix.law.jail.spots == 0) then
		return "There are no cells on this map yet. An admin can add them with /JailAddSpot."
	end

	local target, lookErr = ix.law.GetLookTarget(client)

	if (!target) then
		return lookErr
	end

	if (ix.law.GetRestraint(target) != "cuffs") then
		return "Cuff " .. target:Name() .. " first."
	end

	minutes = math.Clamp(math.floor(tonumber(minutes) or 0), 1, ix.config.Get("mafiaJailMaxMinutes", 15))

	-- An informant's deal: this sentence is halved, then the deal is spent.
	local deal = target:GetCharacter():GetData("mafiaDeal")

	if (deal) then
		minutes = math.max(math.ceil(minutes / 2), 1)
		target:GetCharacter():SetData("mafiaDeal", nil)
	end
	reason = string.sub(string.Trim(reason or ""), 1, 80)
	reason = reason != "" and reason or "No reason given"

	local character = target:GetCharacter()
	local seized = ix.law.SeizeContraband(character)
	local wanted = ix.law.IsWanted(character)

	ix.law.Jail(target, minutes * 60, reason)
	ix.law.ClearWanted(character:GetID())

	if (ix.respect) then
		ix.respect.Add(character:GetFaction(), -3, character:GetName() .. " got jailed")
	end
	ix.law.AddRecord(character, reason, minutes, client:GetCharacter():GetName())

	local bail = ix.law.GetBail(target)
	target:Notify("You've been jailed for " .. Schema.Count(minutes, "minute") .. ": " .. reason .. ". Bail is " .. ix.currency.Get(bail) .. ".")
	ix.log.Add(client, "mafiaLaw", "jailed " .. target:Name() .. " for " .. Schema.Count(minutes, "minute") .. " (" .. reason .. ").")

	-- The city only pays for bringing in someone who was actually wanted, so friends can't
	-- farm it by jailing each other.
	local reward = wanted and ix.config.Get("mafiaArrestReward", 75) or 0

	if (wanted and ix.news) then
		ix.news.Publish(character:GetName():utf8upper() .. " BEHIND BARS", "Booked for " .. reason:lower() .. ".")
	end

	if (reward > 0) then
		client:GetCharacter():GiveMoney(reward)
	end

	return "You jailed " .. target:Name() .. " for " .. Schema.Count(minutes, "minute") .. "." ..
		(deal and " They made a deal, so it's half." or "") ..
		(seized > 0 and (" " .. Schema.Count(seized, "illegal item") .. (seized == 1 and " was" or " were") .. " seized.") or "") ..
		(reward > 0 and (" The city pays " .. ix.currency.Get(reward) .. " for the arrest.") or "")
end

function ix.law.TryUnjail(client, target)
	if (!client:IsAdmin()) then
		local err = ix.law.CheckOfficer(client, "arrest")

		if (err) then
			return err
		end
	end

	if (!ix.law.IsJailed(target)) then
		return target:Name() .. " isn't in jail."
	end

	ix.law.Unjail(target, "You've been released early.")
	ix.log.Add(client, "mafiaLaw", "released " .. target:Name() .. " from jail.")

	return "You released " .. target:Name() .. "."
end

function ix.law.PayBail(client, target)
	if (client == target) then
		return "Someone else has to post your bail."
	end

	if (!ix.law.IsJailed(target)) then
		return target:Name() .. " isn't in jail."
	end

	local desk = ix.law.jail.release

	if (desk and client:GetPos():DistToSqr(desk) > 300 * 300) then
		return "Bail is paid at the police station's front desk."
	end

	local character = client:GetCharacter()
	local cost = ix.law.GetBail(target)

	if (cost > 0 and !character:HasMoney(cost)) then
		return "Bail for " .. target:Name() .. " is " .. ix.currency.Get(cost) .. ". You don't have it on you."
	end

	if (cost > 0) then
		character:TakeMoney(cost)
	end

	ix.law.Unjail(target, character:GetName() .. " posted your bail.")
	ix.log.Add(client, "mafiaLaw", "paid " .. ix.currency.Get(cost) .. " bail for " .. target:Name() .. ".")

	return "You paid " .. ix.currency.Get(cost) .. " bail for " .. target:Name() .. "."
end

function ix.law.AddCell(client)
	table.insert(ix.law.jail.spots, client:GetPos())
	SaveJail()

	return "Cell spot " .. #ix.law.jail.spots .. " added."
end

function ix.law.ClearCells()
	ix.law.jail.spots = {}
	SaveJail()

	return "All cell spots removed."
end

function ix.law.SetRelease(client)
	ix.law.jail.release = client:GetPos()
	SaveJail()

	return "Release point and bail desk set here."
end

-- Once a second: release finished sentences and put wanderers back.
timer.Create("ixMafiaJail", 1, 0, function()
	local radius = ix.config.Get("mafiaJailRadius", 600)
	radius = radius * radius

	for _, client in player.Iterator() do
		if (!ix.law.IsJailed(client)) then
			continue
		end

		if (ix.law.GetJailRemaining(client) <= 0) then
			ix.law.Unjail(client, "You've served your time.")
		elseif (client:Alive() and #ix.law.jail.spots > 0 and NearestCellDistSqr(client:GetPos()) > radius) then
			SendToCell(client)
			client:Notify("Back to your cell.")
		end
	end
end)

--[[ Criminal records: the last few arrests, kept on the character. ]]

local RECORD_SIZE = 15

function ix.law.AddRecord(character, reason, minutes, officer)
	local record = character:GetData("mafiaRecord", {})
	table.insert(record, 1, {t = os.time(), r = reason, m = minutes, o = officer})

	for i = #record, RECORD_SIZE + 1, -1 do
		record[i] = nil
	end

	character:SetData("mafiaRecord", record, true)
end

function ix.law.ShowRecord(client, target)
	local err = ix.law.CheckOfficer(client)

	if (err) then
		return err
	end

	local character = target and target:GetCharacter()

	if (!character) then
		local looked, lookErr = ix.law.GetLookTarget(client)

		if (!looked) then
			return lookErr
		end

		character = looked:GetCharacter()
	end

	local record = character:GetData("mafiaRecord", {})
	local wanted = ix.law.IsWanted(character) and ("  (WANTED: " .. ix.law.wanted[character:GetID()].reason .. ")") or ""

	if (#record == 0) then
		return character:GetName() .. " has no record." .. wanted
	end

	local lines = {character:GetName() .. ": " .. #record .. (#record == 1 and " arrest" or " arrests") .. wanted}

	for _, entry in ipairs(record) do
		lines[#lines + 1] = os.date("%d %b %H:%M", entry.t) .. "  " .. entry.r .. ", " .. entry.m .. " min" ..
			(entry.o and (" (" .. entry.o .. ")") or "")
	end

	return table.concat(lines, "\n")
end

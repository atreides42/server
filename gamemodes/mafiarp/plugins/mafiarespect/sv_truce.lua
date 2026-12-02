--[[
	SERVER ONLY. Truces between families.
	An Underboss or Don offers one (/Truce <family>); the other family's Underboss or Don has two
	minutes to /AcceptTruce <family>. For mafiaTruceTime the two families can't take each
	other's turf or lean on each other's shops. Killing a member of a family you're at truce with
	breaks it: the killer's family loses mafiaTruceBreakPenalty respect and everyone reads about it.
]]

local OFFER_TIME = 120

ix.respect.truces = ix.respect.truces or {} -- ["a:b"] (lower index first) = expires (CurTime)
ix.respect.truceOffers = ix.respect.truceOffers or {} -- [to index] = {from = index, expires}

local function Key(a, b)
	if (a > b) then
		a, b = b, a
	end

	return a .. ":" .. b
end

function ix.respect.AtTruce(a, b)
	if (!a or !b or a == b) then
		return false
	end

	return (ix.respect.truces[Key(a, b)] or 0) > CurTime()
end

local function FindFamily(text)
	text = string.lower(string.Trim(text or ""))

	if (text == "") then
		return
	end

	for _, faction in ipairs(ix.faction.indices) do
		if (faction.isFamily and (faction.uniqueID == text or string.lower(faction.name):find(text, 1, true))) then
			return faction
		end
	end
end

local function Boss(client)
	local character = client:GetCharacter()
	local faction = character and ix.faction.indices[character:GetFaction()]

	if (!faction or !faction.isFamily) then
		return nil, "Only families make truces."
	end

	if (!ix.org.HasPerm(character, "treasury")) then
		return nil, "That's for the Underboss or the Don to decide."
	end

	return faction
end

function ix.respect.OfferTruce(client, name)
	local mine, err = Boss(client)

	if (!mine) then
		return err
	end

	local other = FindFamily(name)

	if (!other or other == mine) then
		return "Which family?"
	end

	if (ix.respect.AtTruce(mine.index, other.index)) then
		return "We already have a truce with the " .. other.name .. "."
	end

	ix.respect.truceOffers[other.index] = {from = mine.index, expires = CurTime() + OFFER_TIME}

	ix.org.NotifyOrg(other.index, "The " .. mine.name .. " want a sit-down and a truce. Your Underboss or Don can " ..
		"/AcceptTruce " .. mine.uniqueID .. " in the next two minutes.")
	ix.log.Add(client, "mafiaRespect", client:Name() .. " offered the " .. other.name .. " a truce.")

	return "Word goes to the " .. other.name .. "."
end

function ix.respect.AcceptTruce(client, name)
	local mine, err = Boss(client)

	if (!mine) then
		return err
	end

	local other = FindFamily(name)
	local offer = ix.respect.truceOffers[mine.index]

	if (!other or !offer or offer.from != other.index or offer.expires < CurTime()) then
		return "Nobody's offering us a truce."
	end

	ix.respect.truceOffers[mine.index] = nil

	local minutes = math.floor(ix.config.Get("mafiaTruceTime", 3600) / 60)
	ix.respect.truces[Key(mine.index, other.index)] = CurTime() + minutes * 60

	ix.org.NotifyOrg(mine.index, "We have a truce with the " .. other.name .. " for " .. Schema.Count(minutes, "minute") ..
		". Keep your hands off their turf, their shops and their people.")
	ix.org.NotifyOrg(other.index, "The " .. mine.name .. " accepted the truce. " .. Schema.Count(minutes, "minute") ..
		". Keep your hands off their turf, their shops and their people.")
	ix.log.Add(client, "mafiaRespect", client:Name() .. " made a truce between the " .. mine.name .. " and the " .. other.name .. ".")

	if (ix.news) then
		ix.news.Publish("PEACE IN THE STREETS?", "Sources say the " .. mine.name .. " and the " .. other.name .. " sat down together.")
	end
end

-- Called from the respect plugin's PlayerDeath. Returns true if this kill broke a truce.
function ix.respect.CheckTruceBreak(killerFaction, deadFaction)
	if (!ix.respect.AtTruce(killerFaction.index, deadFaction.index)) then
		return false
	end

	ix.respect.truces[Key(killerFaction.index, deadFaction.index)] = nil

	ix.respect.Add(killerFaction.index, -ix.config.Get("mafiaTruceBreakPenalty", 30), "broke the truce with the " .. deadFaction.name)
	ix.org.NotifyOrg(killerFaction.index, "One of ours killed one of the " .. deadFaction.name .. ". The truce is over, and the street knows who broke it.")
	ix.org.NotifyOrg(deadFaction.index, "The " .. killerFaction.name .. " killed one of ours. The truce is over.")

	if (ix.news) then
		ix.news.Publish("TRUCE BROKEN", "The " .. killerFaction.name .. " broke their word to the " .. deadFaction.name .. ". Expect trouble.")
	end

	return true
end

function ix.respect.TruceText(factionIndex)
	local parts = {}

	for _, faction in ipairs(ix.faction.indices) do
		if (faction.isFamily and ix.respect.AtTruce(factionIndex, faction.index)) then
			parts[#parts + 1] = faction.name
		end
	end

	return #parts > 0 and (" (truce with the " .. table.concat(parts, ", the ") .. ")") or ""
end

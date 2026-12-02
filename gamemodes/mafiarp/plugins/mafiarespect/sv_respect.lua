--[[
	SERVER ONLY. Respect points, kept per family by uniqueID in the plugin's data.
]]

local PLUGIN = PLUGIN
local KILL_COOLDOWN = 600

ix.respect.points = ix.respect.points or {} -- [faction uniqueID] = points

local function Save()
	Schema.SaveSoon(PLUGIN)
end

function PLUGIN:LoadData()
	local data = self:GetData() or {}

	for uniqueID, points in pairs(data) do
		if (ix.faction.teams[uniqueID]) then
			ix.respect.points[uniqueID] = math.max(math.floor(tonumber(points) or 0), 0)
		end
	end
end

function PLUGIN:SaveData()
	self:SetData(ix.respect.points)
end

-- Tier index (1 = lowest) and its info for a number of points.
function ix.respect.TierFor(points)
	local index = 1

	for i, tier in ipairs(ix.respect.tiers) do
		if (points >= tier.points) then
			index = i
		end
	end

	return index, ix.respect.tiers[index]
end

function ix.respect.Get(factionIndex)
	local faction = ix.faction.indices[factionIndex]
	return faction and ix.respect.points[faction.uniqueID] or 0
end

-- Tiers above the first, for perks: 0 for a family nobody has heard of.
function ix.respect.Level(factionIndex)
	return ix.respect.TierFor(ix.respect.Get(factionIndex)) - 1
end

function ix.respect.Add(factionIndex, amount, reason)
	local faction = ix.faction.indices[factionIndex or 0]
	amount = math.floor(tonumber(amount) or 0)

	if (!faction or !faction.isFamily or amount == 0) then
		return
	end

	local before = ix.respect.points[faction.uniqueID] or 0
	local after = math.max(before + amount, 0)
	ix.respect.points[faction.uniqueID] = after

	local oldTier = ix.respect.TierFor(before)
	local newTier, tier = ix.respect.TierFor(after)

	-- Small steady gains (turf payouts) would flood the logs, so only bigger changes are logged.
	if (math.abs(after - before) >= 5) then
		ix.log.Add(nil, "mafiaRespect", string.format("%s respect %+d (%s), now %d.", faction.name, after - before, reason or "?", after))
	end

	if (newTier != oldTier) then
		ix.org.NotifyOrg(faction.index, newTier > oldTier and ("Word on the street: we're " .. tier.name .. " now.")
			or ("We're slipping. The street calls us " .. tier.name .. " now."))

		if (newTier > oldTier and newTier >= 3 and ix.news) then
			ix.news.Publish("THE " .. faction.name:utf8upper() .. ": " .. tier.name:utf8upper(),
				"Shopkeepers lower their voices when the name comes up.")
		end

		ix.org.RefreshMenus(faction.index)
	end

	Save()
end

function ix.respect.ShowStandings(client)
	local rows = {}

	for _, faction in ipairs(ix.faction.indices) do
		if (faction.isFamily) then
			rows[#rows + 1] = {faction = faction, points = ix.respect.points[faction.uniqueID] or 0}
		end
	end

	table.SortByMember(rows, "points")

	local lines = {"Who runs this city:"}

	for i, row in ipairs(rows) do
		local _, tier = ix.respect.TierFor(row.points)
		lines[#lines + 1] = i .. ". The " .. row.faction.name .. ": " .. tier.name .. " (" .. row.points .. ")" ..
			ix.respect.TruceText(row.faction.index)
	end

	Schema.PrintLines(client, table.concat(lines, "\n"))
end

-- Members see their family's standing at the top of the holdings list (mafiaorgs).
function PLUGIN:GetMafiaHoldings(factionIndex, holdings)
	local points = ix.respect.Get(factionIndex)
	local _, tier = ix.respect.TierFor(points)

	table.insert(holdings, 1, {"Respect", tier.name .. " (" .. points .. ")"})
end

-- Killing a member of a rival family. Each victim only counts once in a while, so friends
-- can't farm it.
function PLUGIN:PlayerDeath(victim, inflictor, attacker)
	if (!IsValid(attacker) or !attacker:IsPlayer() or attacker == victim) then
		return
	end

	local killer, dead = attacker:GetCharacter(), victim:GetCharacter()

	if (!killer or !dead or killer:GetFaction() == dead:GetFaction()) then
		return
	end

	local killerFaction = ix.faction.indices[killer:GetFaction()]
	local deadFaction = ix.faction.indices[dead:GetFaction()]

	if (!killerFaction or !killerFaction.isFamily or !deadFaction or !deadFaction.isFamily) then
		return
	end

	if (ix.respect.CheckTruceBreak(killerFaction, deadFaction)) then
		return
	end

	if ((victim.ixMafiaRespectUntil or 0) > CurTime()) then
		return
	end

	victim.ixMafiaRespectUntil = CurTime() + KILL_COOLDOWN

	if (ix.org.MakeBones) then
		ix.org.MakeBones(killer, "killed one of the " .. deadFaction.name)
	end

	local amount = ix.config.Get("mafiaRespectKill", 3)
	ix.respect.Add(killerFaction.index, amount, "killed one of the " .. deadFaction.name)
	ix.respect.Add(deadFaction.index, -math.ceil(amount / 2), "lost a member to the " .. killerFaction.name)
end

timer.Create("ixMafiaRespect", 3600, 0, function()
	local decay = ix.config.Get("mafiaRespectDecay", 3)

	if (decay <= 0) then
		return
	end

	for uniqueID, points in pairs(ix.respect.points) do
		ix.respect.points[uniqueID] = math.max(math.floor(points * (100 - decay) / 100), 0)
	end

	Save()
end)

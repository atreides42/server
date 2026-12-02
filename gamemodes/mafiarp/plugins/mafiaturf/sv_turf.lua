--[[
	SERVER ONLY. One timer, once a second, counts who is standing in each turf using the
	area plugin's own per-player result (so positions are only checked once). A turf's state
	is only sent to clients when something visible about it changes.
]]

local PLUGIN = PLUGIN
local TICK = 1

ix.log.AddType("mafiaTurf", function(client, turf, newOwner, oldOwner)
	return string.format("%s was taken by %s from %s.", turf, newOwner, oldOwner)
end)

local function GetState(name)
	local state = ix.turf.state[name]

	if (!state) then
		state = {progress = 0, contested = false}
		ix.turf.state[name] = state
	end

	return state
end

local function WriteState(name, state)
	net.WriteString(name)
	net.WriteUInt(state.owner or 0, 8)
	net.WriteUInt(state.attacker or 0, 8)
	net.WriteUInt(math.floor(state.progress * 100), 7)
	net.WriteBool(state.contested)
end

local function Broadcast(name, state)
	net.Start("ixMafiaTurfUpdate")
		WriteState(name, state)
	net.Broadcast()
end

local function SaveOwners()
	local owners = {}

	for name, state in pairs(ix.turf.state) do
		local faction = state.owner and ix.faction.indices[state.owner]

		if (faction) then
			owners[name] = faction.uniqueID
		end
	end

	PLUGIN:SetData(owners)
end

function ix.turf.SetOwner(name, factionIndex)
	local state = GetState(name)
	state.owner = factionIndex
	state.attacker = nil
	state.progress = 0
	state.contested = false

	Broadcast(name, state)
	SaveOwners()
end

local function NotifyFaction(index, text)
	if (ix.org and ix.org.NotifyOrg and index) then
		ix.org.NotifyOrg(index, text)
	end
end

local function Capture(name, state)
	local winner = ix.faction.indices[state.attacker]
	local loser = state.owner and ix.faction.indices[state.owner]

	ix.log.Add(nil, "mafiaTurf", name, winner.name, loser and loser.name or "nobody")
	NotifyFaction(winner.index, "We took " .. name .. ".")

	if (loser) then
		NotifyFaction(loser.index, "The " .. winner.name .. " took " .. name .. " from us.")
	end

	ix.turf.SetOwner(name, winner.index)

	if (ix.respect) then
		ix.respect.Add(winner.index, 25, "took " .. name)

		if (loser) then
			ix.respect.Add(loser.index, -15, "lost " .. name)
		end
	end

	if (ix.news) then
		ix.news.Publish("NEW FACES RUNNING " .. name:utf8upper(),
			loser and ("Word is the " .. loser.name .. " have been pushed out by the " .. winner.name .. ".")
			or ("Shopkeepers say the " .. winner.name .. " are collecting now."))
	end
end

local function Tick()
	if (!ix.area) then
		return -- Helix's area plugin is disabled
	end

	local presence = {} -- [turf] = {[faction index] = count}
	local policeIn = {}

	for _, client in player.Iterator() do
		local character = client:GetCharacter()

		-- Cuffed, tied up or jailed people don't hold or take turf.
		if (!character or !client:Alive() or client:IsRestricted() or !client:IsInArea()) then
			continue
		end

		local name = client:GetArea()

		if (!ix.turf.IsTurf(name)) then
			continue
		end

		local faction = ix.faction.indices[character:GetFaction()]

		if (faction and faction.isFamily) then
			presence[name] = presence[name] or {}
			presence[name][faction.index] = (presence[name][faction.index] or 0) + 1
		elseif (faction and faction.isPolice) then
			policeIn[name] = true
		end
	end

	local captureStep = TICK / math.max(ix.config.Get("mafiaTurfCaptureTime", 90), 1)
	local minMembers = ix.config.Get("mafiaTurfMinMembers", 2)
	local policeBlocks = ix.config.Get("mafiaTurfPoliceBlocks", true)

	for name, area in pairs(ix.area.stored) do
		if (area.type != "turf") then
			continue
		end

		local state = GetState(name)
		local counts = presence[name] or {}
		local oldAttacker, oldPercent, oldContested = state.attacker, math.floor(state.progress * 100), state.contested

		-- Who's here besides the owner?
		local challenger, challengerCount, rivals = nil, 0, 0

		for index, count in pairs(counts) do
			-- A family at truce with the owner is just visiting.
			if (index != state.owner and !(ix.respect and ix.respect.AtTruce(index, state.owner))) then
				rivals = rivals + 1
				challenger, challengerCount = index, count
			end
		end

		local defended = (counts[state.owner or -1] or 0) > 0
		local blocked = defended or rivals > 1 or (policeBlocks and policeIn[name])

		if (rivals == 0) then
			-- Nobody attacking: progress fades twice as fast as it builds.
			state.contested = false
			state.progress = math.max(state.progress - captureStep * 2, 0)

			if (state.progress == 0) then
				state.attacker = nil
			end
		elseif (blocked) then
			state.contested = state.progress > 0 or challengerCount >= minMembers
		elseif (challengerCount >= minMembers) then
			if (state.attacker != challenger) then
				state.attacker = challenger
				state.progress = 0
			end

			state.contested = false
			state.progress = state.progress + captureStep

			if (state.progress >= 1) then
				Capture(name, state)
			end
		else
			state.contested = false
		end

		if (state.attacker != oldAttacker or math.floor(state.progress * 100) != oldPercent or state.contested != oldContested) then
			Broadcast(name, state)
		end
	end

	-- Forget turf that an admin deleted.
	for name in pairs(ix.turf.state) do
		if (!ix.turf.IsTurf(name)) then
			ix.turf.state[name] = nil
		end
	end
end

local function PayIncome()
	if (!ix.org or !ix.org.AddFunds) then
		return
	end

	for name, state in pairs(ix.turf.state) do
		local faction = state.owner and ix.faction.indices[state.owner]
		local area = ix.area.stored[name]
		local income = area and math.floor(tonumber(area.properties.income) or 0) or 0

		if (faction and faction.isFamily and income > 0) then
			ix.org.AddFunds(faction.uniqueID, income, "Turf: " .. name)

			if (ix.respect) then
				ix.respect.Add(faction.index, 2, "held " .. name)
			end
		end
	end
end

function PLUGIN:LoadData()
	ix.turf.state = {}

	for name, uniqueID in pairs(self:GetData() or {}) do
		local faction = ix.faction.teams[uniqueID]

		if (faction) then
			GetState(name).owner = faction.index
		end
	end

	timer.Create("ixMafiaTurf", TICK, 0, Tick)
	timer.Create("ixMafiaTurfIncome", math.max(ix.config.Get("mafiaTurfIncomeInterval", 600), 60), 0, PayIncome)
end

function PLUGIN:SaveData()
	SaveOwners()
end

-- New players get every turf's state once.
function PLUGIN:PlayerInitialSpawn(client)
	timer.Simple(2, function()
		if (!IsValid(client)) then
			return
		end

		net.Start("ixMafiaTurfSync")
			net.WriteUInt(table.Count(ix.turf.state), 16)

			for name, state in pairs(ix.turf.state) do
				WriteState(name, state)
			end
		net.Send(client)
	end)
end

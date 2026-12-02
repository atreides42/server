--[[
	SERVER ONLY. Contracts. Saved with the plugin's data, so they (and refunds owed to people
	who were offline) survive restarts.
]]

local PLUGIN = PLUGIN

ix.contracts.list = ix.contracts.list or {}    -- [id] = contract
ix.contracts.refunds = ix.contracts.refunds or {} -- [character id] = amount owed
ix.contracts.nextID = ix.contracts.nextID or 1

local function Save()
	PLUGIN:SetData({
		list = ix.contracts.list,
		refunds = ix.contracts.refunds,
		nextID = ix.contracts.nextID
	})
end

function PLUGIN:LoadData()
	local data = self:GetData() or {}

	ix.contracts.list = {}
	ix.contracts.refunds = {}
	ix.contracts.nextID = tonumber(data.nextID) or 1

	-- JSON turns numeric keys into strings; put them back.
	for _, contract in pairs(data.list or {}) do
		contract.taker, contract.takerSteam, contract.takenUntil = nil, nil, nil -- jobs don't survive a restart
		ix.contracts.list[tonumber(contract.id)] = contract
	end

	for id, amount in pairs(data.refunds or {}) do
		ix.contracts.refunds[tonumber(id)] = tonumber(amount)
	end
end

local function FindPlayer(characterID)
	local character = ix.char.loaded[characterID]
	local client = character and character:GetPlayer()

	if (IsValid(client) and client:GetCharacter() == character) then
		return client, character
	end
end

local function IsPolice(client)
	local character = client:GetCharacter()
	return character != nil and ix.org.IsPolice(character:GetFaction())
end

-- Refund now if they're playing that character, otherwise the next time they load it.
local function Refund(characterID, amount, reason)
	local client, character = FindPlayer(characterID)

	if (character) then
		character:GiveMoney(amount)
		client:Notify(reason .. " " .. ix.currency.Get(amount) .. " came back to you.")
	else
		ix.contracts.refunds[characterID] = (ix.contracts.refunds[characterID] or 0) + amount
	end
end

local function CountPlacedBy(characterID)
	local count = 0

	for _, contract in pairs(ix.contracts.list) do
		if (contract.placer == characterID) then
			count = count + 1
		end
	end

	return count
end

function ix.contracts.Place(client, target, amount, note)
	local character = client:GetCharacter()
	local targetChar = target:GetCharacter()

	if (!character or !targetChar) then
		return "That player has no character loaded."
	end

	if (target == client) then
		return "No."
	end

	amount = math.floor(tonumber(amount) or 0)

	local minimum, maximum = ix.config.Get("mafiaContractMin", 500), ix.config.Get("mafiaContractMax", 50000)

	if (amount < minimum or amount > maximum) then
		return "A contract has to be between " .. ix.currency.Get(minimum) .. " and " .. ix.currency.Get(maximum) .. "."
	end

	if (CountPlacedBy(character:GetID()) >= ix.config.Get("mafiaContractPerPlacer", 2)) then
		return "You already have as many contracts out as anyone will take from you."
	end

	for _, contract in pairs(ix.contracts.list) do
		if (contract.target == targetChar:GetID()) then
			return "Somebody already put a price on " .. targetChar:GetName() .. "."
		end
	end

	if (!character:HasMoney(amount)) then
		return "You don't have " .. ix.currency.Get(amount) .. " on you."
	end

	character:TakeMoney(amount)

	local id = ix.contracts.nextID
	ix.contracts.nextID = id + 1

	note = string.sub(string.Trim(note or ""):gsub("[\r\n]", " "), 1, 80)

	ix.contracts.list[id] = {
		id = id,
		target = targetChar:GetID(),
		targetName = targetChar:GetName(),
		targetSteam = target:SteamID64(),
		placer = character:GetID(),
		placerSteam = client:SteamID64(),
		amount = amount,
		note = note,
		expires = os.time() + ix.config.Get("mafiaContractHours", 2) * 3600
	}

	Save()
	ix.log.Add(client, "mafiaContract", "put " .. ix.currency.Get(amount) .. " on " .. targetChar:GetName() .. ".")

	return "The word is out: " .. ix.currency.Get(amount) .. " for " .. targetChar:GetName() .. ". The money is held until it's done."
end

-- The board as this player is allowed to see it.
local function BuildBoard(client)
	local character = client:GetCharacter()
	local id = character:GetID()
	local rows = {}
	local now = os.time()

	for _, contract in SortedPairsByMemberValue(ix.contracts.list, "amount", true) do
		if (contract.target != id) then
			local taken = contract.taker != nil and (contract.takenUntil or 0) > now

			rows[#rows + 1] = {
				id = contract.id,
				name = contract.targetName,
				amount = contract.amount,
				note = contract.note or "",
				mine = contract.placer == id,
				takenByMe = taken and contract.taker == id,
				taken = taken,
				left = taken and (contract.takenUntil - now) or (contract.expires - now)
			}
		end
	end

	return rows
end

function ix.contracts.OpenBoard(client)
	if (!client:GetCharacter()) then
		return
	end

	if (IsPolice(client)) then
		return "Nobody's going to show a cop the board."
	end

	local rows = BuildBoard(client)
	local json = util.Compress(util.TableToJSON(rows))

	net.Start("ixMafiaContracts")
		net.WriteUInt(#json, 32)
		net.WriteData(json, #json)
	net.Send(client)
end

local actions = {}

function actions.take(client, character, contract)
	if (IsPolice(client)) then
		return "Not while you're wearing the badge."
	end

	if (contract.placer == character:GetID() or contract.placerSteam == client:SteamID64()) then
		return "You can't take your own contract."
	end

	if (contract.target == character:GetID() or contract.targetSteam == client:SteamID64()) then
		return "You can't take that one."
	end

	local now = os.time()

	if (contract.taker and (contract.takenUntil or 0) > now) then
		return "Someone's already on it."
	end

	for _, other in pairs(ix.contracts.list) do
		if (other.taker == character:GetID() and (other.takenUntil or 0) > now) then
			return "Finish the job you already have."
		end
	end

	local minutes = ix.config.Get("mafiaContractTakeMinutes", 20)

	contract.taker = character:GetID()
	contract.takerSteam = client:SteamID64()
	contract.takenUntil = now + minutes * 60
	Save()

	local placer = FindPlayer(contract.placer)

	if (placer) then
		placer:Notify("Someone took your contract on " .. contract.targetName .. ".")
	end

	ix.log.Add(client, "mafiaContract", "took the contract on " .. contract.targetName .. ".")

	return "It's yours. You have " .. Schema.Count(minutes, "minute") .. " to take care of " .. contract.targetName .. "."
end

function actions.drop(client, character, contract)
	if (contract.taker != character:GetID()) then
		return "That isn't your job."
	end

	contract.taker, contract.takerSteam, contract.takenUntil = nil, nil, nil
	Save()

	return "You walked away from it. It's back on the board."
end

function actions.cancel(client, character, contract)
	if (contract.placer != character:GetID()) then
		return "That isn't your contract."
	end

	if (contract.taker and (contract.takenUntil or 0) > os.time()) then
		return "Someone's already on it. Too late to call it off."
	end

	ix.contracts.list[contract.id] = nil
	Save()

	character:GiveMoney(contract.amount)
	ix.log.Add(client, "mafiaContract", "called off the contract on " .. contract.targetName .. ".")

	return "Called off. " .. ix.currency.Get(contract.amount) .. " came back to you."
end

net.Receive("ixMafiaContractAction", function(_, client)
	local action = actions[net.ReadString()]
	local contract = ix.contracts.list[net.ReadUInt(32)]
	local character = client:GetCharacter()

	if (!action or !character) then
		return
	end

	if ((client.ixMafiaNextContract or 0) > CurTime()) then
		return
	end

	client.ixMafiaNextContract = CurTime() + 0.5

	if (!contract) then
		client:Notify("That contract is gone.")
	else
		ix.org.Reply(client, action(client, character, contract))
	end

	ix.contracts.OpenBoard(client)
end)

-- The kill: paid only to the character holding the job, while it's still theirs.
function PLUGIN:PlayerDeath(victim, inflictor, attacker)
	local victimChar = victim:GetCharacter()

	if (!victimChar or !IsValid(attacker) or !attacker:IsPlayer() or attacker == victim) then
		return
	end

	local killerChar = attacker:GetCharacter()

	if (!killerChar) then
		return
	end

	local now = os.time()

	for id, contract in pairs(ix.contracts.list) do
		if (contract.target == victimChar:GetID() and contract.taker == killerChar:GetID() and (contract.takenUntil or 0) > now) then
			ix.contracts.list[id] = nil
			Save()

			killerChar:GiveMoney(contract.amount)
			attacker:Notify("Job done. " .. ix.currency.Get(contract.amount) .. ".")

			if (ix.respect) then
				ix.respect.Add(killerChar:GetFaction(), 5, "finished a contract")
			end

			if (ix.org.MakeBones) then
				ix.org.MakeBones(killerChar, "finished a contract")
			end

			local placer = FindPlayer(contract.placer)

			if (placer) then
				placer:Notify("The job on " .. contract.targetName .. " is done.")
			end

			ix.log.Add(attacker, "mafiaContract", "completed the contract on " .. contract.targetName .. " for " .. ix.currency.Get(contract.amount) .. ".")

			if (ix.news) then
				local place = ix.crime and ix.crime.PlaceName(victim:GetPos())
				ix.news.Publish("BODY FOUND" .. (place and (" IN " .. place:utf8upper()) or " DOWNTOWN"),
					"Police say the victim was known to them. No arrests have been made.")
			end

			return
		end
	end
end

function PLUGIN:PlayerLoadedCharacter(client, character)
	local owed = ix.contracts.refunds[character:GetID()]

	if (owed and owed > 0) then
		ix.contracts.refunds[character:GetID()] = nil
		Save()

		character:GiveMoney(owed)
		client:Notify("A contract you placed ran out. " .. ix.currency.Get(owed) .. " came back to you.")
	end
end

-- Expire old contracts (refunded) and jobs that ran out of time (back on the board).
timer.Create("ixMafiaContracts", 30, 0, function()
	local now, changed = os.time(), false

	for id, contract in pairs(ix.contracts.list) do
		if (contract.taker and (contract.takenUntil or 0) <= now) then
			local taker = FindPlayer(contract.taker)

			if (taker) then
				taker:Notify("You ran out of time on " .. contract.targetName .. ". It's back on the board.")
			end

			contract.taker, contract.takerSteam, contract.takenUntil = nil, nil, nil
			changed = true
		end

		if (!contract.taker and contract.expires <= now) then
			ix.contracts.list[id] = nil
			Refund(contract.placer, contract.amount, "Nobody took your contract on " .. contract.targetName .. ".")
			changed = true
		end
	end

	if (changed) then
		Save()
	end
end)

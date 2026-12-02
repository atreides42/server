--[[
	SERVER ONLY. Dice tables.
]]

local PLUGIN = PLUGIN
local TABLE_RANGE = 128 * 128
local HEAR_RANGE = 400 * 400

--[[ Placing and saving ]]

local function Spawn(info)
	local entity = ents.Create("ix_mafia_dicetable")
	entity:SetPos(info.pos)
	entity:SetAngles(info.ang)
	entity:Spawn()
	entity.float = tonumber(info.float) or 0

	return entity
end

function PLUGIN:SaveData()
	local data = {}

	for _, entity in ipairs(ents.FindByClass("ix_mafia_dicetable")) do
		data[#data + 1] = {pos = entity:GetPos(), ang = entity:GetAngles(), float = entity.float or 0}
	end

	self:SetData(data)
end

function PLUGIN:LoadData()
	for _, info in ipairs(self:GetData() or {}) do
		Spawn(info)
	end
end

function ix.gambling.Create(client)
	local trace = client:GetEyeTraceNoCursor()

	if (!trace.Hit or trace.HitPos:DistToSqr(client:GetShootPos()) > 300 * 300) then
		return "Look at the floor close by."
	end

	local entity = Spawn({pos = trace.HitPos, ang = Angle(0, client:EyeAngles().y + 180, 0)})
	entity:DropToFloor()
	PLUGIN:SaveData()

	return "Dice table placed. Whoever holds this turf runs it."
end

function ix.gambling.Remove(client)
	local entity = client:GetEyeTraceNoCursor().Entity

	if (!IsValid(entity) or entity:GetClass() != "ix_mafia_dicetable") then
		return "Look at a dice table."
	end

	entity:Remove()
	PLUGIN:SaveData()

	return "Removed."
end

--[[ The house ]]

-- The family running a table, or nil for the city.
local function House(entity)
	local turf = ix.turf and ix.turf.FindAt(entity:GetPos())
	local owner = turf and ix.turf.GetOwner(turf)
	local faction = owner and ix.faction.indices[owner]

	return (faction and faction.isFamily) and faction or nil
end

ix.gambling.House = House

local function Settle(entity, house)
	local float = entity.float or 0

	if (float <= 0) then
		return
	end

	house = house or House(entity)
	entity.float = 0

	if (house) then
		ix.org.AddFunds(house.uniqueID, float, "Dice takings")
	end
end

-- Can the house pay this much right now?
local function CanCover(entity, house, amount)
	return !house or (entity.float or 0) + ix.org.GetBalance(house.uniqueID) >= amount
end

local function PayOut(entity, house, amount)
	local fromFloat = math.min(entity.float or 0, amount)
	entity.float = (entity.float or 0) - fromFloat

	if (house and amount > fromFloat) then
		ix.org.TakeFunds(house.uniqueID, amount - fromFloat, "Dice payout")
	end
end

--[[ Rolling ]]

local function Throw()
	local a, b = math.random(1, 6), math.random(1, 6)
	return a + b
end

-- Plays one round. Returns true if the player won, and the throws as text.
local function Play()
	local first = Throw()

	if (first == 7 or first == 11) then
		return true, tostring(first)
	elseif (first == 2 or first == 3 or first == 12) then
		return false, tostring(first)
	end

	local throws = {first .. " (point)"}

	for _ = 1, 100 do
		local roll = Throw()
		throws[#throws + 1] = tostring(roll)

		if (roll == first) then
			return true, table.concat(throws, ", ")
		elseif (roll == 7) then
			return false, table.concat(throws, ", ")
		end
	end

	return false, table.concat(throws, ", ")
end

local function NearestTable(client)
	for _, entity in ipairs(ents.FindByClass("ix_mafia_dicetable")) do
		if (entity:GetPos():DistToSqr(client:GetPos()) <= TABLE_RANGE) then
			return entity
		end
	end
end

local function Announce(entity, text)
	for _, client in player.Iterator() do
		if (client:GetCharacter() and client:GetPos():DistToSqr(entity:GetPos()) <= HEAR_RANGE) then
			client:ChatPrint(text)
		end
	end
end

function ix.gambling.Roll(client, bet)
	local character = client:GetCharacter()

	if (!character or client:IsRestricted()) then
		return
	end

	local entity = NearestTable(client)

	if (!entity) then
		return "Find a dice table."
	end

	if ((client.ixMafiaNextRoll or 0) > CurTime()) then
		return "Easy. Let the dice cool off."
	end

	local minimum, maximum = ix.config.Get("mafiaDiceMinBet", 10), ix.config.Get("mafiaDiceMaxBet", 500)
	bet = math.floor(tonumber(bet) or 0)

	if (bet < minimum or bet > maximum) then
		return "Bets here are " .. ix.currency.Get(minimum) .. " to " .. ix.currency.Get(maximum) .. "."
	end

	if (!character:HasMoney(bet)) then
		return "You don't have " .. ix.currency.Get(bet) .. "."
	end

	local house = House(entity)

	if (house and character:GetFaction() == house.index) then
		return "You don't play against your own family's table."
	end

	if (!CanCover(entity, house, bet)) then
		return "The house can't cover that. Try a smaller bet."
	end

	client.ixMafiaNextRoll = CurTime() + ix.config.Get("mafiaDiceCooldown", 4)

	local won, throws = Play()

	if (won) then
		PayOut(entity, house, bet)
		character:GiveMoney(bet)
	else
		character:TakeMoney(bet)

		if (house) then
			entity.float = (entity.float or 0) + bet
		end
	end

	entity:EmitSound("physics/wood/wood_box_impact_soft" .. math.random(1, 3) .. ".wav", 60)
	Announce(entity, character:GetName() .. " puts down " .. ix.currency.Get(bet) .. " and throws " .. throws .. ". " ..
		(won and "Winner!" or "The house takes it."))
	-- A house family losing a maximum bet makes the paper.
	if (won and house and bet >= maximum and ix.news) then
		ix.news.Publish("HIGH ROLLER BEATS THE HOUSE", "Somebody walked away from a " .. house.name .. " dice game " ..
			ix.currency.Get(bet) .. " richer. The house is not amused.")
	end

	ix.log.Add(client, "mafiaGambling", (won and "won " or "lost ") .. ix.currency.Get(bet) .. " at dice" ..
		(house and (" (house: " .. house.name .. ")") or "") .. ".")
end

-- Members see the tables on their turf in the Family tab (mafiaorgs).
function PLUGIN:GetMafiaHoldings(factionIndex, holdings)
	for _, entity in ipairs(ents.FindByClass("ix_mafia_dicetable")) do
		local house = House(entity)

		if (house and house.index == factionIndex) then
			local place = ix.crime and ix.crime.PlaceName and ix.crime.PlaceName(entity:GetPos())
			holdings[#holdings + 1] = {"Dice", place or "a dice table"}
		end
	end
end

-- Pay each table's float to whoever holds its turf now, and save what's left.
timer.Create("ixMafiaDice", math.max(ix.config.Get("mafiaDiceSettleInterval", 600), 60), 0, function()
	local any = false

	for _, entity in ipairs(ents.FindByClass("ix_mafia_dicetable")) do
		any = true
		Settle(entity)
	end

	if (any) then
		PLUGIN:SaveData()
	end
end)

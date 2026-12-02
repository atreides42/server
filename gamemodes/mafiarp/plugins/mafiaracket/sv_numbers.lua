--[[
	SERVER ONLY. The numbers game. Pick three digits at any shopkeeper (/Numbers 417 50).
	Every mafiaNumbersInterval the day's number is drawn and printed in the paper.
	  All three digits: pays mafiaNumbersOdds x the bet.
	  Last two digits:  pays mafiaNumbersTwoOdds x the bet.
	The family protecting the shop where a bet was placed takes mafiaNumbersHouseCut% of it.
	Winnings come from the city. With the default numbers players get back about 86% of what
	they bet on average and the house cut is 10%, so the game doesn't print money. Offline winners are paid
	when they next load in. Tickets and unpaid winnings survive restarts.
]]

local USE_DISTANCE = 160 * 160
local MAX_TICKETS = 3

local numbers = {
	tickets = {}, -- {{char, steam, number, bet}}
	pending = {}, -- [character id] = winnings owed
	nextDraw = 0
}

function ix.racket.SaveNumbers()
	return {tickets = numbers.tickets, pending = numbers.pending}
end

function ix.racket.LoadNumbers(data)
	data = istable(data) and data or {}
	numbers.tickets = istable(data.tickets) and data.tickets or {}
	numbers.pending = {}

	for id, amount in pairs(istable(data.pending) and data.pending or {}) do
		numbers.pending[tonumber(id)] = tonumber(amount)
	end

	numbers.nextDraw = os.time() + ix.config.Get("mafiaNumbersInterval", 1800)
end

local function NearestShop(client)
	for _, shop in ipairs(ents.FindByClass("ix_mafia_shopkeeper")) do
		if (shop:GetPos():DistToSqr(client:GetPos()) <= USE_DISTANCE) then
			return shop
		end
	end
end

function ix.racket.PlaceBet(client, number, bet)
	local character = client:GetCharacter()

	if (!character or client:IsRestricted()) then
		return
	end

	local shop = NearestShop(client)

	if (!shop) then
		return "Find a shopkeeper. They all take numbers, if you ask quietly."
	end

	if (!tostring(number):match("^%d%d%d$")) then
		return "Pick three digits, like /Numbers 417 50."
	end

	local minimum, maximum = ix.config.Get("mafiaNumbersMinBet", 10), ix.config.Get("mafiaNumbersMaxBet", 200)
	bet = math.floor(tonumber(bet) or minimum)

	if (bet < minimum or bet > maximum) then
		return "Bets are " .. ix.currency.Get(minimum) .. " to " .. ix.currency.Get(maximum) .. "."
	end

	local count = 0

	for _, ticket in ipairs(numbers.tickets) do
		if (ticket.char == character:GetID()) then
			count = count + 1
		end
	end

	if (count >= MAX_TICKETS) then
		return "You've got " .. MAX_TICKETS .. " slips in already. Wait for the draw."
	end

	if (!character:HasMoney(bet)) then
		return "You don't have " .. ix.currency.Get(bet) .. "."
	end

	character:TakeMoney(bet)

	local protector = ix.faction.indices[shop:GetProtector()]
	local cut = math.floor(bet * ix.config.Get("mafiaNumbersHouseCut", 10) / 100)

	if (protector and protector.isFamily and cut > 0 and ix.org) then
		ix.org.AddFunds(protector.uniqueID, cut, "Numbers at " .. shop:GetShopName())
	end

	numbers.tickets[#numbers.tickets + 1] = {
		char = character:GetID(),
		number = tostring(number),
		bet = bet
	}

	ix.racket.Save()

	local minutes = math.max(math.ceil((numbers.nextDraw - os.time()) / 60), 1)
	return ix.currency.Get(bet) .. " on " .. number .. ". The number comes out in about " .. Schema.Count(minutes, "minute") .. "."
end

local function Pay(characterID, amount)
	local character = ix.char.loaded[characterID]
	local client = character and character:GetPlayer()

	if (IsValid(client) and client:GetCharacter() == character) then
		character:GiveMoney(amount)
		client:Notify("You hit the numbers! " .. ix.currency.Get(amount) .. ".")
	else
		numbers.pending[characterID] = (numbers.pending[characterID] or 0) + amount
	end
end

local function Draw()
	local drawn = string.format("%03d", math.random(0, 999))
	local straight = ix.config.Get("mafiaNumbersOdds", 500)
	local two = ix.config.Get("mafiaNumbersTwoOdds", 40)
	local winners = 0

	for _, ticket in ipairs(numbers.tickets) do
		local winnings = 0

		if (ticket.number == drawn) then
			winnings = ticket.bet * straight
		elseif (ticket.number:sub(2) == drawn:sub(2)) then
			winnings = ticket.bet * two
		end

		if (winnings > 0) then
			winners = winners + 1
			Pay(tonumber(ticket.char), winnings)
		end
	end

	local players = #numbers.tickets
	numbers.tickets = {}
	ix.racket.Save()

	if (players > 0 and ix.news) then
		ix.news.Publish("TODAY'S NUMBER: " .. drawn,
			winners > 0 and (winners == 1 and "One lucky slip paid out." or (winners .. " slips paid out."))
			or "Nobody hit. The runners say better luck tomorrow.")
	end
end

timer.Create("ixMafiaNumbers", 15, 0, function()
	if (numbers.nextDraw == 0) then
		numbers.nextDraw = os.time() + ix.config.Get("mafiaNumbersInterval", 1800)
	end

	if (os.time() >= numbers.nextDraw) then
		numbers.nextDraw = os.time() + ix.config.Get("mafiaNumbersInterval", 1800)
		Draw()
	end
end)

-- Winnings owed from a draw while they were away.
hook.Add("PlayerLoadedCharacter", "ixMafiaNumbersPending", function(client, character)
	local owed = numbers.pending[character:GetID()]

	if (owed and owed > 0) then
		numbers.pending[character:GetID()] = nil
		ix.racket.Save()

		character:GiveMoney(owed)
		client:Notify("You hit the numbers while you were away. " .. ix.currency.Get(owed) .. ".")
	end
end)

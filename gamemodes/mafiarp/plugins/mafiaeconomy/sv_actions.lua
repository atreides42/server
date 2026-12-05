--[[
	SERVER ONLY. Handing cash to someone (C menu on them, see schema/sh_interact.lua).
	Paying a cook, a dealer or a debt is roleplay; this just moves the money, face to face.
]]

ix.log.AddType("mafiaCash", function(client, target, amount)
	return string.format("%s handed %s to %s.", client:Name(), amount, target)
end)

-- The giver's name if the receiver knows them, otherwise "Someone".
local function Giver(character, other)
	if (other.DoesRecognize and !other:DoesRecognize(character)) then
		return "Someone"
	end

	return character:GetName()
end

-- Gives amount of client's cash to target. Everything is checked here, not on the client.
function ix.mafiaBank.HandCash(client, target, amount)
	local character = client:GetCharacter()
	local other = IsValid(target) and target:GetCharacter()

	if (!character or !other or !target:Alive() or target == client) then
		return "There's nobody to hand it to."
	end

	if (client:IsRestricted()) then
		return "Not with your hands tied."
	end

	amount = math.floor(tonumber(amount) or 0)

	if (amount < 1) then
		return "Hand over at least " .. ix.currency.Get(1) .. "."
	end

	if (!character:HasMoney(amount)) then
		return "You don't have " .. ix.currency.Get(amount) .. " on you."
	end

	character:TakeMoney(amount)
	other:GiveMoney(amount)

	target:Notify(Giver(character, other) .. " hands you " .. ix.currency.Get(amount) .. ".")
	ix.log.Add(client, "mafiaCash", other:GetName(), ix.currency.Get(amount))

	return "You hand over " .. ix.currency.Get(amount) .. "."
end

ix.interact.Add("cashHand", {
	target = "player",
	section = "Money",
	order = 10,
	label = "Hand over cash",
	fields = {{key = "amount", type = "number", label = "How much", min = 1}},
	Show = function(client)
		local character = client:GetCharacter()

		return !client:IsRestricted() and character:GetMoney() > 0
	end,
	Run = function(client, target, values) return ix.mafiaBank.HandCash(client, target, values.amount) end
})

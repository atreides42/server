--[[
	SERVER ONLY. All bank money moves here. The client only asks.
	A request is accepted only from a player standing at the teller they opened.
]]

local PLUGIN = PLUGIN
local USE_DISTANCE = 128 * 128

ix.log.AddType("mafiaBank", function(client, action, amount)
	return string.format("%s %s %s at the bank.", client:Name(), action, amount)
end)

function PLUGIN:OnCharacterCreated(client, character)
	local amount = ix.config.Get("mafiaStartingBank", 500)

	if (amount > 0) then
		character:SetBank(amount)
		character:Save()
	end
end

function PLUGIN:OpenTeller(client, teller)
	client.ixMafiaTeller = teller

	net.Start("ixMafiaBankOpen")
		net.WriteEntity(teller)
	net.Send(client)
end

local function AtTeller(client)
	local teller = client.ixMafiaTeller
	return IsValid(teller) and client:Alive() and client:GetPos():DistToSqr(teller:GetPos()) <= USE_DISTANCE
end

net.Receive("ixMafiaBankAction", function(_, client)
	local bDeposit = net.ReadBool()
	local amount = net.ReadUInt(32)
	local character = client:GetCharacter()

	if (!character or (client.ixMafiaNextBank or 0) > CurTime()) then
		return
	end

	client.ixMafiaNextBank = CurTime() + 0.3

	if (!AtTeller(client)) then
		client:NotifyLocalized("mafiaTooFar")
		return
	end

	if (amount < 1) then
		client:NotifyLocalized("mafiaInvalidAmount")
		return
	end

	local bank = character:GetBank()

	if (bDeposit) then
		amount = math.min(amount, ix.config.Get("mafiaBankMax", 5000000) - bank)

		if (amount <= 0) then
			client:Notify("Your account is full.")
			return
		end

		if (!character:HasMoney(amount)) then
			client:Notify("You don't have " .. ix.currency.Get(amount) .. " on you.")
			return
		end

		character:TakeMoney(amount)
		character:SetBank(bank + amount)
		ix.log.Add(client, "mafiaBank", "deposited", ix.currency.Get(amount))
	else
		if (bank < amount) then
			client:Notify("Your account doesn't have " .. ix.currency.Get(amount) .. ".")
			return
		end

		character:SetBank(bank - amount)
		character:GiveMoney(amount)
		ix.log.Add(client, "mafiaBank", "withdrew", ix.currency.Get(amount))
	end

	client:EmitSound("ambient/levels/labs/coinslot1.wav", 55)
end)

-- Dying drops part of the cash you carry where you fell. The bank is untouched.
function PLUGIN:DoPlayerDeath(client, attacker, damageInfo)
	local character = client:GetCharacter()
	local percent = ix.config.Get("mafiaDeathDropPercent", 25)

	if (!character or percent <= 0) then
		return
	end

	local amount = math.floor(character:GetMoney() * percent / 100)

	if (amount > 0) then
		character:TakeMoney(amount)
		ix.currency.Spawn(client:GetPos() + Vector(0, 0, 16), amount)
	end
end

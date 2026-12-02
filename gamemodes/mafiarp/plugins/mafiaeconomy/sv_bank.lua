--[[
	SERVER ONLY. Accounts, money and the item bank. The client only asks.
	  * An account exists once the character has a safe deposit box: char data "mafiaBankBox"
	    holds its inventory ID. Accounts are opened at a banker NPC.
	  * Every ATM request is accepted only from a player standing at the ATM they opened.
	  * The box is a normal Helix inventory, opened with ix.storage, so Helix itself checks
	    every item moved in or out, and closes it if the player walks away.
]]

local PLUGIN = PLUGIN
local USE_DISTANCE = 128 * 128

ix.log.AddType("mafiaBank", function(client, action, amount)
	return string.format("%s %s %s at the bank.", client:Name(), action, amount)
end)

local function HasAccount(character)
	return character != nil and character:GetData("mafiaBankBox") != nil
end

ix.mafiaBank.HasAccount = HasAccount

local function IsNear(client, entity)
	return IsValid(entity) and client:Alive() and client:GetPos():DistToSqr(entity:GetPos()) <= USE_DISTANCE
end

local function Throttle(client)
	if ((client.ixMafiaNextBank or 0) > CurTime()) then
		return true
	end

	client.ixMafiaNextBank = CurTime() + 0.3
end

--[[ Banker: opening accounts ]]

function PLUGIN:OpenBanker(client, banker)
	client.ixMafiaBanker = banker

	local character = client:GetCharacter()

	net.Start("ixMafiaBankerOpen")
		net.WriteEntity(banker)
		net.WriteBool(HasAccount(character))
		net.WriteUInt(ix.config.Get("mafiaAccountFee", 50), 32)
	net.Send(client)
end

net.Receive("ixMafiaBankerAccount", function(_, client)
	local character = client:GetCharacter()

	if (!character or Throttle(client)) then
		return
	end

	if (!IsNear(client, client.ixMafiaBanker)) then
		client:NotifyLocalized("mafiaTooFar")
		return
	end

	if (HasAccount(character) or character.ixMafiaOpeningAccount) then
		client:Notify("You already have an account.")
		return
	end

	local fee = ix.config.Get("mafiaAccountFee", 50)

	if (fee > 0 and !character:HasMoney(fee)) then
		client:Notify("Opening an account costs " .. ix.currency.Get(fee) .. ".")
		return
	end

	-- Guard against a double click while the database creates the box.
	character.ixMafiaOpeningAccount = true

	if (fee > 0) then
		character:TakeMoney(fee)
	end

	-- Owner 0: the box isn't loaded with the character's own inventories, only when opened.
	ix.inventory.New(0, "mafia:bankbox", function(inventory)
		character.ixMafiaOpeningAccount = nil
		inventory.vars.isBag = true -- keeps bags out of the box, like Helix containers

		character:SetData("mafiaBankBox", inventory:GetID())

		local starting = ix.config.Get("mafiaStartingBank", 500)

		if (starting > 0) then
			character:SetBank(character:GetBank() + starting)
		end

		character:Save()

		if (IsValid(client) and client:GetCharacter() == character) then
			ix.log.Add(client, "mafiaBank", "opened an account for", ix.currency.Get(fee))
			client:Notify("Your account is open. Use any ATM to reach your money and your safe deposit box.")

			if (IsValid(client.ixMafiaBanker)) then
				PLUGIN:OpenBanker(client, client.ixMafiaBanker)
			end
		end
	end)
end)

--[[ ATM: money ]]

function PLUGIN:OpenATM(client, atm)
	if (!HasAccount(client:GetCharacter())) then
		client:NotifyLocalized("mafiaNoAccount")
		return
	end

	client.ixMafiaATM = atm

	net.Start("ixMafiaBankOpen")
		net.WriteEntity(atm)
	net.Send(client)
end

net.Receive("ixMafiaBankAction", function(_, client)
	local bDeposit = net.ReadBool()
	local amount = net.ReadUInt(32)
	local character = client:GetCharacter()

	if (!character or Throttle(client)) then
		return
	end

	if (!HasAccount(character)) then
		client:NotifyLocalized("mafiaNoAccount")
		return
	end

	if (!IsNear(client, client.ixMafiaATM)) then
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

--[[ ATM: safe deposit box ]]

local function OpenBox(client, atm, inventory)
	-- The storage context remembers which entity it's attached to. Drop any old one so
	-- the box is tied to the ATM the player is using now.
	if (inventory.storageInfo and !ix.storage.InUse(inventory)) then
		ix.storage.RemoveContext(inventory)
	end

	ix.storage.Open(client, inventory, {
		name = "Safe Deposit Box",
		entity = atm,
		bMultipleUsers = false,
		searchTime = 0.5,
		searchText = "Opening your box..."
	})
end

net.Receive("ixMafiaBankBox", function(_, client)
	local character = client:GetCharacter()

	if (!character or Throttle(client)) then
		return
	end

	local boxID = character:GetData("mafiaBankBox")
	local atm = client.ixMafiaATM

	if (!boxID) then
		client:NotifyLocalized("mafiaNoAccount")
		return
	end

	if (!IsNear(client, atm)) then
		client:NotifyLocalized("mafiaTooFar")
		return
	end

	local inventory = ix.item.inventories[boxID]

	if (inventory) then
		OpenBox(client, atm, inventory)
		return
	end

	-- First use since the server started: load it from the database.
	ix.inventory.Restore(boxID, ix.mafiaBank.boxWidth, ix.mafiaBank.boxHeight, function(restored)
		restored.vars.isBag = true

		if (IsValid(client) and client:GetCharacter() == character and IsNear(client, atm)) then
			OpenBox(client, atm, restored)
		end
	end)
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

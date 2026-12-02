--[[
	SERVER ONLY. Accounts, money and the item bank. The client only asks.
	  * A character's accounts are a list in char data "mafiaAccounts" (see sh_plugin.lua). Each
	    has its own balance and its own safe deposit box, a Helix inventory with owner 0.
	    Accounts are opened at a banker NPC, up to mafiaAccountMax.
	  * Characters from before multiple accounts had one balance (char var "bank") and one box
	    (char data "mafiaBankBox"). The first time they're touched those become account 1,
	    balance and items included, and the old box keeps its old 30 slots.
	  * Every ATM request is accepted only from a player standing at the ATM they opened, and
	    names an account by its number, which is checked against the character's own list.
	  * Boxes open with ix.storage, so Helix itself checks every item moved in or out, and
	    closes the box if the player walks away.
]]

local PLUGIN = PLUGIN
local USE_DISTANCE = 128 * 128

ix.log.AddType("mafiaBank", function(client, action, amount)
	return string.format("%s %s %s at the bank.", client:Name(), action, amount)
end)

-- Reads the account list, moving an old single account into it the first time.
local function Accounts(character)
	if (!character) then
		return {}
	end

	local accounts = character:GetData("mafiaAccounts")

	if (accounts) then
		return accounts
	end

	accounts = {}

	local oldBox = character:GetData("mafiaBankBox")

	if (oldBox) then
		accounts[1] = {box = oldBox, balance = math.max(character:GetBank(), 0), w = 6, h = 5}
		character:SetBank(0)
		character:SetData("mafiaBankBox", nil)
		character:SetData("mafiaAccounts", accounts)
		character:Save()
	end

	return accounts
end

-- Writes the list back so the owner's client gets the new balances right away.
local function Store(character, accounts)
	character:SetData("mafiaAccounts", accounts)
end

local function HasAccount(character)
	return #Accounts(character) > 0
end

ix.mafiaBank.HasAccount = HasAccount
ix.mafiaBank.Accounts = Accounts

local function IsNear(client, entity)
	return IsValid(entity) and client:Alive() and client:GetPos():DistToSqr(entity:GetPos()) <= USE_DISTANCE
end

local function Throttle(client)
	if ((client.ixMafiaNextBank or 0) > CurTime()) then
		return true
	end

	client.ixMafiaNextBank = CurTime() + 0.3
end

-- Old accounts are moved over as soon as the character loads, so the menus see the new list.
function PLUGIN:PlayerLoadedCharacter(client, character)
	Accounts(character)
end

--[[ Banker: opening accounts ]]

function PLUGIN:OpenBanker(client, banker)
	client.ixMafiaBanker = banker

	local count = #Accounts(client:GetCharacter())
	local max = ix.config.Get("mafiaAccountMax", 2)

	net.Start("ixMafiaBankerOpen")
		net.WriteEntity(banker)
		net.WriteUInt(math.min(count, 15), 4)
		net.WriteUInt(math.min(max, 15), 4)
		net.WriteUInt(ix.mafiaBank.NextFee(count), 32)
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

	if (character.ixMafiaOpeningAccount) then
		return
	end

	local count = #Accounts(character)

	if (count >= ix.config.Get("mafiaAccountMax", 2)) then
		client:Notify("You already have as many accounts as the bank will open for you.")
		return
	end

	local fee = ix.mafiaBank.NextFee(count)

	if (fee > 0 and !character:HasMoney(fee)) then
		client:Notify("Opening this account costs " .. ix.currency.Get(fee) .. ".")
		return
	end

	-- Guard against a double click while the database creates the box.
	character.ixMafiaOpeningAccount = true

	if (fee > 0) then
		character:TakeMoney(fee)
	end

	-- Owner 0: the box isn't loaded with the character's own inventories, only when opened.
	ix.inventory.New(0, "mafia:account", function(inventory)
		character.ixMafiaOpeningAccount = nil
		inventory.vars.isBag = true -- keeps bags out of the box, like Helix containers

		local accounts = Accounts(character)
		local starting = #accounts == 0 and ix.config.Get("mafiaStartingBank", 0) or 0

		accounts[#accounts + 1] = {
			box = inventory:GetID(),
			balance = math.max(starting, 0),
			w = ix.mafiaBank.boxWidth,
			h = ix.mafiaBank.boxHeight
		}

		Store(character, accounts)
		character:Save()

		if (IsValid(client) and client:GetCharacter() == character) then
			ix.log.Add(client, "mafiaBank", "opened account #" .. #accounts .. " for", ix.currency.Get(fee))
			client:Notify("Account #" .. #accounts .. " is open. Use any ATM to reach its money and its safe deposit box.")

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

-- The account a request names, if it's one of this character's and they're at their ATM.
local function RequestedAccount(client, character, index)
	local accounts = Accounts(character)

	if (#accounts == 0) then
		client:NotifyLocalized("mafiaNoAccount")
		return
	end

	if (!IsNear(client, client.ixMafiaATM)) then
		client:NotifyLocalized("mafiaTooFar")
		return
	end

	local account = accounts[index]

	if (!account) then
		return
	end

	return account, accounts
end

net.Receive("ixMafiaBankAction", function(_, client)
	local index = net.ReadUInt(4)
	local bDeposit = net.ReadBool()
	local amount = net.ReadUInt(32)
	local character = client:GetCharacter()

	if (!character or Throttle(client)) then
		return
	end

	local account, accounts = RequestedAccount(client, character, index)

	if (!account) then
		return
	end

	if (amount < 1) then
		client:NotifyLocalized("mafiaInvalidAmount")
		return
	end

	local bank = account.balance or 0
	local label = "account #" .. index

	if (bDeposit) then
		amount = math.min(amount, ix.config.Get("mafiaBankMax", 5000000) - bank)

		if (amount <= 0) then
			client:Notify("Account #" .. index .. " is full.")
			return
		end

		if (!character:HasMoney(amount)) then
			client:Notify("You don't have " .. ix.currency.Get(amount) .. " on you.")
			return
		end

		character:TakeMoney(amount)
		account.balance = bank + amount
		Store(character, accounts)
		ix.log.Add(client, "mafiaBank", "deposited into " .. label, ix.currency.Get(amount))
	else
		if (bank < amount) then
			client:Notify("Account #" .. index .. " doesn't have " .. ix.currency.Get(amount) .. ".")
			return
		end

		account.balance = bank - amount
		Store(character, accounts)
		character:GiveMoney(amount)
		ix.log.Add(client, "mafiaBank", "withdrew from " .. label, ix.currency.Get(amount))
	end

	client:EmitSound("ambient/levels/labs/coinslot1.wav", 55)
end)

--[[ ATM: safe deposit boxes ]]

local function OpenBox(client, atm, inventory, index)
	-- The storage context remembers which entity it's attached to. Drop any old one so
	-- the box is tied to the ATM the player is using now.
	if (inventory.storageInfo and !ix.storage.InUse(inventory)) then
		ix.storage.RemoveContext(inventory)
	end

	ix.storage.Open(client, inventory, {
		name = "Safe Deposit Box #" .. index,
		entity = atm,
		bMultipleUsers = false,
		searchTime = 0.5,
		searchText = "Opening your box..."
	})
end

net.Receive("ixMafiaBankBox", function(_, client)
	local index = net.ReadUInt(4)
	local character = client:GetCharacter()

	if (!character or Throttle(client)) then
		return
	end

	local account = RequestedAccount(client, character, index)

	if (!account) then
		return
	end

	local atm = client.ixMafiaATM
	local inventory = ix.item.inventories[account.box]

	if (inventory) then
		OpenBox(client, atm, inventory, index)
		return
	end

	-- First use since the server started: load it from the database.
	local w = account.w or ix.mafiaBank.boxWidth
	local h = account.h or ix.mafiaBank.boxHeight

	ix.inventory.Restore(account.box, w, h, function(restored)
		restored.vars.isBag = true

		if (IsValid(client) and client:GetCharacter() == character and IsNear(client, atm)) then
			OpenBox(client, atm, restored, index)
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

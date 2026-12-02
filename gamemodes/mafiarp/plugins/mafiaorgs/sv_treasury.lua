--[[
	SERVER ONLY. Family treasuries.
	Balances are kept in memory and written to disk (data/helix/<schema>/mafia_treasury.txt)
	when they change, at most once every few seconds, and on shutdown.
	Every change goes through ix.org.AddFunds / ix.org.TakeFunds, which also keep a short ledger.
]]

local PLUGIN = PLUGIN
local LEDGER_SIZE = 30
local DATA_KEY = "mafia_treasury"

ix.org.treasuries = ix.org.treasuries or {}

ix.log.AddType("mafiaTreasury", function(client, factionName, amount, note)
	return string.format("%s changed the %s treasury by %s (%s).",
		IsValid(client) and client:Name() or "The server", factionName, amount, note)
end)

local function GetEntry(uniqueID)
	local entry = ix.org.treasuries[uniqueID]

	if (!entry) then
		local faction = ix.faction.teams[uniqueID]

		entry = {balance = faction and faction.startingTreasury or 0, ledger = {}}
		ix.org.treasuries[uniqueID] = entry
	end

	return entry
end

local saveQueued = false

local function QueueSave()
	if (saveQueued) then
		return
	end

	saveQueued = true

	timer.Simple(5, function()
		saveQueued = false
		ix.data.Set(DATA_KEY, ix.org.treasuries, false, true)
	end)
end

-- Tell every online member of the family the new balance. Only members ever see it.
local function SendBalance(uniqueID)
	local faction = ix.faction.teams[uniqueID]

	if (!faction) then
		return
	end

	local receivers = {}

	for _, client in player.Iterator() do
		local character = client:GetCharacter()

		if (character and character:GetFaction() == faction.index) then
			receivers[#receivers + 1] = client
		end
	end

	if (#receivers > 0) then
		net.Start("ixMafiaTreasury")
			net.WriteUInt(GetEntry(uniqueID).balance, 32)
		net.Send(receivers)
	end
end

local function Record(uniqueID, amount, note, client)
	local entry = GetEntry(uniqueID)

	table.insert(entry.ledger, 1, {
		t = os.time(),
		a = amount,
		n = string.sub(note or "", 1, 64)
	})

	for i = #entry.ledger, LEDGER_SIZE + 1, -1 do
		entry.ledger[i] = nil
	end

	local faction = ix.faction.teams[uniqueID]
	ix.log.Add(client, "mafiaTreasury", faction and faction.name or uniqueID, amount, note or "")

	QueueSave()
	SendBalance(uniqueID)
end

function ix.org.GetBalance(uniqueID)
	return GetEntry(uniqueID).balance
end

function ix.org.GetLedger(uniqueID)
	return GetEntry(uniqueID).ledger
end

-- Adds money. Returns the amount actually added (the treasury has a cap).
function ix.org.AddFunds(uniqueID, amount, note, client)
	amount = math.floor(tonumber(amount) or 0)

	if (amount <= 0 or !ix.faction.teams[uniqueID]) then
		return 0
	end

	local entry = GetEntry(uniqueID)
	amount = math.min(amount, ix.config.Get("mafiaTreasuryMax", 1000000) - entry.balance)

	if (amount <= 0) then
		return 0
	end

	entry.balance = entry.balance + amount
	Record(uniqueID, amount, note, client)

	return amount
end

-- Takes money only if all of it is there. Returns true on success.
function ix.org.TakeFunds(uniqueID, amount, note, client)
	amount = math.floor(tonumber(amount) or 0)

	local entry = GetEntry(uniqueID)

	if (amount <= 0 or entry.balance < amount) then
		return false
	end

	entry.balance = entry.balance - amount
	Record(uniqueID, -amount, note, client)

	return true
end

function PLUGIN:LoadData()
	local stored = ix.data.Get(DATA_KEY, {}, false, true)
	ix.org.treasuries = istable(stored) and stored or {}
end

function PLUGIN:SaveData()
	ix.data.Set(DATA_KEY, ix.org.treasuries, false, true)
end

function ix.org.SendBalanceTo(client, uniqueID)
	net.Start("ixMafiaTreasury")
		net.WriteUInt(GetEntry(uniqueID).balance, 32)
	net.Send(client)
end

-- Members get the balance when they load in (the HUD and menu use it).
function PLUGIN:PlayerLoadedCharacter(client, character)
	local faction = ix.faction.indices[character:GetFaction()]

	if (faction and faction.isFamily) then
		ix.org.SendBalanceTo(client, faction.uniqueID)
	end
end

ix.org.SendBalance = SendBalance

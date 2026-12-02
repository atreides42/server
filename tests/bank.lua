-- Bank accounts: opening up to the limit at the banker, separate balances and boxes per
-- account at the ATM, and moving a pre-multi-account character over.
local F = {}
for i, f in ipairs(ix.faction.indices) do F[f.uniqueID] = i end

local function Fresh(name, pos)
	local p = MakePlayer(name, F.citizen, {pos = pos})
	return p, p:GetCharacter()
end

T("bank: first account costs 1k, second 10k, no third", function()
	local banker = ents.Create("ix_mafia_banker") banker:SetPos(Vector(12000, 0, 0)) banker:Spawn()
	local p, c = Fresh("Saver", Vector(12010, 0, 0))
	local plugin = ix.plugin.Get("mafiaeconomy")

	c:SetMoney(500)
	plugin:OpenBanker(p, banker)
	SimNet("ixMafiaBankerAccount", p, {})
	eq(#ix.mafiaBank.GetAccounts(c), 0, "can't afford the first")
	eq(c:GetMoney(), 500, "nothing taken")

	c:SetMoney(20000)
	Advance(1)
	SimNet("ixMafiaBankerAccount", p, {})
	eq(#ix.mafiaBank.GetAccounts(c), 1, "first account " .. Notes(p))
	eq(c:GetMoney(), 19000, "first costs 1000")

	Advance(1)
	SimNet("ixMafiaBankerAccount", p, {})
	eq(#ix.mafiaBank.GetAccounts(c), 2, "second account " .. Notes(p))
	eq(c:GetMoney(), 9000, "second costs 10000")

	Advance(1)
	SimNet("ixMafiaBankerAccount", p, {})
	eq(#ix.mafiaBank.GetAccounts(c), 2, "capped at two")
	eq(c:GetMoney(), 9000, "nothing taken for a refused third")

	local accounts = ix.mafiaBank.GetAccounts(c)
	ok(accounts[1].box ~= accounts[2].box, "separate boxes")
	eq(accounts[1].w * accounts[1].h, 15, "15 slots")
	eq(accounts[2].w * accounts[2].h, 15, "15 slots")

	-- ATM: deposit into #2 only, withdraw from #1 fails, boxes open by number.
	local atm = ents.Create("ix_mafia_atm") atm:SetPos(Vector(12020, 0, 0)) atm:Spawn()
	plugin:OpenATM(p, atm)
	Advance(1)
	SimNet("ixMafiaBankAction", p, {2, true, 4000})
	eq(accounts[2].balance, 4000, "deposited into #2")
	eq(accounts[1].balance, 0, "#1 untouched")
	eq(c:GetMoney(), 5000, "cash taken")

	Advance(1)
	SimNet("ixMafiaBankAction", p, {1, false, 100})
	eq(c:GetMoney(), 5000, "#1 is empty " .. Notes(p))

	Advance(1)
	SimNet("ixMafiaBankAction", p, {2, false, 1500})
	eq(accounts[2].balance, 2500, "withdrew from #2")
	eq(c:GetMoney(), 6500, "cash back")

	Advance(1)
	SimNet("ixMafiaBankAction", p, {3, true, 100})
	eq(c:GetMoney(), 6500, "no account #3")

	Advance(1)
	SimNet("ixMafiaBankBox", p, {2})
	eq(STORAGE[p] and STORAGE[p].inv:GetID(), accounts[2].box, "opened box #2")

	-- Too far from the ATM: refused.
	p.__pos = Vector(0, 0, 0)
	Advance(1)
	SimNet("ixMafiaBankAction", p, {2, false, 100})
	eq(accounts[2].balance, 2500, "too far")
end)

T("bank: an old single account becomes account #1 with its balance and box", function()
	local p, c = Fresh("OldSaver", Vector(13010, 0, 0))
	c:SetData("mafiaBankBox", 4242)
	c:SetBank(7777)
	hook.Run("PlayerLoadedCharacter", p, c)

	local accounts = ix.mafiaBank.GetAccounts(c)
	eq(#accounts, 1, "migrated")
	eq(accounts[1].box, 4242, "kept the old box")
	eq(accounts[1].balance, 7777, "kept the balance")
	eq(accounts[1].w * accounts[1].h, 30, "old box keeps its 30 slots")
	eq(c:GetBank(), 0, "old balance cleared")
	eq(c:GetData("mafiaBankBox"), nil, "old key cleared")

	-- Their next account is the 10k one.
	local banker = ents.Create("ix_mafia_banker") banker:SetPos(Vector(13000, 0, 0)) banker:Spawn()
	c:SetMoney(10000)
	ix.plugin.Get("mafiaeconomy"):OpenBanker(p, banker)
	Advance(1)
	SimNet("ixMafiaBankerAccount", p, {})
	eq(#ix.mafiaBank.GetAccounts(c), 2, "second opened " .. Notes(p))
	eq(c:GetMoney(), 0, "charged 10000")
end)
